import 'dart:math' show min;

import 'allocation.dart';
import 'exchange_rate.dart';

/// An expense or refund as the ledger sees it.
class LedgerExpense {
  const LedgerExpense({
    required this.id,
    required this.amount,
    required this.currency,
    required this.payers,
    required this.shares,
    this.rate,
    this.isRefund = false,
  });

  final String id;

  /// Always positive, in minor units of [currency].
  final int amount;
  final String currency;

  /// Rate into the group currency. Null if [currency] is the group currency or
  /// if the rate is not known yet.
  final ExchangeRate? rate;

  /// Minor units per member; both maps add up to [amount].
  final Map<String, int> payers;
  final Map<String, int> shares;

  /// Money that came back to the payers and is owed to the participants.
  final bool isRefund;
}

/// A payment that settles debt: [from] gave [to] money.
class LedgerPayment {
  const LedgerPayment({
    required this.id,
    required this.from,
    required this.to,
    required this.amount,
    required this.currency,
    this.rate,
  });

  final String id;
  final String from;
  final String to;
  final int amount;
  final String currency;
  final ExchangeRate? rate;
}

/// The effect of one expense or payment on one member, in group currency.
class LedgerLine {
  const LedgerLine({
    required this.sourceId,
    required this.isPayment,
    required this.paid,
    required this.owed,
  });

  final String sourceId;
  final bool isPayment;
  final int paid;
  final int owed;

  int get effect => paid - owed;
}

class Transfer {
  const Transfer({required this.from, required this.to, required this.amount});

  final String from;
  final String to;
  final int amount;
}

/// Balances of a group. Positive means the member gets money back.
class Ledger {
  const Ledger._(
    this.currency,
    this.balances,
    this.lines,
    this.missingRates,
    this.incomplete,
  );

  final String currency;
  final Map<String, int> balances;

  /// Why a balance is what it is: every line of a member adds up to exactly the
  /// member's balance.
  final Map<String, List<LedgerLine>> lines;

  /// Ids that are not part of the balances because their rate is unknown or
  /// unusable.
  final List<String> missingRates;

  /// Ids that are not part of the balances because nobody paid or takes part.
  final List<String> incomplete;

  bool get isSettled => balances.values.every((b) => b == 0);

  factory Ledger.compute({
    required String currency,
    required Iterable<String> memberIds,
    required Iterable<LedgerExpense> expenses,
    required Iterable<LedgerPayment> payments,
  }) {
    final balances = {for (final id in memberIds) id: 0};
    final lines = {for (final id in memberIds) id: <LedgerLine>[]};
    final missing = <String>[];
    final incomplete = <String>[];

    void book(String member, LedgerLine line) {
      balances[member] = (balances[member] ?? 0) + line.effect;
      (lines[member] ??= []).add(line);
    }

    for (final e in expenses) {
      if (_isEmpty(e.payers) || _isEmpty(e.shares)) {
        incomplete.add(e.id);
        continue;
      }
      final total = _toGroup(e.amount, e.currency, e.rate, currency);
      if (total == null) {
        missing.add(e.id);
        continue;
      }
      final (paid, owed) = _convert(e, total);
      final sign = e.isRefund ? -1 : 1;
      for (final member in {...paid.keys, ...owed.keys}) {
        book(
          member,
          LedgerLine(
            sourceId: e.id,
            isPayment: false,
            paid: sign * (paid[member] ?? 0),
            owed: sign * (owed[member] ?? 0),
          ),
        );
      }
    }
    for (final p in payments) {
      final amount = _toGroup(p.amount, p.currency, p.rate, currency);
      if (amount == null) {
        missing.add(p.id);
        continue;
      }
      book(
        p.from,
        LedgerLine(sourceId: p.id, isPayment: true, paid: amount, owed: 0),
      );
      book(
        p.to,
        LedgerLine(sourceId: p.id, isPayment: true, paid: 0, owed: amount),
      );
    }
    return Ledger._(currency, balances, lines, missing, incomplete);
  }

  /// Suggests at most N-1 transfers that settle everybody.
  ///
  /// Repeatedly lets the largest debtor pay the largest creditor. This only
  /// decides who pays whom; it never changes a balance.
  List<Transfer> suggestTransfers() {
    int byAmount(_Open a, _Open b) {
      final order = b.amount.compareTo(a.amount);
      return order != 0 ? order : a.member.compareTo(b.member);
    }

    final creditors = [
      for (final MapEntry(:key, :value) in balances.entries)
        if (value > 0) _Open(key, value),
    ]..sort(byAmount);
    final debtors = [
      for (final MapEntry(:key, :value) in balances.entries)
        if (value < 0) _Open(key, -value),
    ]..sort(byAmount);

    final transfers = <Transfer>[];
    var c = 0;
    var d = 0;
    while (c < creditors.length && d < debtors.length) {
      final creditor = creditors[c];
      final debtor = debtors[d];
      final amount =
          creditor.amount < debtor.amount ? creditor.amount : debtor.amount;
      transfers.add(
        Transfer(from: debtor.member, to: creditor.member, amount: amount),
      );
      creditor.amount -= amount;
      debtor.amount -= amount;
      if (creditor.amount == 0) c++;
      if (debtor.amount == 0) d++;
    }
    return transfers;
  }

  static int? _toGroup(
    int amount,
    String currency,
    ExchangeRate? rate,
    String group,
  ) {
    if (currency == group) return amount;
    if (rate == null || rate.from != currency || rate.to != group) return null;
    return rate.convert(amount);
  }

  static bool _isEmpty(Map<String, int> parts) =>
      parts.values.every((v) => v == 0);

  /// Payers and shares of [e] in group currency, both adding up to [total].
  ///
  /// What somebody paid for themselves is converted only once. Rounding can
  /// therefore never create a debt for a person who is even.
  static (Map<String, int>, Map<String, int>) _convert(
    LedgerExpense e,
    int total,
  ) {
    final payers = _fit(e.amount, e.payers, e.id);
    final shares = _fit(e.amount, e.shares, e.id);
    if (total == e.amount) return (payers, shares);

    final own = {
      for (final MapEntry(:key, :value) in payers.entries)
        key: min(value, shares[key] ?? 0),
    };
    final paid = allocate(
      total: total,
      weights: {
        for (final MapEntry(:key, :value) in own.entries) ...{
          'own:$key': value,
          'lent:$key': payers[key]! - value,
        },
      },
      seed: e.id,
    );
    final lent = own.keys.fold<int>(0, (a, m) => a + paid['lent:$m']!);
    final borrowed = {
      for (final MapEntry(:key, :value) in shares.entries)
        key: value - (own[key] ?? 0),
    };
    final owed =
        lent == 0
            ? const <String, int>{}
            : allocate(total: lent, weights: borrowed, seed: e.id);
    return (
      {for (final m in own.keys) m: paid['own:$m']! + paid['lent:$m']!},
      {
        for (final m in {...own.keys, ...shares.keys})
          m: (paid['own:$m'] ?? 0) + (owed[m] ?? 0),
      },
    );
  }

  /// Repairs parts that do not add up. Payers and shares use the same seed, so
  /// equal parts stay equal.
  static Map<String, int> _fit(int total, Map<String, int> parts, String id) {
    if (parts.values.fold<int>(0, (a, b) => a + b) == total) return parts;
    return allocate(total: total, weights: parts, seed: id);
  }
}

class _Open {
  _Open(this.member, this.amount);

  final String member;
  int amount;
}
