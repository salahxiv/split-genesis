import 'package:flutter_test/flutter_test.dart';
import 'package:split_genesis/core/money/allocation.dart';
import 'package:split_genesis/core/money/currency.dart';
import 'package:split_genesis/core/money/exchange_rate.dart';
import 'package:split_genesis/core/money/ledger.dart';
import 'package:split_genesis/core/money/split.dart';

int sum(Map<String, int> m) => m.values.fold(0, (a, b) => a + b);

ExchangeRate rate(String from, String to, String value) => ExchangeRate(
  from: from,
  to: to,
  value: value,
  source: 'test',
  date: DateTime(2026),
);

void main() {
  group('Currency', () {
    test('knows the number of minor digits', () {
      expect(Currency.of('EUR').unitsPerMajor, 100);
      expect(Currency.of('jpy').unitsPerMajor, 1);
      expect(Currency.of('KWD').unitsPerMajor, 1000);
    });

    test('keeps unknown codes', () {
      expect(Currency.of('xyz').code, 'XYZ');
      expect(Currency.of('xyz').digits, 2);
      expect(Currency.isKnown('xyz'), isFalse);
    });
  });

  group('allocate', () {
    test('10.00 among three keeps the last cent', () {
      final r = allocate(
        total: 1000,
        weights: {'a': 1, 'b': 1, 'c': 1},
        seed: 'e1',
      );
      expect(sum(r), 1000);
      expect(r.values.toList()..sort(), [333, 333, 334]);
    });

    test('does not depend on the order of the members', () {
      final a = allocate(total: 1001, weights: {'a': 1, 'b': 1}, seed: 'x');
      final b = allocate(total: 1001, weights: {'b': 1, 'a': 1}, seed: 'x');
      expect(a, equals(b));
    });

    test('spreads the extra cent over many expenses', () {
      final hits = <String, int>{'a': 0, 'b': 0, 'c': 0};
      for (var i = 0; i < 3000; i++) {
        final r = allocate(
          total: 100,
          weights: {'a': 1, 'b': 1, 'c': 1},
          seed: 'expense-$i',
        );
        final lucky = r.entries.singleWhere((e) => e.value == 34).key;
        hits[lucky] = hits[lucky]! + 1;
      }
      for (final n in hits.values) {
        expect(n, inInclusiveRange(800, 1200));
      }
    });

    test('never charges somebody with weight zero', () {
      final r = allocate(
        total: 100,
        weights: {'a': 1, 'b': 1, 'c': 1, 'd': 0},
        seed: 's',
      );
      expect(r['d'], 0);
    });

    test('handles fewer cents than people', () {
      final r = allocate(
        total: 2,
        weights: {'a': 1, 'b': 1, 'c': 1},
        seed: 's',
      );
      expect(sum(r), 2);
      expect(r.values.every((v) => v == 0 || v == 1), isTrue);
    });

    test('survives the largest amount with huge weights', () {
      final r = allocate(
        total: maxAmountMinor,
        weights: {'a': maxAmountMinor, 'b': maxAmountMinor - 1, 'c': 1},
        seed: 's',
      );
      expect(sum(r), maxAmountMinor);
    });

    test('rejects impossible weights', () {
      expect(
        () => allocate(total: 1, weights: {}, seed: 's'),
        throwsArgumentError,
      );
      expect(
        () => allocate(total: 1, weights: {'a': 0}, seed: 's'),
        throwsArgumentError,
      );
      expect(
        () => allocate(total: 1, weights: {'a': -1, 'b': 2}, seed: 's'),
        throwsArgumentError,
      );
    });
  });

  group('ExchangeRate', () {
    test('respects different minor digits', () {
      expect(rate('JPY', 'EUR', '0.0062').convert(1000), 620);
      expect(rate('EUR', 'JPY', '161.5').convert(1000), 1615);
      expect(rate('KWD', 'EUR', '3').convert(1250), 375);
    });

    test('rounds half away from zero', () {
      expect(rate('USD', 'EUR', '0.5').convert(1), 1);
      expect(rate('USD', 'EUR', '0.5').convert(-1), -1);
      expect(rate('USD', 'EUR', '0.49').convert(1), 0);
    });

    test('is exact where floating point is not', () {
      expect(rate('USD', 'EUR', '1.005').convert(100000), 100500);
      expect(rate('USD', 'EUR', '0.1').convert(30), 3);
    });

    test('derives cross rates from two quotes', () {
      final r = ExchangeRate.cross(
        from: 'USD',
        fromQuote: '1.25',
        to: 'TRY',
        toQuote: '50',
        source: 'ecb',
        date: DateTime(2026),
      );
      expect(r.value, '40');
      expect(r.convert(100), 4000);
      final small = ExchangeRate.cross(
        from: 'IQD',
        fromQuote: '1530',
        to: 'EUR',
        toQuote: '1',
        source: 'ecb',
        date: DateTime(2026),
      );
      expect(small.value, '0.000653594771242');
    });

    test('rejects nonsense', () {
      for (final bad in ['', '0', '-1', '1,5', 'abc', '1e5', '1.']) {
        expect(ExchangeRate.isValid(bad), isFalse, reason: bad);
      }
      expect(ExchangeRate.isValid('0.0001'), isTrue);
      expect(() => rate('USD', 'EUR', '0'), throwsArgumentError);
    });
  });

  group('computeSplit', () {
    SplitResult split(SplitMode m, int total, Map<String, int> i) =>
        computeSplit(mode: m, total: total, inputs: i, seed: 'e');

    test('reports what is missing', () {
      final exact = split(SplitMode.exact, 1000, {'a': 600, 'b': 300});
      expect((exact as SplitMismatch).missing, 100);
      final percent = split(SplitMode.percent, 1000, {'a': 6000, 'b': 5000});
      expect((percent as SplitMismatch).missing, -1000);
    });

    test('percentages add up to the cent', () {
      final r = split(SplitMode.percent, 100001, {
        'a': 3333,
        'b': 3333,
        'c': 3334,
      });
      expect(sum((r as SplitOk).amounts), 100001);
    });

    test('nobody selected is an error, not a crash', () {
      expect(split(SplitMode.equal, 100, {}), isA<SplitEmpty>());
      expect(split(SplitMode.shares, 100, {'a': 0}), isA<SplitEmpty>());
      expect(
        split(SplitMode.exact, 100, {'a': 200, 'b': -100}),
        isA<SplitEmpty>(),
      );
    });
  });

  group('Ledger', () {
    LedgerExpense expense(
      String id,
      int amount,
      Map<String, int> payers,
      Map<String, int> shares, {
      String currency = 'EUR',
      ExchangeRate? r,
      bool refund = false,
    }) => LedgerExpense(
      id: id,
      amount: amount,
      currency: currency,
      payers: payers,
      shares: shares,
      rate: r,
      isRefund: refund,
    );

    Ledger ledger(List<LedgerExpense> e, [List<LedgerPayment> p = const []]) =>
        Ledger.compute(
          currency: 'EUR',
          memberIds: ['a', 'b', 'c'],
          expenses: e,
          payments: p,
        );

    test('a paid debt is gone and not doubled', () {
      final l = ledger(
        [
          expense('e', 10000, {'a': 10000}, {'a': 5000, 'b': 5000}),
        ],
        [
          const LedgerPayment(
            id: 'p',
            from: 'b',
            to: 'a',
            amount: 5000,
            currency: 'EUR',
          ),
        ],
      );
      expect(l.balances, {'a': 0, 'b': 0, 'c': 0});
      expect(l.isSettled, isTrue);
      expect(l.suggestTransfers(), isEmpty);
    });

    ExchangeRate usd(String value) => ExchangeRate(
      from: 'USD',
      to: 'EUR',
      value: value,
      source: 'test',
      date: DateTime(2026),
    );

    test('who paid their own share owes nothing after converting', () {
      final l = ledger([
        expense(
          'e',
          2,
          {'a': 1, 'b': 1},
          {'a': 1, 'b': 1},
          currency: 'USD',
          r: usd('0.5'),
        ),
        expense(
          'f',
          500,
          {'a': 101, 'b': 399},
          {'a': 101, 'c': 399},
          currency: 'USD',
          r: usd('0.777'),
        ),
      ]);
      expect(l.balances['a'], 0);
      expect(l.balances['b'], -l.balances['c']!);
    });

    test('a mistyped rate neither crashes nor turns the balance around', () {
      final huge = [
        for (var i = 0; i < 1000; i++)
          expense(
            'e$i',
            100000000000,
            {'a': 100000000000},
            {'b': 100000000000},
            currency: 'USD',
            r: usd('999999999999999999'),
          ),
      ];
      final l = ledger(huge);
      expect(l.missingRates, hasLength(1000));
      expect(l.balances.values, everyElement(0));

      final large = ledger([
        for (var i = 0; i < 1000; i++)
          expense(
            'e$i',
            100000000000,
            {'a': 100000000000},
            {'b': 100000000000},
            currency: 'USD',
            r: usd('10000'),
          ),
      ]);
      expect(large.balances['a'], 1000000000000000000);
      expect(large.suggestTransfers().single.from, 'b');
    });

    test('a refund reverses an expense', () {
      final l = ledger([
        expense('e', 900, {'a': 900}, {'a': 300, 'b': 300, 'c': 300}),
        expense(
          'r',
          900,
          {'a': 900},
          {'a': 300, 'b': 300, 'c': 300},
          refund: true,
        ),
      ]);
      expect(l.isSettled, isTrue);
    });

    test('a group with one currency is never converted', () {
      final l = Ledger.compute(
        currency: 'JPY',
        memberIds: ['a', 'b'],
        expenses: [
          expense('e', 1000, {'a': 1000}, {'a': 0, 'b': 1000}, currency: 'JPY'),
        ],
        payments: const [],
      );
      expect(l.balances, {'a': 1000, 'b': -1000});
    });

    test('an unknown rate is reported instead of guessed', () {
      final l = ledger([
        expense('e', 1000, {'a': 1000}, {'b': 1000}, currency: 'USD'),
      ]);
      expect(l.missingRates, ['e']);
      expect(l.isSettled, isTrue);
    });

    test('an expense without payers or shares does not break the group', () {
      final l = ledger([
        expense('x', 1000, {'a': 1000}, {}),
        expense('e', 1000, {'a': 1000}, {'b': 1000}),
      ]);
      expect(l.incomplete, ['x']);
      expect(l.balances, {'a': 1000, 'b': -1000, 'c': 0});
    });

    test('a removed member keeps the balance', () {
      final l = ledger([
        expense('e', 1000, {'gone': 1000}, {'a': 1000}),
      ]);
      expect(l.balances['gone'], 1000);
      expect(l.balances.values.fold(0, (a, b) => a + b), 0);
    });
  });
}
