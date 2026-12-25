import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:split_genesis/core/money/allocation.dart';
import 'package:split_genesis/core/money/exchange_rate.dart';
import 'package:split_genesis/core/money/ledger.dart';
import 'package:split_genesis/core/money/split.dart';

/// Randomised checks of the financial invariants. Every run uses the same
/// seeds; a failure names the seed, so it can be reproduced.
void main() {
  int sum(Iterable<int> v) => v.fold(0, (a, b) => a + b);

  int amount(Random r) => switch (r.nextInt(4)) {
    0 => 1 + r.nextInt(5),
    1 => 1 + r.nextInt(10000),
    2 => 1 + r.nextInt(1 << 31),
    _ => maxAmountMinor - r.nextInt(1000),
  };

  Map<String, int> someOf(Random r, List<String> members, int Function() v) {
    final picked = [...members]..shuffle(r);
    return {for (final m in picked.take(1 + r.nextInt(members.length))) m: v()};
  }

  test('allocations add up and stay within one unit of the exact value', () {
    for (var seed = 0; seed < 5000; seed++) {
      final r = Random(seed);
      final total = r.nextBool() ? amount(r) : -amount(r);
      final weights = {
        for (var i = 0; i < 1 + r.nextInt(30); i++) 'm$i': r.nextInt(1000),
        'x': 1 + r.nextInt(1000),
      };
      final result = allocate(total: total, weights: weights, seed: '$seed');
      expect(sum(result.values), total, reason: 'seed $seed');
      final all = BigInt.from(sum(weights.values));
      for (final MapEntry(:key, :value) in weights.entries) {
        final error =
            (BigInt.from(result[key]!) * all -
                    BigInt.from(total) * BigInt.from(value))
                .abs();
        expect(error < all, isTrue, reason: 'seed $seed, member $key');
      }
    }
  });

  test('every split mode returns exactly the amount', () {
    for (var seed = 0; seed < 5000; seed++) {
      final r = Random(seed);
      final members = [for (var i = 0; i < 1 + r.nextInt(20); i++) 'm$i'];
      final total = amount(r);
      final mode = SplitMode.values[r.nextInt(4)];
      final inputs = switch (mode) {
        SplitMode.equal => {for (final m in members) m: 0},
        SplitMode.shares => {for (final m in members) m: 1 + r.nextInt(9)},
        SplitMode.exact => allocate(
          total: total,
          weights: {for (final m in members) m: 1 + r.nextInt(50)},
          seed: 'i$seed',
        ),
        SplitMode.percent => allocate(
          total: fullPercent,
          weights: {for (final m in members) m: 1 + r.nextInt(50)},
          seed: 'i$seed',
        ),
      };
      final result = computeSplit(
        mode: mode,
        total: total,
        inputs: inputs,
        seed: '$seed',
      );
      expect(result, isA<SplitOk>(), reason: 'seed $seed');
      final amounts = (result as SplitOk).amounts;
      expect(sum(amounts.values), total, reason: 'seed $seed');
      expect(amounts.values.every((v) => v >= 0), isTrue);
    }
  });

  test('balances sum to zero, lines explain them, transfers settle them', () {
    const currencies = ['EUR', 'USD', 'JPY', 'KWD', 'TRY'];
    for (var seed = 0; seed < 1500; seed++) {
      final r = Random(seed);
      final members = [for (var i = 0; i < 2 + r.nextInt(12); i++) 'm$i'];
      final group = currencies[r.nextInt(currencies.length)];
      ExchangeRate? rateFor(String from) =>
          from == group
              ? null
              : ExchangeRate(
                from: from,
                to: group,
                value: '${r.nextInt(300)}.${1 + r.nextInt(99999)}',
                source: 'test',
                date: DateTime(2026),
              );

      final expenses = [
        for (var i = 0; i < r.nextInt(40); i++)
          () {
            final total = 1 + r.nextInt(5000000);
            final currency = currencies[r.nextInt(currencies.length)];
            Map<String, int> part(String tag) => allocate(
              total: total,
              weights: someOf(r, members, () => 1 + r.nextInt(9)),
              seed: '$seed-$i-$tag',
            );
            return LedgerExpense(
              id: 'e$i',
              amount: total,
              currency: currency,
              rate: rateFor(currency),
              payers: part('p'),
              shares: part('s'),
              isRefund: r.nextInt(5) == 0,
            );
          }(),
      ];
      final payments = [
        for (var i = 0; i < r.nextInt(10); i++)
          () {
            final pair = [...members]..shuffle(r);
            final currency = currencies[r.nextInt(currencies.length)];
            return LedgerPayment(
              id: 'p$i',
              from: pair[0],
              to: pair[1],
              amount: 1 + r.nextInt(500000),
              currency: currency,
              rate: rateFor(currency),
            );
          }(),
      ];

      Ledger compute(
        List<LedgerExpense> e,
        List<LedgerPayment> p,
        List<String> m,
      ) => Ledger.compute(
        currency: group,
        memberIds: m,
        expenses: e,
        payments: p,
      );

      // Whoever paid exactly their own share is not touched by rounding.
      for (final e in expenses) {
        final single = compute([e], const [], members);
        for (final m in members) {
          if ((e.payers[m] ?? 0) == (e.shares[m] ?? 0)) {
            expect(single.balances[m], 0, reason: 'seed $seed');
          }
        }
        final even = compute(
          [
            LedgerExpense(
              id: e.id,
              amount: e.amount,
              currency: e.currency,
              rate: e.rate,
              payers: e.payers,
              shares: e.payers,
            ),
          ],
          const [],
          members,
        );
        expect(even.isSettled, isTrue, reason: 'seed $seed');
      }

      final ledger = compute(expenses, payments, members);
      final why = 'seed $seed';
      expect(sum(ledger.balances.values), 0, reason: why);
      expect(ledger.missingRates, isEmpty, reason: why);
      for (final m in members) {
        expect(
          sum(ledger.lines[m]!.map((l) => l.effect)),
          ledger.balances[m],
          reason: why,
        );
      }

      // Same data in another order, as after a sync, gives the same balances.
      final shuffled = compute(
        [...expenses]..shuffle(r),
        [...payments]..shuffle(r),
        [...members]..shuffle(r),
      );
      expect(shuffled.balances, equals(ledger.balances), reason: why);

      // Paying the suggested transfers settles everybody, with N-1 at most.
      final transfers = ledger.suggestTransfers();
      final open = ledger.balances.values.where((b) => b != 0).length;
      expect(transfers.length, lessThanOrEqualTo(max(0, open - 1)));
      final settled = compute(expenses, [
        ...payments,
        for (final (i, t) in transfers.indexed)
          LedgerPayment(
            id: 't$i',
            from: t.from,
            to: t.to,
            amount: t.amount,
            currency: group,
          ),
      ], members);
      expect(settled.isSettled, isTrue, reason: why);
    }
  });
}
