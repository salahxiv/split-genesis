import 'package:flutter/material.dart';

import '../app/context.dart';
import '../domain/group_data.dart';

/// Everybody on one centre line: on the right who gets money back, on the left
/// who still has to pay. Both sides are always equally long together.
class BalanceScale extends StatelessWidget {
  const BalanceScale({super.key, required this.group, required this.onTap});

  final GroupData group;

  /// Opens the explanation of a member's balance.
  final ValueChanged<String> onTap;

  @override
  Widget build(BuildContext context) {
    final members = group.withBalance;
    final longest = members.fold(1, (a, m) {
      final b = group.balance(m.id).abs();
      return b > a ? b : a;
    });
    return Container(
      margin: const EdgeInsets.fromLTRB(20, 16, 20, 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: context.colors.sheet,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        children: [
          for (final m in members)
            _Row(
              name: m.id == group.me ? context.l10n.you : m.name,
              description: context.l10n.scaleRow(
                balanceText(context, group, m.id),
              ),
              amount: group.balance(m.id),
              currency: group.currency,
              share: group.balance(m.id).abs() / longest,
              onTap: () => onTap(m.id),
            ),
        ],
      ),
    );
  }
}

/// `Anna gets €12.00`, `You still pay €3.50`, `Ben is settled`.
String balanceText(BuildContext context, GroupData group, String memberId) {
  final l = context.l10n;
  final b = group.balance(memberId);
  final amount = context.money.format(b.abs(), group.currency);
  // Zero can also mean that something does not count yet.
  final sure = group.isComplete;
  if (memberId == group.me) {
    return b > 0
        ? l.youGet(amount)
        : b < 0
        ? l.youOwe(amount)
        : sure
        ? l.youSettled
        : l.youUnsure;
  }
  final name = group.name(memberId);
  return b > 0
      ? l.memberGets(name, amount)
      : b < 0
      ? l.memberOwes(name, amount)
      : sure
      ? l.memberSettled(name)
      : l.memberUnsure(name);
}

class _Row extends StatelessWidget {
  const _Row({
    required this.name,
    required this.description,
    required this.amount,
    required this.currency,
    required this.share,
    required this.onTap,
  });

  final String name;
  final String description;
  final int amount;
  final String currency;
  final double share;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = context.colors.of(amount);
    final label = Text(name, style: context.text.bodyMedium);
    final value = Text(
      context.money.format(amount.abs(), currency),
      style: context.text.labelLarge?.copyWith(color: color, fontSize: 15),
    );
    Widget half(
      Widget child, {
      required bool left,
      required bool bar,
    }) => Expanded(
      child: Stack(
        alignment: left ? Alignment.centerRight : Alignment.centerLeft,
        children: [
          if (bar && share > 0)
            Positioned.fill(
              child: FractionallySizedBox(
                alignment: left ? Alignment.centerRight : Alignment.centerLeft,
                widthFactor: share.clamp(0.02, 1),
                child: Container(
                  margin: const EdgeInsets.symmetric(vertical: 8),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.horizontal(
                      left: Radius.circular(left ? 6 : 0),
                      right: Radius.circular(left ? 0 : 6),
                    ),
                  ),
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
            child: child,
          ),
        ],
      ),
    );

    return Semantics(
      button: true,
      label: description,
      excludeSemantics: true,
      onTap: onTap,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: IntrinsicHeight(
            child: Row(
              children: [
                half(amount < 0 ? value : label, left: true, bar: amount < 0),
                Container(width: 2, color: context.colors.ink),
                half(amount < 0 ? label : value, left: false, bar: amount > 0),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
