import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:split_genesis/core/money/exchange_rate.dart';
import 'package:split_genesis/core/money/split.dart';
import 'package:split_genesis/data/local_db.dart';
import 'package:split_genesis/data/rates.dart';
import 'package:split_genesis/data/store.dart';
import 'package:split_genesis/domain/models.dart';
import 'package:split_genesis/features/expenses/recurring_service.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:uuid/uuid.dart';

import '../../sync/fake_server.dart';
import '../../sync/sync_scenarios.dart' show Device;
import '../../sync/sync_scenarios.dart' as scenarios;

void main() {
  sqfliteFfiInit();
  late Store store;
  var today = DateTime(2026, 1, 31, 9);

  final rent = Expense(
    id: 'rent',
    title: 'Rent',
    amount: 90000,
    currency: 'EUR',
    date: DateTime(2026, 1, 31),
    payers: const {'anna': 90000},
    mode: SplitMode.equal,
    inputs: const {'anna': 1, 'ben': 1},
    shares: const {'anna': 45000, 'ben': 45000},
  );

  setUp(() async {
    final db = await LocalDb.open(
      factory: databaseFactoryFfi,
      path: inMemoryDatabasePath,
    );
    addTearDown(db.close);
    store = Store(db);
    today = DateTime(2026, 1, 31, 9);
    await store.createGroup(
      id: 'g',
      writes: [
        Write(
          EntryType.group,
          'g',
          const GroupInfo(id: 'g', name: 'Home', currency: 'EUR').toJson(),
        ),
        ...RecurringService.start(rent, RecurrenceUnit.month, 1),
      ],
    );
  });

  Future<List<String>> days() async => [
    for (final e in await store.entries('g'))
      if (e.type == EntryType.expense) e.payload['date']! as String,
  ]..sort();

  Future<int> run() => RecurringService(store, now: () => today).run('g');

  test('the first one exists at once and is not doubled', () async {
    expect(await days(), ['2026-01-31']);
    expect(await run(), 0);
  });

  test('catches up on every missed month, the 31st stays the 31st', () async {
    today = DateTime(2026, 4, 30);
    expect(await run(), 3);
    expect(await days(), [
      '2026-01-31',
      '2026-02-28',
      '2026-03-31',
      '2026-04-30',
    ]);
    expect(await run(), 0);
  });

  test('a deleted one does not come back', () async {
    today = DateTime(2026, 2, 28);
    await run();
    await store.write('g', [
      Write.delete(
        EntryType.expense,
        RecurringService.expenseId('rent', DateTime(2026, 2, 28)),
      ),
    ]);
    expect(await run(), 0);
    expect(await days(), ['2026-01-31']);
  });

  test('two devices create the same entry', () async {
    final server = FakeServer();
    final phones = [
      for (final name in ['anna', 'ben']) await Device.create(name, server),
    ];
    final [anna, ben] = phones;
    final group = scenarios.g = const Uuid().v4();
    await anna.store.createGroup(
      id: group,
      writes: [
        Write(
          EntryType.group,
          group,
          GroupInfo(id: group, name: 'Home', currency: 'EUR').toJson(),
        ),
        ...RecurringService.start(rent, RecurrenceUnit.month, 1),
      ],
    );
    await anna.store.setSyncState(group, GroupSyncState.on);
    await anna.sync();
    await server.addAccess(group, 'ben');
    await ben.store.addJoinedGroup(group);
    await ben.sync();

    today = DateTime(2026, 3, 31);
    for (final phone in phones) {
      final n = await RecurringService(
        phone.store,
        now: () => today,
      ).run(group);
      expect(n, 2);
    }
    for (var i = 0; i < 2; i++) {
      await anna.sync();
      await ben.sync();
    }
    for (final phone in phones) {
      expect(await phone.titles(), ['Rent', 'Rent', 'Rent']);
      expect(await phone.store.conflicts(group), isEmpty);
    }
  });

  group('in another currency', () {
    final hotel = Expense(
      id: 'hotel',
      amount: 10000,
      currency: 'USD',
      date: DateTime(2026),
      rate: ExchangeRate(
        from: 'USD',
        to: 'EUR',
        value: '0.8',
        source: 'frankfurter',
        date: DateTime(2026),
      ),
      payers: const {'anna': 10000},
      mode: SplitMode.equal,
      inputs: const {'ben': 1},
      shares: const {'ben': 10000},
    );

    Rates rates(Future<http.Response> Function() answer) =>
        Rates(store.db, now: () => today, client: MockClient((_) => answer()));

    test('a daily rate of the past is not used again', () async {
      await store.write(
        'g',
        RecurringService.start(hotel, RecurrenceUnit.month, 1),
      );
      today = DateTime(2026, 2, 1);
      await RecurringService(
        store,
        now: () => today,
        rates: rates(() async => throw const SocketException('offline')),
      ).run('g');
      final id = RecurringService.expenseId('hotel', today);
      final e = await store.entry('g', EntryType.expense, id);
      expect(e!.payload['rate'], isNull);
    });

    test('a rule deleted while the rate is fetched creates nothing', () async {
      await store.write(
        'g',
        RecurringService.start(hotel, RecurrenceUnit.month, 1),
      );
      today = DateTime(2026, 2, 1);
      final created = await RecurringService(
        store,
        now: () => today,
        rates: rates(() async {
          await store.write('g', [
            const Write.delete(EntryType.recurring, 'hotel'),
          ]);
          return http.Response('[]', 200);
        }),
      ).run('g');
      expect(created, 0);
      expect(await days(), ['2026-01-01', '2026-01-31']);
    });
  });

  test('a weekly rule still runs after twenty years', () {
    final rule = Recurring(
      id: 'w',
      template: rent,
      unit: RecurrenceUnit.week,
      every: 1,
      start: DateTime(2007),
    );
    expect(rule.dueUntil(DateTime(2027)).last, DateTime(2026, 12, 28));
  });

  test('ends when paused or deleted', () async {
    final entry = await store.entry('g', EntryType.recurring, 'rent');
    await store.write('g', [
      Write(EntryType.recurring, 'rent', {...entry!.payload, 'paused': true}),
    ]);
    today = DateTime(2026, 6, 1);
    expect(await run(), 0);
    await store.write('g', [const Write.delete(EntryType.recurring, 'rent')]);
    expect(await run(), 0);
  });
}
