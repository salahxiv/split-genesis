import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_theme.dart';
import '../../../l10n/app_localizations.dart';
import '../../expenses/models/expense_category.dart';
import '../../balances/providers/balances_provider.dart';
import '../../expenses/providers/expenses_provider.dart';
import '../../settlements/providers/settlements_provider.dart';

class MemberDetailScreen extends ConsumerWidget {
  final String memberId;
  final String groupId;
  final String memberName;

  const MemberDetailScreen({
    super.key,
    required this.memberId,
    required this.groupId,
    required this.memberName,
  });

  Color _avatarColor(String name) {
    const colors = [
      Color(0xFF5856D6),
      Color(0xFFFF9500),
      Color(0xFFFF2D55),
      Color(0xFF34C759),
      Color(0xFF007AFF),
      Color(0xFFAF52DE),
      Color(0xFFFF6B35),
      Color(0xFF30B0C7),
    ];
    final index = name.isNotEmpty ? name.codeUnitAt(0) % colors.length : 0;
    return colors[index];
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    final expensesAsync = ref.watch(expensesProvider(groupId));
    final payersAsync = ref.watch(expensePayersByGroupProvider(groupId));
    final settlementsAsync = ref.watch(settlementRecordsProvider(groupId));
    final splitsAsync = ref.watch(watchedSplitsByGroupProvider(groupId));

    final isLoading =
        expensesAsync.isLoading ||
        payersAsync.isLoading ||
        settlementsAsync.isLoading ||
        splitsAsync.isLoading;

    final hasError =
        expensesAsync.hasError ||
        payersAsync.hasError ||
        settlementsAsync.hasError ||
        splitsAsync.hasError;

    if (isLoading) {
      return Scaffold(
        backgroundColor: isDark ? AppTheme.darkCard : const Color(0xFFF2F2F7),
        appBar: AppBar(
          backgroundColor: isDark ? AppTheme.darkCard : const Color(0xFFF2F2F7),
          title: Text(memberName),
          leading: CupertinoButton(
            padding: EdgeInsets.zero,
            onPressed: () => Navigator.of(context).pop(),
            child: const Icon(CupertinoIcons.back, size: 28),
          ),
        ),
        body: const Center(child: CupertinoActivityIndicator(radius: 14)),
      );
    }

    if (hasError) {
      return Scaffold(
        backgroundColor: isDark ? AppTheme.darkCard : const Color(0xFFF2F2F7),
        appBar: AppBar(
          backgroundColor: isDark ? AppTheme.darkCard : const Color(0xFFF2F2F7),
          title: Text(memberName),
          leading: CupertinoButton(
            padding: EdgeInsets.zero,
            onPressed: () => Navigator.of(context).pop(),
            child: const Icon(CupertinoIcons.back, size: 28),
          ),
        ),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: colorScheme.error.withAlpha(20),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  CupertinoIcons.exclamationmark_circle,
                  size: 36,
                  color: colorScheme.error,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                l10n.memberDetailLoadError,
                style: theme.textTheme.bodyLarge,
              ),
            ],
          ),
        ),
      );
    }

    final allExpenses = expensesAsync.value ?? [];
    final allPayers = payersAsync.value ?? [];
    final allSettlements = settlementsAsync.value ?? [];
    final allSplits = splitsAsync.value ?? [];

    // Expenses this member paid (at least partially)
    final memberPayerEntries =
        allPayers.where((p) => p.memberId == memberId).toList();
    final paidExpenseIds = memberPayerEntries.map((p) => p.expenseId).toSet();
    final expensesPaid =
        allExpenses.where((e) => paidExpenseIds.contains(e.id)).toList();

    // Splits this member is involved in
    final memberSplits =
        allSplits.where((s) => s.memberId == memberId).toList();
    final splitExpenseIds = memberSplits.map((s) => s.expenseId).toSet();

    // All expenses this member is involved in (paid or split)
    final involvedExpenseIds = {...paidExpenseIds, ...splitExpenseIds};
    final expensesInvolved =
        allExpenses.where((e) => involvedExpenseIds.contains(e.id)).toList();

    // Settlements involving this member
    final memberSettlements =
        allSettlements
            .where(
              (s) => s.fromMemberId == memberId || s.toMemberId == memberId,
            )
            .toList();

    // Balance calculation
    double totalPaid = 0.0;
    for (final payer in memberPayerEntries) {
      totalPaid += payer.amount;
    }

    double totalOwes = 0.0;
    for (final split in memberSplits) {
      totalOwes += split.amount;
    }

    // Also factor in settlements
    double settlementAdjustment = 0.0;
    for (final s in memberSettlements) {
      if (s.fromMemberId == memberId) {
        settlementAdjustment -= s.amount;
      } else if (s.toMemberId == memberId) {
        settlementAdjustment += s.amount;
      }
    }

    final netBalance = totalPaid - totalOwes + settlementAdjustment;

    final avatarColor = _avatarColor(memberName);
    final initial = memberName.isNotEmpty ? memberName[0].toUpperCase() : '?';

    return Scaffold(
      backgroundColor: isDark ? AppTheme.darkCard : const Color(0xFFF2F2F7),
      body: CustomScrollView(
        slivers: [
          // App Bar
          SliverAppBar(
            pinned: true,
            expandedHeight: 280,
            backgroundColor:
                isDark ? AppTheme.darkCard : const Color(0xFFF2F2F7),
            leading: CupertinoButton(
              padding: EdgeInsets.zero,
              onPressed: () => Navigator.of(context).pop(),
              child: Icon(
                CupertinoIcons.back,
                size: 28,
                color: isDark ? Colors.white : Colors.black,
              ),
            ),
            flexibleSpace: FlexibleSpaceBar(
              background: _ProfileHeader(
                initial: initial,
                memberName: memberName,
                avatarColor: avatarColor,
                netBalance: netBalance,
                isDark: isDark,
                theme: theme,
              ),
            ),
          ),

          // Stats row
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppTheme.paddingM,
                vertical: AppTheme.paddingS,
              ),
              child: _StatsRow(
                expensesPaidCount: expensesPaid.length,
                expensesInvolvedCount: expensesInvolved.length,
                settlementsCount: memberSettlements.length,
                isDark: isDark,
                theme: theme,
              ),
            ),
          ),

          // Transaction history header
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, AppTheme.paddingS),
              child: Text(
                l10n.memberDetailTransactionHistory,
                style: theme.textTheme.titleSmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.5,
                ),
              ),
            ),
          ),

          // Combined transaction list
          if (expensesInvolved.isEmpty && memberSettlements.isEmpty)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.all(40),
                child: Column(
                  children: [
                    Icon(
                      CupertinoIcons.doc_text,
                      size: 48,
                      color: colorScheme.onSurfaceVariant.withValues(
                        alpha: 0.4,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      l10n.memberDetailNoTransactions,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: colorScheme.onSurfaceVariant.withValues(
                          alpha: 0.6,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            )
          else
            _TransactionList(
              expenses: expensesInvolved,
              settlements: memberSettlements,
              memberId: memberId,
              memberPayers: memberPayerEntries,
              memberSplits: memberSplits,
              allPayers: allPayers,
              isDark: isDark,
              theme: theme,
            ),

          const SliverToBoxAdapter(child: SizedBox(height: 32)),
        ],
      ),
    );
  }
}

