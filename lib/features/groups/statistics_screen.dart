import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../app/catalog.dart';
import '../../app/context.dart';
import '../../domain/group_data.dart';
import '../../widgets/common.dart';
import '../../widgets/with_group.dart';

/// Sums over all expenses, in the currency of the group. Payments between
/// members are not spending and do not count.
class GroupStatistics {
  GroupStatistics(GroupData g) {
    final counted = {
      for (final lines in g.ledger.lines.values)
        for (final line in lines)
          if (!line.isPayment) line.sourceId,
    };
    for (final e in g.expenses) {
      if (!counted.contains(e.id)) continue;
      final amount =
          e.currency == g.currency ? e.amount : e.rate!.convert(e.amount)!;
      final value = e.isRefund ? -amount : amount;
      final category = categoryOf(e.category).key;
      total += value;
      byCategory[category] = (byCategory[category] ?? 0) + value;
      final month = DateTime(e.date.year, e.date.month);
      byMonth[month] = (byMonth[month] ?? 0) + value;
    }
    for (final MapEntry(key: member, value: lines) in g.ledger.lines.entries) {
      var paid = 0;
      var share = 0;
      for (final line in lines) {
        if (line.isPayment) continue;
        paid += line.paid;
        share += line.owed;
      }
      if (paid != 0 || share != 0) byMember[member] = (paid, share);
    }
  }

  var total = 0;
  final byCategory = <String, int>{};
  final byMonth = <DateTime, int>{};

  /// Paid and own share.
  final byMember = <String, (int, int)>{};
}

class StatisticsScreen extends StatelessWidget {
  const StatisticsScreen({super.key, required this.groupId});

  final String groupId;

  @override
  Widget build(BuildContext context) => WithGroup(
    id: groupId,
    builder: (context, g) {
      final l = context.l10n;
      final s = GroupStatistics(g);
      String money(int v) => context.money.format(v, g.currency);
      final mine = s.byMember[g.me]?.$2;
      final categories =
          s.byCategory.entries.toList()
            ..sort((a, b) => b.value.compareTo(a.value));
      final months =
          s.byMonth.entries.toList()..sort((a, b) => b.key.compareTo(a.key));
      final locale = Localizations.localeOf(context).toLanguageTag();
      return Scaffold(
        appBar: AppBar(title: Text(l.statistics)),
        body: ListView(
          padding: const EdgeInsets.only(bottom: 32),
          children: [
            Lead(
              l.spentTogether(money(s.total)),
              sub: mine == null ? null : l.yourShare(money(mine)),
            ),
            if (g.ledger.missingRates.isNotEmpty)
              Marked(l.missingRates(g.ledger.missingRates.length)),
            SectionTitle(l.byCategory),
            for (final MapEntry(:key, :value) in categories)
              _Bar(
                icon: categoryOf(key).icon,
                label: categoryOf(key).label(l),
                amount: money(value),
                part: value / categories.first.value,
              ),
            SectionTitle(l.byPerson),
            for (final MapEntry(:key, value: (paid, share))
                in s.byMember.entries)
              AmountRow(
                title: key == g.me ? l.you : g.name(key),
                subtitle: l.linePaid(money(paid)),
                amount: money(share),
                amountNote: l.ownShare,
              ),
            SectionTitle(l.byMonth),
            for (final MapEntry(:key, :value) in months)
              _Bar(
                label: DateFormat.yMMMM(locale).format(key),
                amount: money(value),
                part:
                    value / months.fold(1, (a, m) => m.value > a ? m.value : a),
              ),
          ],
        ),
      );
    },
  );
}

class _Bar extends StatelessWidget {
  const _Bar({
    required this.label,
    required this.amount,
    required this.part,
    this.icon,
  });

  final IconData? icon;
  final String label;
  final String amount;
  final double part;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (icon != null) ...[
                Icon(icon, size: 20, color: context.colors.soft),
                const SizedBox(width: 10),
              ],
              Expanded(child: Text(label, style: context.text.bodyLarge)),
              const SizedBox(width: 12),
              Text(amount, style: context.text.titleMedium),
            ],
          ),
          const SizedBox(height: 6),
          FractionallySizedBox(
            widthFactor: part.isFinite ? part.clamp(0.0, 1.0) : 0,
            child: Container(
              height: 6,
              decoration: BoxDecoration(
                color: context.colors.pen,
                borderRadius: BorderRadius.circular(3),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
