import 'package:flutter/material.dart';

import '../../app/context.dart';
import '../../core/money/ledger.dart';
import '../../domain/group_data.dart';
import '../../widgets/balance_scale.dart';
import '../../widgets/common.dart';
import '../../widgets/with_group.dart';
import '../expenses/expense_detail_screen.dart';
import '../expenses/expense_text.dart';
import '../settle/payment_editor_screen.dart';

/// Explains a balance like a receipt: one line per entry, the sum below.
class WhyScreen extends StatelessWidget {
  const WhyScreen({super.key, required this.groupId, required this.memberId});

  final String groupId;
  final String memberId;

  @override
  Widget build(BuildContext context) => WithGroup(
    id: groupId,
    builder: (context, g) {
      final l = context.l10n;
      final byId = {
        for (final line in g.ledger.lines[memberId] ?? const <LedgerLine>[])
          line.sourceId: line,
      };
      // In the order of the group's list.
      final lines = [
        for (final i in g.timeline)
          if (byId[i.id] case final line?) (i, line),
      ];
      final balance = g.balance(memberId);
      String money(int v) => context.money.signed(v, g.currency);
      var paid = 0;
      var owed = 0;
      var payments = 0;
      for (final (_, line) in lines) {
        if (line.isPayment) {
          payments += line.effect;
        } else {
          paid += line.paid;
          owed += line.owed;
        }
      }
      Widget sum(String label, int value) => AmountRow(
        title: label,
        amount: money(value),
        divider: false,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
      );

      return Scaffold(
        appBar: AppBar(
          title: Text(memberId == g.me ? l.you : g.name(memberId)),
        ),
        body: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: Lead(
                balanceText(context, g, memberId),
                color: context.colors.of(balance),
                sub: lines.isEmpty ? l.noEntriesYet : l.whyHint,
              ),
            ),
            if (lines.isNotEmpty)
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                sliver: SliverMainAxisGroup(
                  slivers: [
                    SliverList.builder(
                      itemCount: lines.length,
                      itemBuilder: (context, i) {
                        final (item, line) = lines[i];
                        return Material(
                          color: context.colors.sheet,
                          child: _line(context, g, item, line),
                        );
                      },
                    ),
                    SliverToBoxAdapter(
                      child: Container(
                        color: context.colors.sheet,
                        padding: const EdgeInsets.only(top: 8, bottom: 8),
                        child: Column(
                          children: [
                            sum(l.sumPaid, paid),
                            sum(l.sumShare, -owed),
                            if (payments != 0) sum(l.sumPayments, payments),
                            Divider(
                              thickness: 2,
                              height: 12,
                              color: context.colors.ink,
                            ),
                            AmountRow(
                              title: l.total,
                              amount: money(balance),
                              amountColor: context.colors.of(balance),
                              divider: false,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            const SliverPadding(
              padding: EdgeInsets.fromLTRB(20, 0, 20, 32),
              sliver: SliverToBoxAdapter(child: TornEdge()),
            ),
          ],
        ),
      );
    },
  );

  Widget _line(
    BuildContext context,
    GroupData g,
    TimelineItem item,
    LedgerLine line,
  ) {
    final l = context.l10n;
    String money(int v) => context.money.format(v, g.currency);
    final amount = context.money.signed(line.effect, g.currency);
    const padding = EdgeInsets.symmetric(horizontal: 16, vertical: 10);
    return switch (item) {
      ExpenseItem(expense: final e) => AmountRow(
        title: expenseTitle(context, e),
        subtitle: [
          context.shortDay(e.date),
          if (line.paid != 0) l.linePaid(money(line.paid)),
          if (line.owed != 0) l.lineShare(money(line.owed)),
        ].join('\n'),
        amount: amount,
        amountColor: context.colors.of(line.effect),
        padding: padding,
        onTap:
            () => context.push(
              ExpenseDetailScreen(groupId: g.id, expenseId: e.id),
            ),
      ),
      PaymentItem(payment: final p) => AmountRow(
        title: l.paymentTitle(g.name(p.from), g.name(p.to)),
        subtitle: context.shortDay(p.date),
        amount: amount,
        amountColor: context.colors.of(line.effect),
        padding: padding,
        onTap:
            () => context.push(PaymentEditorScreen(group: g, existing: item)),
      ),
    };
  }
}