class _ProfileHeader extends StatelessWidget {
  final String initial;
  final String memberName;
  final Color avatarColor;
  final double netBalance;
  final bool isDark;
  final ThemeData theme;

  const _ProfileHeader({
    required this.initial,
    required this.memberName,
    required this.avatarColor,
    required this.netBalance,
    required this.isDark,
    required this.theme,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final balanceColor =
        netBalance > 0
            ? AppTheme.positiveColor
            : netBalance < 0
            ? AppTheme.negativeColor
            : theme.colorScheme.onSurfaceVariant;

    final balanceLabel =
        netBalance > 0
            ? l10n.memberDetailGetsBack
            : netBalance < 0
            ? l10n.memberDetailOwes
            : l10n.balanceSettled;

    final balanceAmount = netBalance.abs();

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            avatarColor.withAlpha(isDark ? 60 : 40),
            isDark ? AppTheme.darkCard : const Color(0xFFF2F2F7),
          ],
          stops: const [0.0, 1.0],
        ),
      ),
      padding: const EdgeInsets.fromLTRB(
        AppTheme.paddingM,
        80,
        AppTheme.paddingM,
        AppTheme.paddingL,
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          // Avatar with gradient ring
          Container(
            width: 92,
            height: 92,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [avatarColor.withAlpha(200), avatarColor],
              ),
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: avatarColor.withValues(alpha: 0.40),
                  blurRadius: 24,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            alignment: Alignment.center,
            child: Text(
              initial,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 38,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Member name
          Text(
            memberName,
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w700,
              letterSpacing: -0.3,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 10),

          // Balance pill
          AnimatedContainer(
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeOut,
            padding: const EdgeInsets.symmetric(
              horizontal: AppTheme.paddingM,
              vertical: 6,
            ),
            decoration: BoxDecoration(
              color:
                  netBalance == 0
                      ? theme.colorScheme.surfaceContainerHighest.withValues(
                        alpha: 0.7,
                      )
                      : balanceColor.withAlpha(isDark ? 50 : 30),
              borderRadius: BorderRadius.circular(20),
              border:
                  netBalance != 0
                      ? Border.all(color: balanceColor.withAlpha(60), width: 1)
                      : null,
            ),
            child:
                netBalance == 0
                    ? Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          CupertinoIcons.checkmark_circle_fill,
                          size: 14,
                          color: AppTheme.positiveColor,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          l10n.balanceSettled,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    )
                    : Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          memberName.split(' ').first,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: balanceColor.withAlpha(isDark ? 200 : 180),
                          ),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          balanceLabel,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: balanceColor.withAlpha(isDark ? 200 : 180),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          '\$${balanceAmount.toStringAsFixed(2)}',
                          style: theme.textTheme.bodyLarge?.copyWith(
                            color: balanceColor,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
          ),
        ],
      ),
    );
  }
}

