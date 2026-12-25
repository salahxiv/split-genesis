import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/catalog.dart';
import '../../app/context.dart';
import '../../app/providers.dart';
import '../../data/store.dart';
import '../../domain/group_data.dart';
import '../../widgets/balance_scale.dart';
import '../../widgets/common.dart';
import '../../widgets/pull_to_sync.dart';
import '../../widgets/with_group.dart';
import '../expenses/expense_detail_screen.dart';
import '../expenses/expense_editor_screen.dart';
import '../expenses/expense_text.dart';
import '../settle/payment_editor_screen.dart';
import '../settle/settle_screen.dart';
import '../sharing/invite_screen.dart';
import 'group_settings_screen.dart';
import 'notices.dart';
import 'statistics_screen.dart';
import 'why_screen.dart';

/// Everything about one group on one page: who gets what, what needs
/// attention, and all entries by day.
class GroupScreen extends StatefulWidget {
  const GroupScreen({super.key, required this.groupId});

  /// Has a name, so that leaving the group closes its screens and no others.
  static Route<void> route(String groupId) => MaterialPageRoute(
    settings: RouteSettings(name: 'group/$groupId'),
    builder: (_) => GroupScreen(groupId: groupId),
  );

  final String groupId;

  @override
  State<GroupScreen> createState() => _GroupScreenState();
}

class _GroupScreenState extends State<GroupScreen> {
  var _searching = false;
  var _query = '';
  var _onlyMine = false;

  // The rows are only put together again if something they depend on changed.
  (GroupData, String, bool)? _builtFor;
  var _rows = <Object>[];

  /// Dates and items in the order in which they are shown.
  List<Object> _rowsFor(GroupData g) {
    final key = (g, _query, _onlyMine);
    if (_builtFor == key) return _rows;
    _builtFor = key;
    final rows = <Object>[];
    DateTime? day;
    for (final i in g.timeline) {
      if (!matches(context, g, i, _query, onlyMine: _onlyMine)) continue;
      if (i.date != day) rows.add(day = i.date);
      rows.add(i);
    }
    return _rows = rows;
  }

  @override
  Widget build(BuildContext context) =>
      WithGroup(id: widget.groupId, builder: _build);

  Widget _build(BuildContext context, GroupData g) {
    final l = context.l10n;
    final me = g.me;
    final rows = _rowsFor(g);
    final removed = g.row.syncState == GroupSyncState.removed;
    return Scaffold(
      appBar: AppBar(
        title: Text(g.info.name),
        actions: [
          if (!removed)
            IconButton(
              tooltip: l.invite,
              icon: const Icon(Icons.person_add_alt),
              onPressed: () => context.push(InviteScreen(groupId: g.id)),
            ),
          IconButton(
            tooltip: l.groupSettings,
            icon: const Icon(Icons.more_horiz),
            onPressed: () => context.push(GroupSettingsScreen(groupId: g.id)),
          ),
        ],
      ),
      body: PullToSync(
        groups: [g],
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverList.list(
              children: [
                if (me != null && (g.isComplete || g.balance(me) != 0))
                  Lead(
                    balanceText(context, g, me),
                    color: context.colors.of(g.balance(me)),
                  )
                else if (g.ledger.isSettled && g.isComplete)
                  Lead(l.allSettled),
                _SyncLine(g),
                ...groupNotices(context, g),
                if (g.members.length > 1)
                  BalanceScale(
                    group: g,
                    onTap:
                        (id) => context.push(
                          WhyScreen(groupId: g.id, memberId: id),
                        ),
                  ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      if (!g.ledger.isSettled)
                        OutlinedButton(
                          onPressed:
                              () => context.push(SettleScreen(groupId: g.id)),
                          child: Text(l.settleUp),
                        ),
                      if (g.timeline.isNotEmpty)
                        OutlinedButton(
                          onPressed:
                              () =>
                                  context.push(StatisticsScreen(groupId: g.id)),
                          child: Text(l.statistics),
                        ),
                    ],
                  ),
                ),
                if (g.timeline.isEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
                    child: Text(l.noExpenses, style: context.text.bodyLarge),
                  )
                else
                  _filter(context, g),
                if (g.timeline.isNotEmpty && rows.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(20),
                    child: Text(l.nothingFound, style: context.text.bodyLarge),
                  ),
              ],
            ),
            SliverList.builder(
              itemCount: rows.length,
              itemBuilder:
                  (context, i) => switch (rows[i]) {
                    final DateTime day => SectionTitle(context.day(day)),
                    final TimelineItem item => TimelineRow(
                      group: g,
                      item: item,
                    ),
                    _ => const SizedBox.shrink(),
                  },
            ),
            const SliverToBoxAdapter(child: SizedBox(height: 24)),
          ],
        ),
      ),
      bottomNavigationBar:
          removed || g.active.isEmpty
              ? null
              : BottomAction(
                label: l.addExpense,
                onPressed:
                    () => context.push(
                      ExpenseEditorScreen(group: g),
                      fullscreen: true,
                    ),
              ),
    );
  }

  Widget _filter(BuildContext context, GroupData g) {
    final l = context.l10n;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 8, 0),
      child:
          _searching
              ? TextField(
                autofocus: true,
                decoration: InputDecoration(
                  hintText: l.searchHint,
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: IconButton(
                    tooltip: l.closeSearch,
                    icon: const Icon(Icons.close),
                    onPressed:
                        () => setState(() {
                          _searching = false;
                          _query = '';
                        }),
                  ),
                ),
                onChanged: (v) => setState(() => _query = v),
              )
              : Row(
                children: [
                  if (g.me != null)
                    FilterChip(
                      label: Text(l.onlyMine),
                      selected: _onlyMine,
                      onSelected: (v) => setState(() => _onlyMine = v),
                    ),
                  const Spacer(),
                  IconButton(
                    tooltip: l.search,
                    icon: Icon(Icons.search, color: context.colors.pen),
                    onPressed: () => setState(() => _searching = true),
                  ),
                ],
              ),
    );
  }
}

