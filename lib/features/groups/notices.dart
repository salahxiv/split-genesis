import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/catalog.dart';
import '../../app/context.dart';
import '../../app/providers.dart';
import '../../core/money/split.dart';
import '../../data/store.dart';
import '../../domain/group_data.dart';
import '../../domain/models.dart';
import '../../widgets/common.dart';
import '../expenses/expense_detail_screen.dart';
import '../settle/payment_editor_screen.dart';
import '../../sync/sync_server.dart';
import '../settings/settings_screen.dart';
import '../sharing/who_are_you_screen.dart';
import 'group_screen.dart';

/// Entries that do not count yet, so every balance is only a part of it.
List<Widget> balanceNotices(BuildContext context, GroupData g) => [
  if (g.ledger.missingRates.isNotEmpty) _MissingRates(g),
  if (g.ledger.incomplete.isNotEmpty)
    Marked(
      context.l10n.incomplete(g.ledger.incomplete.length),
      actions: [
        (context.l10n.show, () => _open(context, g, g.ledger.incomplete.first)),
      ],
    ),
];

void _open(BuildContext context, GroupData g, String id) {
  switch (g.item(id)) {
    case ExpenseItem():
      context.push(ExpenseDetailScreen(groupId: g.id, expenseId: id));
    case final PaymentItem payment:
      context.push(PaymentEditorScreen(group: g, existing: payment));
    case null:
  }
}

/// Everything in a group that somebody has to decide or look at.
List<Widget> groupNotices(BuildContext context, GroupData g) {
  final l = context.l10n;
  final review = [
    for (final e in g.expenses)
      if (e.needsReview) e.id,
  ];
  final refused = [
    for (final i in g.timeline)
      if (i.entry.rejected != null) i.id,
  ];
  return [
    if (g.row.syncState == GroupSyncState.removed) _NoAccess(g.row),
    if (isSignedOut(g)) const SignedOutNotice(),
    if (g.me == null && g.active.isNotEmpty)
      Marked(
        l.whoAreYouHint,
        actions: [
          (l.choose, () => context.push(WhoAreYouScreen(groupId: g.id))),
        ],
      ),
    // One after the other: a wall of yellow helps nobody.
    if (g.conflicts.isNotEmpty) _ConflictNotice(g, g.conflicts.first),
    ...balanceNotices(context, g),
    if (review.isNotEmpty)
      Marked(
        l.reviewImported(review.length),
        actions: [(l.show, () => _open(context, g, review.first))],
      ),
    if (g.refused > 0)
      Marked(
        l.refused(g.refused),
        actions: [
          if (refused.isNotEmpty)
            (l.show, () => _open(context, g, refused.first)),
        ],
      ),
    if (g.unreadable > 0) Marked(l.unreadable(g.unreadable)),
  ];
}

bool isSignedOut(GroupData g) =>
    g.isShared && g.row.syncError == SyncSignedOut.code;

/// The phone lost its key to the shared groups. A recovery code brings it back,
/// otherwise the groups go on as own copies.
class SignedOutNotice extends ConsumerWidget {
  const SignedOutNotice({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    return Marked(
      l.signedOut,
      actions: [
        (l.useRecovery, () => useRecoveryCode(context, ref)),
        (
          l.continueAsCopy,
          () async {
            final yes = await context.confirm(
              title: l.continueAsCopy,
              body: l.copiesBody,
              action: l.continueAsCopy,
            );
            if (!yes || !context.mounted) return;
            final navigator = Navigator.of(context);
            var gone = const <String>[];
            await context.save(
              () async =>
                  gone =
                      await ref
                          .read(sharingProvider)
                          ?.continueWithoutServer() ??
                      gone,
            );
            gone.forEach(navigator.closeGroup);
          },
        ),
      ],
    );
  }
}

class _NoAccess extends ConsumerWidget {
  const _NoAccess(this.row);

  final GroupRow row;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Marked(
    // Without a single successful sync nobody took anything away: the group
    // was shared from another device first.
    row.cursor == 0
        ? context.l10n.sharedElsewhere
        : context.l10n.noLongerShared,
    actions: [
      (
        context.l10n.continueAsCopy,
        () async {
          final navigator = Navigator.of(context);
          final route = ModalRoute.of(context)!;
          late final String id;
          final done = await context.save(
            () async =>
                id = await ref.read(storeProvider).continueAsCopy(row.id),
          );
          if (!done) return;
          navigator.replaceWith(route, GroupScreen.route(id));
        },
      ),
    ],
  );
}

class _MissingRates extends ConsumerStatefulWidget {
  const _MissingRates(this.group);

  final GroupData group;

  @override
  ConsumerState<_MissingRates> createState() => _MissingRatesState();
}

class _MissingRatesState extends ConsumerState<_MissingRates> {
  var _busy = false;