class _StatsRow extends StatelessWidget {
  final int expensesPaidCount;
  final int expensesInvolvedCount;
  final int settlementsCount;
  final bool isDark;
  final ThemeData theme;

  const _StatsRow({
    required this.expensesPaidCount,
    required this.expensesInvolvedCount,
    required this.settlementsCount,
    required this.isDark,
    required this.theme,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Container(
      decoration: BoxDecoration(
        color: isDark ? AppTheme.darkCardHigher : Colors.white,
        borderRadius: BorderRadius.circular(AppTheme.radiusL),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.06),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          _StatCell(
            value: expensesPaidCount.toString(),
            label: l10n.memberDetailStatPaidFor,
            icon: CupertinoIcons.creditcard,
            iconColor: const Color(0xFF007AFF),
            theme: theme,
            isFirst: true,
          ),
          _VerticalDivider(isDark: isDark),
          _StatCell(
            value: expensesInvolvedCount.toString(),
            label: l10n.memberDetailStatInvolvedIn,
            icon: CupertinoIcons.doc_plaintext,
            iconColor: const Color(0xFFFF9500),
            theme: theme,
          ),
          _VerticalDivider(isDark: isDark),
          _StatCell(
            value: settlementsCount.toString(),
            label: l10n.memberDetailStatSettlements,
            icon: CupertinoIcons.arrow_right_arrow_left,
            iconColor: AppTheme.positiveColor,
            theme: theme,
            isLast: true,
          ),
        ],
      ),
    );
  }
}

