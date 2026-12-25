import 'package:flutter_test/flutter_test.dart';
import 'package:split_genesis/core/money/split.dart';
import 'package:split_genesis/data/local_db.dart';
import 'package:split_genesis/data/store.dart';
import 'package:split_genesis/domain/models.dart';
import 'package:split_genesis/features/expenses/recurring_service.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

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

  test('two devices create the same entry', () {
    expect(
      RecurringService.expenseId('rent', DateTime(2026, 2, 28)),
      RecurringService.expenseId('rent', DateTime(2026, 2, 28, 23, 59)),
    );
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