/// Whether an entry belongs in the list. Finds titles, notes, categories,
/// names and amounts.
bool matches(
  BuildContext context,
  GroupData g,
  TimelineItem item,
  String query, {
  bool onlyMine = false,
}) {
  final me = g.me;
  final Iterable<String> people;
  final Iterable<String> texts;
  switch (item) {
    case ExpenseItem(expense: final e):
      people = {...e.payers.keys, ...e.shares.keys};
      texts = [
        e.title,
        e.note,
        categoryOf(e.category).label(context.l10n),
        context.money.format(e.amount, e.currency),
      ];
    case PaymentItem(payment: final p):
      people = [p.from, p.to];
      texts = [p.note, context.money.format(p.amount, p.currency)];
  }
  if (onlyMine && !people.contains(me)) return false;
  final q = query.trim().toLowerCase();
  return q.isEmpty ||
      texts
          .followedBy(people.map(g.name))
          .any((t) => t.toLowerCase().contains(q));
}

class TimelineRow extends StatelessWidget {
  const TimelineRow({super.key, required this.group, required this.item});

  final GroupData group;
  final TimelineItem item;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final g = group;
    final money = context.money;
    final badge = switch (g.delivery(item.entry)) {
      Delivery.refused => const Highlight.needsYou(),
      Delivery.waiting => Text(l.notSentYet, style: context.text.bodySmall),
      Delivery.done => null,
    };
    switch (item) {
      case ExpenseItem(expense: final e):
        final share = g.me == null ? null : e.shares[g.me];
        return AmountRow(
          leading: Icon(
            categoryOf(e.category).icon,
            color: context.colors.soft,
          ),
          title: expenseTitle(context, e),
          subtitle: payerSentence(context, g, e),
          badge:
              e.needsReview || g.ledger.missingRates.contains(e.id)
                  ? Highlight(e.needsReview ? l.pleaseCheck : l.rateMissing)
                  : badge,
          amount: money.format(e.isRefund ? -e.amount : e.amount, e.currency),
          amountNote:
              g.me == null
                  ? null
                  : share == null
                  ? l.withoutYou
                  : l.yourShare(money.format(share, e.currency)),
          onTap:
              () => context.push(
                ExpenseDetailScreen(groupId: g.id, expenseId: e.id),
              ),
        );
      case PaymentItem(payment: final p):
        return AmountRow(
          leading: Icon(Icons.payments_outlined, color: context.colors.soft),
          title: l.paymentTitle(g.name(p.from), g.name(p.to)),
          subtitle: p.note.isEmpty ? l.payment : p.note,
          badge: badge,
          amount: money.format(p.amount, p.currency),
          onTap:
              () => context.push(
                PaymentEditorScreen(group: g, existing: item as PaymentItem),
                fullscreen: true,
              ),
        );
    }
  }
}

/// Where the group is stored and whether everything has arrived.
class _SyncLine extends ConsumerWidget {
  const _SyncLine(this.group);

  final GroupData group;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final row = group.row;
    if (!group.isShared || isSignedOut(group)) return const SizedBox.shrink();
    final busy =
        ref.watch(syncActivityProvider).valueOrNull?.contains(group.id) ??
        false;
    final offline = row.syncError != null;
    final text =
        group.pending > 0
            ? offline
                ? l.waitingOffline(group.pending)
                : l.waiting(group.pending)
            : offline
            ? row.lastSyncedAt == null
                ? l.offlineNever
                : l.offlineSince(context.moment(row.lastSyncedAt!))
            : null;
    if (text == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 8, 0),
      child: Row(
        children: [
          Expanded(child: Text(text, style: context.text.bodySmall)),
          TextButton(
            onPressed:
                busy
                    ? null
                    : () => ref.read(syncRunnerProvider)?.sync(group.id),
            child: Text(busy ? l.syncing : l.tryAgain),
          ),
        ],
      ),
    );
  }
}