class _VerticalDivider extends StatelessWidget {
  final bool isDark;

  const _VerticalDivider({required this.isDark});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 1,
      height: 52,
      color:
          isDark
              ? Colors.white.withValues(alpha: 0.08)
              : Colors.black.withValues(alpha: 0.08),
    );
  }
}

class _StatCell extends StatelessWidget {
  final String value;
  final String label;
  final IconData icon;
  final Color iconColor;
  final ThemeData theme;
  final bool isFirst;
  final bool isLast;

  const _StatCell({
    required this.value,
    required this.label,
    required this.icon,
    required this.iconColor,
    required this.theme,
    this.isFirst = false,
    this.isLast = false,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppTheme.paddingM),
        child: Column(
          children: [
            Icon(icon, color: iconColor, size: 22),
            const SizedBox(height: 4),
            Text(
              value,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            Text(
              label,
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

class _TransactionList extends StatelessWidget {
  final List expenses;
  final List settlements;
  final String memberId;
  final List memberPayers;
  final List memberSplits;
  final List allPayers;
  final bool isDark;
  final ThemeData theme;

  const _TransactionList({
    required this.expenses,
    required this.settlements,
    required this.memberId,
    required this.memberPayers,
    required this.memberSplits,
    required this.allPayers,
    required this.isDark,
    required this.theme,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    // Build combined list of items sorted by date desc
    final items = <_TransactionItem>[];

    for (final expense in expenses) {
      final paidAmount = memberPayers
          .where((p) => p.expenseId == expense.id)
          .fold<double>(0.0, (sum, p) => sum + p.amount);

      final splitAmount = memberSplits
          .where((s) => s.expenseId == expense.id)
          .fold<double>(0.0, (sum, s) => sum + s.amount);

      final isPayer = paidAmount > 0;

      items.add(
        _TransactionItem(
          id: expense.id,
          date: expense.expenseDate ?? expense.createdAt,
          isExpense: true,
          title: expense.description,
          subtitle:
              isPayer
                  ? l10n.memberDetailYouPaid(
                    '\$${paidAmount.toStringAsFixed(2)}',
                  )
                  : l10n.memberDetailYourShare(
                    '\$${splitAmount.toStringAsFixed(2)}',
                  ),
          amount: isPayer ? paidAmount : -splitAmount,
          category: expense.category,
          currency: expense.currency ?? 'USD',
          isPayer: isPayer,
        ),
      );
    }

    for (final settlement in settlements) {
      final isReceiver = settlement.toMemberId == memberId;
      final otherName =
          isReceiver ? settlement.fromMemberName : settlement.toMemberName;

      items.add(
        _TransactionItem(
          id: settlement.id,
          date: settlement.createdAt,
          isExpense: false,
          title:
              isReceiver
                  ? l10n.memberDetailPaymentFrom(otherName)
                  : l10n.memberDetailPaymentTo(otherName),
          subtitle:
              isReceiver ? l10n.memberDetailReceived : l10n.memberDetailSent,
          amount: isReceiver ? settlement.amount : -settlement.amount,
          category: null,
          currency: 'USD',
          isPayer: isReceiver,
        ),
      );
    }

    // Sort by date descending
    items.sort((a, b) {
      final dateA =
          a.date is DateTime
              ? a.date as DateTime
              : DateTime.tryParse(a.date.toString()) ?? DateTime(0);
      final dateB =
          b.date is DateTime
              ? b.date as DateTime
              : DateTime.tryParse(b.date.toString()) ?? DateTime(0);
      return dateB.compareTo(dateA);
    });

    return SliverList(
      delegate: SliverChildBuilderDelegate((context, index) {
        final item = items[index];
        final isLast = index == items.length - 1;
        return Padding(
          padding: EdgeInsets.fromLTRB(
            AppTheme.paddingM,
            index == 0 ? 0 : 0,
            AppTheme.paddingM,
            isLast ? 0 : 0,
          ),
          child: _TransactionTile(
            item: item,
            isFirst: index == 0,
            isLast: isLast,
            isDark: isDark,
            theme: theme,
          ),
        );
      }, childCount: items.length),
    );
  }
}

class _TransactionItem {
  final String id;
  final dynamic date;
  final bool isExpense;
  final String title;
  final String subtitle;
  final double amount;
  final String? category;
  final String currency;
  final bool isPayer;

  const _TransactionItem({
    required this.id,
    required this.date,
    required this.isExpense,
    required this.title,
    required this.subtitle,
    required this.amount,
    required this.category,
    required this.currency,
    required this.isPayer,
  });
}

class _TransactionTile extends StatelessWidget {
  final _TransactionItem item;
  final bool isFirst;
  final bool isLast;
  final bool isDark;
  final ThemeData theme;

  const _TransactionTile({
    required this.item,
    required this.isFirst,
    required this.isLast,
    required this.isDark,
    required this.theme,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = theme.colorScheme;

    DateTime? parsedDate;
    if (item.date is DateTime) {
      parsedDate = item.date as DateTime;
    } else if (item.date is String) {
      parsedDate = DateTime.tryParse(item.date as String);
    }

    final dateStr =
        parsedDate != null ? DateFormat('MMM d, yyyy').format(parsedDate) : '';

    final amountColor =
        item.amount > 0
            ? AppTheme.positiveColor
            : item.amount < 0
            ? AppTheme.negativeColor
            : colorScheme.onSurfaceVariant;

    final amountStr =
        item.amount >= 0
            ? '+\$${item.amount.toStringAsFixed(2)}'
            : '-\$${item.amount.abs().toStringAsFixed(2)}';

    Widget leadingIcon;
    if (item.isExpense && item.category != null) {
      final catData = getCategoryData(item.category!);
      leadingIcon = Container(
        width: 42,
        height: 42,
        decoration: BoxDecoration(
          color: catData.color.withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(AppTheme.radiusM),
        ),
        alignment: Alignment.center,
        child: Icon(catData.icon, color: catData.color, size: 20),
      );
    } else {
      leadingIcon = Container(
        width: 42,
        height: 42,
        decoration: BoxDecoration(
          color: AppTheme.positiveColor.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(AppTheme.radiusM),
        ),
        alignment: Alignment.center,
        child: Icon(
          CupertinoIcons.arrow_right_arrow_left,
          color: AppTheme.positiveColor,
          size: 22,
        ),
      );
    }

    final radius = BorderRadius.vertical(
      top: isFirst ? const Radius.circular(AppTheme.radiusL) : Radius.zero,
      bottom: isLast ? const Radius.circular(AppTheme.radiusL) : Radius.zero,
    );

    return Container(
      margin: EdgeInsets.symmetric(horizontal: AppTheme.paddingM),
      decoration: BoxDecoration(
        color: isDark ? AppTheme.darkCardHigher : Colors.white,
        borderRadius: radius,
        boxShadow:
            isFirst
                ? [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.06),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ]
                : null,
      ),
      child: Column(
        children: [
          if (!isFirst)
            Padding(
              padding: const EdgeInsets.only(left: 68),
              child: Divider(
                height: 1,
                thickness: 0.5,
                color:
                    isDark
                        ? Colors.white.withValues(alpha: 0.08)
                        : Colors.black.withValues(alpha: 0.08),
              ),
            ),
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppTheme.paddingM,
              vertical: 12,
            ),
            child: Row(
              children: [
                leadingIcon,
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.title,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        dateStr.isNotEmpty
                            ? '${item.subtitle} · $dateStr'
                            : item.subtitle,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  amountStr,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: amountColor,
                    fontWeight: FontWeight.w700,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
