import 'package:flutter_test/flutter_test.dart';
import 'package:split_genesis/core/money/split.dart';
import 'package:split_genesis/data/store.dart';
import 'package:split_genesis/domain/group_data.dart';
import 'package:split_genesis/domain/models.dart';

Entry _entry(
  EntryType type,
  String id,
  Json payload, {
  int hour = 0,
  bool dirty = false,
  bool deleted = false,
  String? rejected,
}) => Entry(
  type: type,
  id: id,
  payload: payload,
  deleted: deleted,
  version: 1,
  changeId: 'c-$id',
  dirty: dirty,
  rejected: rejected,
  createdAt: DateTime.utc(2026, 12, 1, hour),
  updatedAt: DateTime.utc(2026, 12, 1, hour),
);

Json _expense(int amount, DateTime date) =>
    Expense(
      id: 'x',
      amount: amount,
      currency: 'EUR',
      date: date,
      payers: {'anna': amount},
      mode: SplitMode.exact,
      inputs: {'ben': amount},
      shares: {'ben': amount},
    ).toJson();

GroupData _build(
  List<Entry> entries, {
  GroupSyncState state = GroupSyncState.on,
}) => GroupData.build(
  GroupRow(
    id: 'g',
    myMemberId: 'anna',
    syncState: state,
    cursor: 1,
    lastSyncedAt: null,
    syncError: null,
    createdAt: DateTime.utc(2026, 12, 1),
  ),
  [
    _entry(
      EntryType.group,
      'g',
      const GroupInfo(id: 'g', name: 'Rome', currency: 'EUR').toJson(),
    ),
    for (final m in ['anna', 'ben', 'cem'])
      _entry(
        EntryType.member,
        m,
        Member(id: m, name: m, removed: m != 'anna').toJson(),
      ),
    ...entries,
  ],
  const [],
);

void main() {
  final day = DateTime(2026, 12, 20);

  test('newest day first, on the same day the latest entry first', () {
    final g = _build([
      _entry(EntryType.expense, 'a', _expense(100, day), hour: 1),
      _entry(EntryType.expense, 'b', _expense(200, day), hour: 2),
      _entry(EntryType.expense, 'c', _expense(300, DateTime(2026, 12, 24))),
      _entry(EntryType.expense, 'd', _expense(400, DateTime(2026, 12, 1))),
    ]);
    expect(g.timeline.map((i) => i.id), ['c', 'b', 'a', 'd']);
    expect(g.balance('anna'), 1000);
    expect(g.item('c'), isA<ExpenseItem>());
  });

  test('a former member stays visible while money is open', () {
    final open = _build([_entry(EntryType.expense, 'a', _expense(100, day))]);
    expect(open.active.map((m) => m.id), ['anna']);
    expect(open.withBalance.map((m) => m.id), ['anna', 'ben']);
  });

  test('one broken entry does not take the group down', () {
    final g = _build([
      _entry(EntryType.expense, 'ok', _expense(100, day)),
      _entry(EntryType.expense, 'no-date', {'amount': 5}),
      _entry(EntryType.expense, 'bad-date', {'amount': 5, 'date': 'soon'}),
      _entry(EntryType.payment, 'bad', {'amount': 'x', 'date': '2026-12-01'}),
    ]);
    expect(g.unreadable, 3);
    expect(g.timeline.single.id, 'ok');
  });

  test('a group with an odd symbol opens all the same', () {
    final g = _build([
      _entry(EntryType.group, 'g', {
        'name': 'Rome',
        'currency': 'USD',
        'icon': 5,
      }),
    ]);
    expect((g.info.name, g.info.currency), ('Rome', 'USD'));
  });

  test('shows what has not arrived yet', () {
    final entries = [
      _entry(EntryType.expense, 'a', _expense(1, day)),
      _entry(EntryType.expense, 'b', _expense(1, day), dirty: true),
      _entry(
        EntryType.expense,
        'c',
        _expense(1, day),
        dirty: true,
        rejected: 'invalid_shares',
      ),
    ];
    final shared = _build(entries);
    expect((shared.pending, shared.refused), (1, 1));
    expect(
      [
        for (final id in 'abc'.split(''))
          shared.delivery(shared.item(id)!.entry),
      ],
      [Delivery.done, Delivery.waiting, Delivery.refused],
    );
    // A deletion waits as well, but the expense is gone at once.
    final deleting = _build([
      _entry(
        EntryType.expense,
        'a',
        _expense(1, day),
        dirty: true,
        deleted: true,
      ),
    ]);
    expect(deleting.pending, 1);
    expect(deleting.timeline, isEmpty);
    expect(deleting.ledger.isSettled, isTrue);
    // A group that never leaves the device has nothing to transfer.
    final local = _build(entries, state: GroupSyncState.local);
    expect(local.pending, 0);
    expect(local.delivery(local.item('b')!.entry), Delivery.done);
  });
}
