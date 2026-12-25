import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/catalog.dart';
import '../../app/context.dart';
import '../../app/providers.dart';
import '../../data/store.dart';
import '../../domain/group_data.dart';
import '../../widgets/common.dart';
import '../../widgets/pull_to_sync.dart';
import '../settings/settings_screen.dart';
import '../sharing/join_screen.dart';
import 'group_editor_screen.dart';
import 'group_screen.dart';
import 'notices.dart';

/// The first screen: all groups and what is open in each of them.
class OverviewScreen extends ConsumerWidget {
  const OverviewScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final groups = ref.watch(groupsProvider);
    final list = groups.valueOrNull;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Split Genesis'),
        actions: [
          IconButton(
            tooltip: l.join,
            icon: const Icon(Icons.qr_code_scanner),
            onPressed: () => context.push(const JoinScreen()),
          ),
          IconButton(
            tooltip: l.settings,
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => context.push(const SettingsScreen()),
          ),
        ],
      ),
      body:
          list == null
              ? groups.hasError
                  ? LoadError(onRetry: () => ref.invalidate(groupsProvider))
                  : null
              : PullToSync(
                groups: list,
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.only(bottom: 24),
                  children: [
                    if (ref.watch(importFailedProvider))
                      Marked(
                        l.importFailed,
                        actions: [
                          (
                            l.tryAgain,
                            () =>
                                ref.read(importFailedProvider.notifier).retry(),
                          ),
                        ],
                      ),
                    if (list.any(isSignedOut)) const SignedOutNotice(),
                    if (list.isEmpty)
                      Lead(l.noGroups, sub: l.noGroupsHint)
                    else ...[
                      _Total(list),
                      const SizedBox(height: 16),
                      for (final g in list) _GroupRow(g),
                    ],
                  ],
                ),
              ),
      bottomNavigationBar:
          list == null
              ? null
              : BottomAction(
                label: l.newGroup,
                onPressed: () => context.push(const GroupEditorScreen()),
              ),
    );
  }
}

/// What I get and what I owe over all groups, separately for every currency.
class _Total extends StatelessWidget {
  const _Total(this.groups);

  final List<GroupData> groups;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    // Not offset against each other: these are different people, and both
    // sides still have to pay.
    final get = <String, int>{};
    final owe = <String, int>{};
    for (final g in groups) {
      final mine = g.me == null ? 0 : g.balance(g.me!);
      if (mine == 0) continue;
      final sums = mine > 0 ? get : owe;
      sums[g.currency] = (sums[g.currency] ?? 0) + mine;
    }
    if (get.isEmpty && owe.isEmpty) {
      final sure = groups.every(
        (g) =>
            g.me != null &&
            g.ledger.missingRates.isEmpty &&
            g.ledger.incomplete.isEmpty,
      );
      return sure ? Lead(l.youSettled) : const SizedBox.shrink();
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final MapEntry(key: currency, value: sum) in [
          ...get.entries,
          ...owe.entries,
        ])
          Lead(
            sum > 0
                ? l.totalGet(context.money.format(sum, currency))
                : l.totalOwe(context.money.format(-sum, currency)),
            color: context.colors.of(sum),
          ),
      ],
    );
  }
}

class _GroupRow extends StatelessWidget {
  const _GroupRow(this.group);

  final GroupData group;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final me = group.me;
    final mine = me == null ? 0 : group.balance(me);
    final attention =
        group.conflicts.isNotEmpty ||
        group.refused > 0 ||
        group.row.syncState == GroupSyncState.removed;
    return AmountRow(
      leading: Icon(
        groupIconOf(group.info.icon).icon,
        color: context.colors.pen,
      ),
      title: group.info.name,
      subtitle: l.people(group.active.length),
      badge:
          attention
              ? const Highlight.needsYou()
              : group.pending > 0
              ? Text(l.waiting(group.pending), style: context.text.bodySmall)
              : null,
      amount: mine == 0 ? '' : context.money.format(mine.abs(), group.currency),
      amountColor: context.colors.of(mine),
      amountNote:
          mine > 0
              ? l.noteGet
              : mine < 0
              ? l.noteOwe
              : me == null
              ? ''
              : l.noteSettled,
      onTap: () => context.push(GroupScreen(groupId: group.id)),
    );
  }
}
