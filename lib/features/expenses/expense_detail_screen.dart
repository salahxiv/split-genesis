import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/catalog.dart';
import '../../app/context.dart';
import '../../app/providers.dart';
import '../../data/store.dart';
import '../../domain/group_data.dart';
import '../../domain/models.dart';
import '../../widgets/common.dart';
import '../../widgets/rate_prompt.dart';
import '../../widgets/with_group.dart';
import '../groups/history_screen.dart';
import 'expense_editor_screen.dart';
import 'expense_text.dart';

/// One expense as a receipt.
class ExpenseDetailScreen extends ConsumerWidget {
  const ExpenseDetailScreen({
    super.key,
    required this.groupId,
    required this.expenseId,
  });

  final String groupId;
  final String expenseId;

  @override
  Widget build(BuildContext context, WidgetRef ref) => WithGroup(
    id: groupId,
    builder: (context, g) {
      final l = context.l10n;
      final item = g.item(expenseId);
      if (item is! ExpenseItem) {
        // Deleted on another device while it was open here.
        return Scaffold(appBar: AppBar(), body: Lead(l.expenseGone));
      }
      return _detail(context, ref, g, item);
    },
  );

  Widget _detail(
    BuildContext context,
    WidgetRef ref,
    GroupData g,
    ExpenseItem item,
  ) {
    final l = context.l10n;
    final e = item.expense;
    final canEdit = g.row.syncState != GroupSyncState.removed;
    String money(int v) => context.money.format(v, e.currency);
    String name(String id) => id == g.me ? l.you : g.name(id);
    const pad = EdgeInsets.symmetric(horizontal: 16, vertical: 4);

    Future<void> delete() async {
      final store = ref.read(storeProvider);
      final messenger = ScaffoldMessenger.of(context);
      Navigator.pop(context);
      await store.write(g.id, [Write.delete(EntryType.expense, e.id)]);
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(l.deleted),
            action: SnackBarAction(
              label: l.undo,
              onPressed:
                  () => store.write(g.id, [
                    Write.restore(EntryType.expense, e.id),
                  ]),
            ),
          ),
        );
    }

    void edit() => context.push(
      ExpenseEditorScreen(group: g, existing: item),
      fullscreen: true,
    );

    return Scaffold(
      appBar: AppBar(
        actions: [
          if (canEdit)
            IconButton(
              tooltip: l.delete,
              icon: const Icon(Icons.delete_outline),
              onPressed: delete,
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 32),
        children: [
          if (e.needsReview) Marked(l.reviewThis),
          if (g.ledger.missingRates.contains(e.id))
            Marked(
              l.rateMissingLong,
              actions: [if (canEdit) (l.enterRate, edit)],
            ),
          if (item.entry.rejected != null) Marked(l.refusedThis),
          Container(
            margin: const EdgeInsets.fromLTRB(20, 8, 20, 0),
            padding: const EdgeInsets.fromLTRB(0, 20, 0, 12),
            color: context.colors.sheet,
            child: Column(
              children: [
                Icon(
                  categoryOf(e.category).icon,
                  size: 28,
                  color: context.colors.soft,
                ),
                const SizedBox(height: 8),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Semantics(
                    header: true,
                    child: Text(
                      expenseTitle(context, e),
                      textAlign: TextAlign.center,
                      style: context.text.titleLarge,
                    ),
                  ),
                ),
                Text(context.day(e.date), style: context.text.bodySmall),
                const SizedBox(height: 8),
                Text(
                  money(e.isRefund ? -e.amount : e.amount),
                  style: context.text.headlineMedium,
                ),
                if (e.rate case final rate?)
                  Text(
                    convertedText(
                      context,
                      rate,
                      e.isRefund ? -e.amount : e.amount,
                    ),
                    style: context.text.bodySmall,
                  ),
                const Divider(height: 28),
                _heading(context, e.isRefund ? l.whoGot : l.whoPaid),
                for (final p in e.payers.entries)
                  AmountRow(
                    title: name(p.key),
                    amount: money(p.value),
                    divider: false,
                    padding: pad,
                  ),
                const Divider(height: 28),
                _heading(
                  context,
                  l.splitHow(splitText(context, g, e.mode, e.shares.keys)),
                ),
                for (final s in e.shares.entries)
                  AmountRow(
                    title: name(s.key),
                    amount: money(s.value),
                    divider: false,
                    padding: pad,
                  ),
                if (e.note.isNotEmpty) ...[
                  const Divider(height: 28),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Text(e.note, style: context.text.bodyLarge),
                  ),
                ],
                if (e.recurringId != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                    child: Text(
                      l.fromRepetition,
                      style: context.text.bodySmall,
                    ),
                  ),
                if (g.delivery(item.entry) == Delivery.waiting)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                    child: Text(l.notSentYet, style: context.text.bodySmall),
                  ),
              ],
            ),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 20),
            child: TornEdge(),
          ),
          SectionTitle(l.history),
          HistoryList(group: g, type: EntryType.expense, entryId: e.id),
        ],
      ),
      bottomNavigationBar:
          canEdit ? BottomAction(label: l.edit, onPressed: edit) : null,
    );
  }

  Widget _heading(BuildContext context, String text) => Align(
    alignment: AlignmentDirectional.centerStart,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Text(text, style: context.text.titleSmall),
    ),
  );
}
