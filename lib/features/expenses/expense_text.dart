import 'package:flutter/widgets.dart';

import '../../app/catalog.dart';
import '../../app/context.dart';
import '../../core/money/split.dart';
import '../../domain/group_data.dart';
import '../../domain/models.dart';

/// The title, or the category if none was entered.
String expenseTitle(BuildContext context, Expense e) =>
    e.title.isNotEmpty ? e.title : categoryOf(e.category).label(context.l10n);

/// `You`, `Anna` or `2 people`.
String payerName(BuildContext context, GroupData g, Iterable<String> payers) =>
    switch (payers.toList()) {
      [final one] => one == g.me ? context.l10n.you : g.name(one),
      final several => context.l10n.people(several.length),
    };

/// The part of the sentence after the name: `have paid`.
String paidVerb(
  BuildContext context,
  GroupData g,
  Iterable<String> payers, {
  required bool isRefund,
}) {
  final l = context.l10n;
  final one = payers.length == 1;
  final me = one && payers.first == g.me;
  return isRefund
      ? (me
          ? l.gotYou
          : one
          ? l.gotOne
          : l.gotMany)
      : (me
          ? l.paidYou
          : one
          ? l.paidOne
          : l.paidMany);
}

/// `Anna has paid`
String payerSentence(BuildContext context, GroupData g, Expense e) =>
    e.payers.isEmpty
        ? context.l10n.nobodyPaid
        : '${payerName(context, g, e.payers.keys)} '
            '${paidVerb(context, g, e.payers.keys, isRefund: e.isRefund)}';

/// `equally for all`, `by shares`
String splitText(
  BuildContext context,
  GroupData g,
  SplitMode mode,
  Iterable<String> participants,
) {
  final l = context.l10n;
  switch (mode) {
    case SplitMode.equal:
      final everybody = {for (final m in g.active) m.id};
      final people = participants.toSet();
      if (people.length == everybody.length && people.containsAll(everybody)) {
        return l.equalForAll;
      }
      return people.length == 1
          ? l.onlyFor(payerNameFor(context, g, people.single))
          : l.equalForSome(people.length);
    case SplitMode.shares:
      return l.byShares;
    case SplitMode.exact:
      return l.byAmounts;
    case SplitMode.percent:
      return l.byPercent;
  }
}

/// `you` or the name, in the middle of a sentence.
String payerNameFor(BuildContext context, GroupData g, String id) =>
    id == g.me ? context.l10n.youObject : g.name(id);

/// `every month`, `every 2 weeks`
String repeatText(BuildContext context, RecurrenceUnit unit, int every) {
  final l = context.l10n;
  return switch (unit) {
    RecurrenceUnit.week => l.everyWeeks(every),
    RecurrenceUnit.month => l.everyMonths(every),
    RecurrenceUnit.year => l.everyYears(every),
  };
}
