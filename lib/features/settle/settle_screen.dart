import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';
import 'package:sqflite/sqflite.dart' show DatabaseException;
import 'package:uuid/uuid.dart';

import '../../app/context.dart';
import '../../app/providers.dart';
import '../../core/money/ledger.dart';
import '../../data/store.dart';
import '../../domain/group_data.dart';
import '../../domain/models.dart';
import '../../widgets/common.dart';
import '../../widgets/one_at_a_time.dart';
import '../../widgets/with_group.dart';
import '../groups/notices.dart';
import 'giro_code_screen.dart';
import 'payment_editor_screen.dart';

/// Who should pay whom so that everybody is settled.
class SettleScreen extends ConsumerWidget {
  const SettleScreen({super.key, required this.groupId});

  final String groupId;

  @override
  Widget build(BuildContext context, WidgetRef ref) => WithGroup(
    id: groupId,
    builder: (context, g) {
      final l = context.l10n;
      final transfers = g.ledger.suggestTransfers();
      // What concerns me comes first.
      final mine = [
        for (final t in transfers)
          if (t.from == g.me || t.to == g.me) t,
      ];
      final others = [
        for (final t in transfers)
          if (t.from != g.me && t.to != g.me) t,
      ];
      final canEdit = g.row.syncState != GroupSyncState.removed;
      return Scaffold(
        appBar: AppBar(title: Text(l.settleUp)),
        body: ListView(
          padding: const EdgeInsets.only(bottom: 24),
          children: [
            if (transfers.isNotEmpty)
              Lead(l.transfersNeeded(transfers.length), sub: l.transfersHint)
            else if (g.isComplete)
              Lead(l.allSettled),
            ...balanceNotices(context, g),
            const SizedBox(height: 12),
            OneAtATime(
              builder:
                  (context, run) => Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final t in [...mine, ...others])
                        _Transfer(
                          group: g,
                          transfer: t,
                          canEdit: canEdit,
                          run: run,
                        ),
                    ],
                  ),
            ),
            if (canEdit && g.active.length > 1)
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: TextButton(
                    onPressed:
                        () => context.push(
                          PaymentEditorScreen(group: g),
                          fullscreen: true,
                        ),
                    child: Text(l.otherPayment),
                  ),
                ),
              ),
          ],
        ),
      );
    },
  );
}

class _Transfer extends ConsumerWidget {
  const _Transfer({
    required this.group,
    required this.transfer,
    required this.canEdit,
    required this.run,
  });

  final GroupData group;
  final Transfer transfer;
  final bool canEdit;
  final void Function(Future<void> Function() action) run;

  Future<void> _paid(BuildContext context, WidgetRef ref) async {
    final l = context.l10n;
    final store = ref.read(storeProvider);
    final now = DateTime.now();
    final id = const Uuid().v4();
    final g = group;
    final messenger = ScaffoldMessenger.of(context);
    final done = await context.save(
      () => store.write(g.id, [
        Write(
          EntryType.payment,
          id,
          Payment(
            id: id,
            from: transfer.from,
            to: transfer.to,
            amount: transfer.amount,
            currency: g.currency,
            date: DateTime(now.year, now.month, now.day),
          ).toJson(),
        ),
      ]),
    );
    if (!done) return;
    messenger.note(
      l.paymentSaved,
      action: l.undo,
      onAction:
          () => messenger.save(
            l,
            () => store.write(g.id, [Write.delete(EntryType.payment, id)]),
          ),
    );
    // In a large group it can take a while until this transfer is gone.
    if (!context.mounted) return;
    ref.invalidate(groupProvider(g.id));
    try {
      await ref.read(groupProvider(g.id).future);
    } on DatabaseException {
      // The screen says so itself.
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final g = group;
    final t = transfer;
    final amount = context.money.format(t.amount, g.currency);
    final sentence =
        t.from == g.me
            ? l.youPay(g.name(t.to), amount)
            : t.to == g.me
            ? l.paysYou(g.name(t.from), amount)
            : l.pays(g.name(t.from), g.name(t.to), amount);
    return Container(
      margin: const EdgeInsets.fromLTRB(20, 0, 20, 10),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
      decoration: BoxDecoration(
        color: context.colors.sheet,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(sentence, style: context.text.titleLarge),
          Wrap(
            spacing: 16,
            children: [
              if (canEdit)
                TextButton(
                  style: TextButton.styleFrom(padding: EdgeInsets.zero),
                  onPressed: () => run(() => _paid(context, ref)),
                  child: Text(l.markPaid),
                ),
              if (canEdit)
                TextButton(
                  style: TextButton.styleFrom(padding: EdgeInsets.zero),
                  onPressed:
                      () => context.push(
                        PaymentEditorScreen(group: g, suggestion: t),
                        fullscreen: true,
                      ),
                  child: Text(l.partOfIt),
                ),
              if (t.to == g.me && g.currency == 'EUR')
                TextButton(
                  style: TextButton.styleFrom(padding: EdgeInsets.zero),
                  onPressed:
                      () => context.push(
                        GiroCodeScreen(
                          cents: t.amount,
                          groupName: g.info.name,
                          from: g.name(t.from),
                        ),
                      ),
                  child: Text(l.showGiroCode),
                ),
              if (t.from != g.me)
                Builder(
                  builder:
                      (button) => TextButton(
                        style: TextButton.styleFrom(padding: EdgeInsets.zero),
                        onPressed: () => _remind(context, button, amount),
                        child: Text(l.remind),
                      ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _remind(
    BuildContext context,
    BuildContext button,
    String amount,
  ) async {
    final box = button.findRenderObject() as RenderBox?;
    await Share.share(
      context.l10n.reminder(
        group.name(transfer.from),
        amount,
        transfer.to == group.me
            ? context.l10n.meObject
            : group.name(transfer.to),
        group.info.name,
      ),
      sharePositionOrigin:
          box == null ? null : box.localToGlobal(Offset.zero) & box.size,
    );
  }
}