  Future<void> _fetch() async {
    setState(() => _busy = true);
    final g = widget.group;
    final rates = ref.read(ratesProvider);
    // The answer can arrive when this is no longer on the screen.
    final store = ref.read(storeProvider);
    final messenger = ScaffoldMessenger.of(context);
    final l = context.l10n;
    final writes = <Write>[];
    String? stillMissing;
    for (final id in g.ledger.missingRates) {
      final item = g.item(id);
      final (type, currency) = switch (item) {
        ExpenseItem(:final expense) => (EntryType.expense, expense.currency),
        PaymentItem(:final payment) => (EntryType.payment, payment.currency),
        null => (EntryType.expense, g.currency),
      };
      if (item == null) continue;
      final rate = await rates.find(currency, g.currency, item.date);
      if (rate == null) {
        stillMissing ??= id;
      } else {
        writes.add(
          Write(type, id, {
            'rate': rateToJson(rate),
          }, basedOn: item.entry.payload),
        );
      }
    }
    await messenger.save(l, () => store.write(g.id, writes));
    if (!mounted) return;
    setState(() => _busy = false);
    if (stillMissing != null) {
      _open(context, widget.group, stillMissing);
      // Opening a screen takes away what was said before.
      context.say(context.l10n.rateNotFound);
    }
  }

  @override
  Widget build(BuildContext context) => Marked(
    context.l10n.missingRates(widget.group.ledger.missingRates.length),
    actions: [
      (
        _busy ? context.l10n.loading : context.l10n.fetchRates,
        _busy ? () {} : _fetch,
      ),
    ],
  );
}

/// Both versions of an entry that two people changed at the same time.
class _ConflictNotice extends ConsumerWidget {
  const _ConflictNotice(this.group, this.conflict);

  final GroupData group;
  final Conflict conflict;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final c = conflict;
    final who =
        c.memberId == null || !group.members.containsKey(c.memberId)
            ? l.somebody
            : c.memberId == group.me
            ? l.youElsewhere
            : group.name(c.memberId);
    final what = entryName(context, group, c.type, c.theirs);
    Future<void> resolve({required bool useMine}) => context.save(
      () => ref
          .read(storeProvider)
          .resolveConflict(group.id, c.id, useMine: useMine),
    );
    return Marked(
      [
        c.theirsDeleted
            ? l.conflictDeleted(who, what)
            : l.conflictChanged(who, what),
        l.yourVersion(_ownVersion(context, group, c)),
      ].join('\n'),
      actions: [
        (l.useMine, () => resolve(useMine: true)),
        (
          c.theirsDeleted ? l.keepDeleted : l.keepTheirs,
          () => resolve(useMine: false),
        ),
      ],
    );
  }
}

/// `“Pizza”`, `the payment of €12.00`
String entryName(BuildContext context, GroupData g, EntryType type, Json json) {
  final l = context.l10n;
  String amount(Json j) => context.money.format(
    (j['amount'] as num? ?? 0).toInt(),
    j['currency'] as String? ?? g.currency,
  );
  String text(Object? s) => s is String ? s : '';
  return switch (type) {
    EntryType.expense => l.quoted(
      text(json['title']).isNotEmpty
          ? text(json['title'])
          : categoryOf(text(json['category'])).label(l),
    ),
    EntryType.payment => l.paymentOf(amount(json)),
    EntryType.member => l.quoted(text(json['name'])),
    EntryType.group => l.theGroup,
    EntryType.recurring => l.theRepetition,
  };
}

/// What is different in the version that did not win.
String _ownVersion(BuildContext context, GroupData g, Conflict c) {
  final l = context.l10n;
  final mine = c.mine;
  final parts = <String>[];
  bool differs(String key) => '${mine[key]}' != '${c.theirs[key]}';
  final all = c.theirsDeleted;
  if ((all || differs('amount')) && mine['amount'] is num) {
    parts.add(
      context.money.format(
        (mine['amount']! as num).toInt(),
        mine['currency'] as String? ?? g.currency,
      ),
    );
  }
  for (final key in ['title', 'name', 'note']) {
    final value = mine[key];
    if (differs(key) && value is String && value.isNotEmpty) {
      parts.add(l.quoted(value));
    }
  }
  if (differs('date') && mine['date'] is String) {
    parts.add(context.shortDay(dayFromString(mine['date']! as String)));
  }
  if (differs('category') && mine['category'] is String) {
    parts.add(categoryOf(mine['category']! as String).label(l));
  }
  if (!all && differs('payers') && mine['payers'] is Map) {
    final payers = (mine['payers']! as Map).keys.cast<String>();
    parts.add(l.paidBy(payers.map(g.name).join(', ')));
  }
  if (!all && differs('shares') && !differs('amount')) {
    parts.add(
      mine['mode'] == SplitMode.equal.name ? l.otherPeople : l.otherSplit,
    );
  }
  if (differs('removed')) {
    parts.add(mine['removed'] == true ? l.wasRemoved : l.wasKept);
  }
  return parts.isEmpty ? l.otherDetails : parts.join(', ');
}
