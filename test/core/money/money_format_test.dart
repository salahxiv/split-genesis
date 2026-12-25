import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:split_genesis/core/money/allocation.dart';
import 'package:split_genesis/core/money/currency.dart';
import 'package:split_genesis/core/money/money_format.dart';

/// Spaces in formatted numbers differ between languages and versions.
String _plain(String s) => s.replaceAll(RegExp('[\u00a0\u202f]'), ' ');

void main() {
  final de = MoneyFormat('de');
  final en = MoneyFormat('en');

  test('shows amounts as people in that country write them', () {
    expect(_plain(de.format(123456, 'EUR')), '1.234,56 €');
    expect(en.format(123456, 'EUR'), '€1,234.56');
    expect(_plain(de.format(-5, 'EUR')), '−0,05 €');
    expect(_plain(de.signed(500, 'EUR')), '+5,00 €');
    expect(_plain(de.signed(0, 'EUR')), '0,00 €');
    expect(_plain(de.format(1500, 'JPY')), '1.500 ¥');
    expect(_plain(de.format(1250, 'KWD')), '1,250 KWD');
    expect(de.plain(1250, 'EUR'), '12,50');
    expect(en.plain(5, 'EUR'), '0.05');
    expect(de.plain(1500, 'JPY'), '1500');
  });

  test('comma and point both work', () {
    for (final f in [de, en]) {
      expect(f.parse('12,50', 'EUR'), 1250);
      expect(f.parse('12.50', 'EUR'), 1250);
      expect(f.parse('12,5', 'EUR'), 1250);
      expect(f.parse('0,05', 'EUR'), 5);
      expect(f.parse(',5', 'EUR'), 50);
      expect(f.parse('12,', 'EUR'), 1200);
      expect(f.parse('12', 'EUR'), 1200);
      expect(f.parse('1.234,56', 'EUR'), 123456);
      expect(f.parse('1,234.56', 'EUR'), 123456);
      expect(f.parse('1.234.567', 'EUR'), 123456700);
      expect(f.parse(' 1 234,56 ', 'EUR'), 123456);
    }
  });

  test('three digits after a sign are read as in the language', () {
    expect(de.parse('1.250', 'EUR'), 125000);
    expect(en.parse('1,250', 'EUR'), 125000);
    // Would be off by a factor of 1000 one way or the other.
    expect(de.parse('1,250', 'EUR'), isNull);
    expect(en.parse('1.250', 'EUR'), isNull);
    expect(de.parse('1,250', 'KWD'), 1250);
    expect(de.parse('1.000', 'JPY'), 1000);
  });

  test('unclear input is refused', () {
    for (final t in [
      '',
      'abc',
      '12a',
      '-5',
      ',',
      '1,2,3',
      '12,345,6',
      '1..2',
      '12\n34',
      '1 2',
      '1 2345',
      '12 345 6',
    ]) {
      expect(de.parse(t, 'EUR'), isNull, reason: t);
    }
    expect(de.parse(' 12 345,50 ', 'EUR'), 1234550);
    expect(de.parse('1’234', 'EUR'), 123400);
    expect(de.parse('12,5', 'JPY'), isNull);
    expect(de.parse('99999999999999', 'EUR'), isNull);
  });

  test('what is shown can be read again, for every currency', () {
    final r = Random(7);
    for (final c in Currency.all) {
      for (var i = 0; i < 60; i++) {
        final minor =
            pow(10, r.nextInt(12)).toInt() * r.nextInt(10) + r.nextInt(100000);
        if (minor > maxAmountMinor) continue;
        for (final f in [de, en]) {
          expect(f.parse(f.plain(minor, c.code), c.code), minor);
          final shown = f.format(minor, c.code);
          final digits = shown.replaceAll(RegExp(r'[^\d]'), '');
          expect(int.parse(digits), minor, reason: '$shown ${c.code}');
        }
      }
    }
  });

  group('number pad', () {
    AmountInput type(String keys, [int digits = 2]) {
      var a = AmountInput.empty(digits);
      for (final k in keys.split('')) {
        a = switch (k) {
          ',' => a.comma(),
          '<' => a.backspace(),
          _ => a.press(int.parse(k)),
        };
      }
      return a;
    }

    test('types like a calculator', () {
      expect(type('25').minor, 2500);
      expect(type('12,5').minor, 1250);
      expect(type('12,50').minor, 1250);
      expect(type('12,509').minor, 1250);
      expect(type(',5').minor, 50);
      expect(type('007').minor, 700);
      expect(type('12,,5').minor, 1250);
      expect(type('12,5<<').minor, 1200);
      expect(type('12<<<').isEmpty, isTrue);
      expect(type('12,5', 0).minor, 125);
      expect(type('1,234', 3).minor, 1234);
    });

    test('stops at the largest amount', () {
      expect(type('9' * 30).minor, lessThanOrEqualTo(maxAmountMinor));
    });

    test('opens an existing amount', () {
      expect(AmountInput.of(1250, 2).minor, 1250);
      expect(AmountInput.of(1200, 2).press(5).minor, 12500);
      expect(AmountInput.of(5, 2).minor, 5);
      expect(AmountInput.of(1500, 0).minor, 1500);
      expect(AmountInput.of(1250, 2).withDigits(0).minor, 12);
      expect(AmountInput.of(1250, 2).withDigits(3).minor, 12500);
      // More than the largest amount in the new currency.
      expect(AmountInput.of(10000000000, 0).withDigits(2).isEmpty, isTrue);
    });
  });
}
