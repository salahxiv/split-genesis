import '../core/money/ledger.dart';
import '../data/store.dart';
import 'models.dart';

/// Whether an entry has reached the others.
enum Delivery { done, waiting, refused }

/// One line of the group's timeline.
sealed class TimelineItem {
  const TimelineItem(this.entry);

  final Entry entry;

  String get id => entry.id;
  DateTime get date;
}

class ExpenseItem extends TimelineItem {
  const ExpenseItem(super.entry, this.expense);

  final Expense expense;

  @override
  DateTime get date => expense.date;
}

class PaymentItem extends TimelineItem {
  const PaymentItem(super.entry, this.payment);

  final Payment payment;

  @override
  DateTime get date => payment.date;
}

/// Everything the screens show about one group, computed once per change.
class GroupData {
  GroupData._({
    required this.row,
    required this.info,
    required this.members,
    required this.memberSince,
    required this.timeline,
    required this.recurring,
    required this.conflicts,
    required this.ledger,
    required this.pending,
    required this.refused,
    required this.unreadable,
  });

  final GroupRow row;
  final GroupInfo info;

  /// Everybody who was ever in the group, by id.
  final Map<String, Member> members;
  final Map<String, DateTime> memberSince;

  /// Expenses and payments, newest first.
  final List<TimelineItem> timeline;
  final List<Recurring> recurring;
  final List<Conflict> conflicts;
  final Ledger ledger;

  /// Entries that wait for the next transfer.
  final int pending;

  /// Entries the server does not accept.
  final int refused;

  /// Entries this app version cannot read. One broken entry must never make
  /// the whole group unusable.
  final int unreadable;

  String get id => row.id;
  String get currency => info.currency;
  String? get me => members.containsKey(row.myMemberId) ? row.myMemberId : null;
  bool get isShared => row.syncState == GroupSyncState.on;

  late final List<Member> active = [
    for (final m in members.values)
      if (!m.removed) m,
  ];

  /// Active members, and former ones who still have an open balance.
  late final List<Member> withBalance = [
    for (final m in members.values)
      if (!m.removed || balance(m.id) != 0) m,
  ];

  late final Map<String, TimelineItem> _byId = {
    for (final i in timeline) i.id: i,
  };

  TimelineItem? item(String id) => _byId[id];

  Iterable<Expense> get expenses =>
      timeline.whereType<ExpenseItem>().map((i) => i.expense);

  bool get hasBookings => timeline.isNotEmpty || recurring.isNotEmpty;

  int balance(String memberId) => ledger.balances[memberId] ?? 0;

  /// Whether every entry counts. Otherwise a balance of zero says nothing.
  bool get isComplete =>
      ledger.missingRates.isEmpty &&
      ledger.incomplete.isEmpty &&
      unreadable == 0;

  String name(String? memberId) => members[memberId]?.name ?? '?';

  Delivery delivery(Entry e) {
    if (e.rejected != null) return Delivery.refused;
    return isShared && e.dirty ? Delivery.waiting : Delivery.done;
  }

  /// [entries] includes deleted ones: they are not shown, but a deletion that
  /// was not sent yet counts as waiting.
  factory GroupData.build(
    GroupRow row,
    List<Entry> entries,
    List<Conflict> conflicts,
  ) {
    var info = GroupInfo(id: row.id, name: '', currency: 'EUR');
    for (final e in entries) {
      if (e.type == EntryType.group) {
        info = GroupInfo.fromJson(row.id, e.payload);
      }
    }
    final members = <String, Member>{};
    final memberSince = <String, DateTime>{};
    final timeline = <TimelineItem>[];
    final recurring = <Recurring>[];
    var pending = 0;
    var refused = 0;
    var unreadable = 0;

    void read(Entry e) {
      switch (e.type) {
        case EntryType.group:
          break;
        case EntryType.member:
          members[e.id] = Member.fromJson(e.id, e.payload);
          memberSince[e.id] = e.createdAt;
        case EntryType.expense:
          timeline.add(
            ExpenseItem(e, Expense.fromJson(e.id, e.payload, info.currency)),
          );
        case EntryType.payment:
          timeline.add(
            PaymentItem(e, Payment.fromJson(e.id, e.payload, info.currency)),
          );
        case EntryType.recurring:
          recurring.add(Recurring.fromJson(e.id, e.payload, info.currency));
      }
    }

    for (final e in entries) {
      if (e.dirty) e.rejected == null ? pending++ : refused++;
      if (e.deleted) continue;
      try {
        read(e);
      } on FormatException {
        unreadable++;
      } on TypeError {
        unreadable++;
      }
    }
    timeline.sort((a, b) {
      final byDate = b.date.compareTo(a.date);
      if (byDate != 0) return byDate;
      final byCreation = b.entry.createdAt.compareTo(a.entry.createdAt);
      return byCreation != 0 ? byCreation : a.id.compareTo(b.id);
    });
    return GroupData._(
      row: row,
      info: info,
      members: members,
      memberSince: memberSince,
      timeline: timeline,
      recurring: recurring,
      conflicts: conflicts,
      pending: row.syncState == GroupSyncState.on ? pending : 0,
      refused: refused,
      unreadable: unreadable,
      ledger: Ledger.compute(
        currency: info.currency,
        memberIds: members.keys,
        expenses: [
          for (final i in timeline)
            if (i is ExpenseItem) i.expense.toLedger(),
        ],
        payments: [
          for (final i in timeline)
            if (i is PaymentItem) i.payment.toLedger(),
        ],
      ),
    );
  }
}
