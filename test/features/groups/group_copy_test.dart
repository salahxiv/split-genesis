import 'package:flutter_test/flutter_test.dart';
import 'package:split_genesis/core/money/split.dart';
import 'package:split_genesis/data/local_db.dart';
import 'package:split_genesis/data/store.dart';
import 'package:split_genesis/domain/group_data.dart';
import 'package:split_genesis/domain/models.dart';
import 'package:split_genesis/features/expenses/recurring_service.dart';
import 'package:split_genesis/sync/sync_engine.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../../app/harness.dart';
import '../../sync/fake_server.dart';

void main() {
  sqfliteFfiInit();

  test('a copy has the same balances and nothing deleted returns', () async {
    final db = await LocalDb.open(
      factory: databaseFactoryFfi,
      path: inMemoryDatabasePath,
    );
    addTearDown(db.close);
    final store = Store(db);
    await romeTrip(store);
    final rent = Expense(
      id: 'rent',
      amount: 900,
      currency: 'EUR',
      date: DateTime(2026, 10, 1),
      payers: const {'anna': 900},
      mode: SplitMode.equal,
      inputs: const {'anna': 0, 'ben': 0, 'cem': 0},
      shares: const {'anna': 300, 'ben': 300, 'cem': 300},
    );
    await store.write(
      'rome',
      RecurringService.start(rent, RecurrenceUnit.month, 1),
    );
    final service = RecurringService(store, now: () => DateTime(2026, 12, 25));
    await service.run('rome');
    final november = RecurringService.expenseId('rent', DateTime(2026, 11));
    await store.write('rome', [
      Write.delete(EntryType.expense, november),
      Write.delete(EntryType.expense, 'taxi'),
    ]);
    await store.setSyncState('rome', GroupSyncState.removed);

    Future<GroupData> read(String id) async => GroupData.build(
      (await store.group(id))!,
      await store.entries(id),
      const [],
    );
    final before = await read('rome');
    final id = await store.continueAsCopy('rome');
    expect(await store.group('rome'), isNull);
    expect(await service.run(id), 0);
    final after = await read(id);
    expect(after.ledger.balances, before.ledger.balances);
    expect(after.me, 'anna');
    expect(after.row.syncState, GroupSyncState.local);
    expect(after.item(november), isNull);
  });

  test(
    'a copy keeps what still has to be decided and what was before',
    () async {
      final db = await LocalDb.open(
        factory: databaseFactoryFfi,
        path: inMemoryDatabasePath,
      );
      addTearDown(db.close);
      final store = Store(db);
      await romeTrip(store);
      final seen =
          (await store.entry('rome', EntryType.expense, 'dinner'))!.payload;
      for (final title in ['Pizza', 'Pasta']) {
        await store.write('rome', [
          Write(EntryType.expense, 'dinner', {'title': title}, basedOn: seen),
        ]);
      }
      await store.write('rome', [
        const Write.delete(EntryType.expense, 'taxi'),
      ]);
      final conflict = (await store.conflicts('rome')).single;
      final history = await store.history('rome');
      await store.setSyncState('rome', GroupSyncState.removed);

      final id = await store.continueAsCopy('rome');
      expect((await store.conflicts(id)).single.mine, conflict.mine);
      expect(
        [for (final c in await store.history(id)) '${c.kind} ${c.payload}'],
        [for (final c in history) '${c.kind} ${c.payload}'],
      );
      final trash = (await store.entries(
        id,
        includeDeleted: true,
      )).where((e) => e.deleted);
      expect(trash.single.id, 'taxi');
      await store.write(id, [const Write.restore(EntryType.expense, 'taxi')]);
      await store.resolveConflict(id, conflict.id, useMine: true);
      final dinner = await store.entry(id, EntryType.expense, 'dinner');
      expect(dinner!.payload['title'], 'Pasta');
    },
  );

  test('sharing a copy does not change who did what and when', () async {
    final server = FakeServer();
    final [anna, ben] = [
      for (var i = 0; i < 2; i++)
        Store(
          await LocalDb.open(
            factory: databaseFactoryFfi,
            path: inMemoryDatabasePath,
          ),
        ),
    ];
    addTearDown(anna.db.close);
    addTearDown(ben.db.close);
    await romeTrip(ben, me: 'ben');
    await ben.setSyncState('rome', GroupSyncState.on);
    await SyncEngine(ben, await server.connect('ben')).sync('rome');
    await server.addAccess('rome', 'anna');
    final engine = SyncEngine(anna, await server.connect('anna'));
    await anna.addJoinedGroup('rome');
    await engine.sync('rome');
    await anna.setMyMember('rome', 'anna');
    await anna.setSyncState('rome', GroupSyncState.removed);
    await anna.db.update('history', {'at': '2026-12-01T10:00:00.000Z'});

    final id = await anna.continueAsCopy('rome');
    Future<List<String>> history() async => [
      for (final c in await anna.history(id))
        '${c.kind} ${c.entryId} ${c.memberId} ${c.at.toUtc()}',
    ]..sort();
    final before = await history();
    expect(before.first, contains('ben 2026-12-01'));
    await anna.setSyncState(id, GroupSyncState.on);
    await engine.sync(id);
    expect(await history(), before);
    // What comes later still gets the time of the server.
    await anna.write(id, [const Write.delete(EntryType.expense, 'taxi')]);
    await engine.sync(id);
    final last = (await anna.history(
      id,
    )).singleWhere((c) => c.kind == ChangeKind.deleted);
    expect((last.entryId, last.memberId), ('taxi', 'anna'));
  });

  test('a copy after a transfer that was cut off', () async {
    final server = FakeServer();
    final anna = Store(
      await LocalDb.open(
        factory: databaseFactoryFfi,
        path: inMemoryDatabasePath,
      ),
    );
    addTearDown(anna.db.close);
    await romeTrip(anna);
    await anna.setSyncState('rome', GroupSyncState.on);
    final connection = await server.connect('anna');
    await connection.createGroup('rome', 'anna');
    // Sent and accepted, but nothing was fetched after that.
    final ops = await anna.takeOutbox('rome');
    await anna.applyPushResults(
      'rome',
      ops,
      await connection.push('rome', ops),
    );
    await anna.db.update('history', {'at': '2026-12-01T10:00:00.000Z'});
    final id = await anna.continueAsCopy('rome');
    await anna.setSyncState(id, GroupSyncState.on);
    await SyncEngine(anna, connection).sync(id);
    expect(
      {for (final c in await anna.history(id)) c.at.toUtc()},
      {DateTime.utc(2026, 12, 1, 10)},
    );
  });

  test('a copy can be shared like a new group', () async {
    final server = FakeServer();
    final phones = [
      for (var i = 0; i < 2; i++)
        Store(
          await LocalDb.open(
            factory: databaseFactoryFfi,
            path: inMemoryDatabasePath,
          ),
        ),
    ];
    final [anna, ben] = phones;
    addTearDown(() async {
      for (final p in phones) {
        await p.db.close();
      }
    });
    await romeTrip(anna);
    await anna.setSyncState('rome', GroupSyncState.on);
    final engine = SyncEngine(anna, await server.connect('anna'));
    await engine.sync('rome');
    await anna.write('rome', [const Write.delete(EntryType.expense, 'taxi')]);
    final id = await anna.continueAsCopy('rome');
    await anna.setSyncState(id, GroupSyncState.on);
    await engine.sync(id);
    expect(await anna.pendingCount(id), 0);
    await server.addAccess(id, 'ben');
    await ben.addJoinedGroup(id);
    await SyncEngine(ben, await server.connect('ben')).sync(id);
    String text(List<Entry> all) =>
        [for (final e in all) '${e.id} ${e.deleted} ${e.payload}'].join('\n');
    final theirs = await ben.entries(id, includeDeleted: true);
    expect(theirs, hasLength(8));
    theirs.sort((a, b) => a.id.compareTo(b.id));
    final own = await anna.entries(id, includeDeleted: true)
      ..sort((a, b) => a.id.compareTo(b.id));
    expect(text(theirs), text(own));
  });
}
