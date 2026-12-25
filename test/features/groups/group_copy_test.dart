import 'package:flutter_test/flutter_test.dart';
import 'package:split_genesis/core/money/split.dart';
import 'package:split_genesis/data/local_db.dart';
import 'package:split_genesis/data/store.dart';
import 'package:split_genesis/domain/group_data.dart';
import 'package:split_genesis/domain/models.dart';
import 'package:split_genesis/features/expenses/recurring_service.dart';
import 'package:split_genesis/features/groups/group_copy.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../../app/harness.dart';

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
    final id = await continueAsCopy(store, 'rome');
    expect(await store.group('rome'), isNull);
    expect(await service.run(id), 0);
    final after = await read(id);
    expect(after.ledger.balances, before.ledger.balances);
    expect(after.me, 'anna');
    expect(after.row.syncState, GroupSyncState.local);
    expect(after.item(november), isNull);
  });
}
