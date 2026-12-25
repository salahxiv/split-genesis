import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:split_genesis/core/money/giro_code.dart';

void main() {
  const iban = 'DE02120300000000202051';

  test('account numbers are checked', () {
    expect(GiroCode.normalizeIban('de02 1203 0000 0000 2020 51'), iban);
    expect(GiroCode.normalizeIban('NL91 ABNA 0417 1643 00'), isNotNull);
    expect(
      GiroCode.normalizeIban('DE02120300000000202052'),
      isNull,
      reason: 'wrong digit',
    );
    expect(GiroCode.normalizeIban('DE0212030000000020205'), isNull);
    expect(GiroCode.normalizeIban(''), isNull);
    expect(GiroCode.prettyIban(iban), 'DE02 1203 0000 0000 2020 51');
  });

  test('the content follows EPC069-12', () {
    expect(
      GiroCode.build(
        iban: iban,
        name: 'Anna Müller',
        cents: 7005,
        purpose: 'Rom\n2026',
      ),
      'BCD\n002\n1\nSCT\n\nAnna Müller\n$iban\nEUR70.05\n\n\nRom 2026',
    );
  });

  test('no empty lines at the end', () {
    expect(
      GiroCode.build(iban: iban, name: 'Anna', cents: 100),
      'BCD\n002\n1\nSCT\n\nAnna\n$iban\nEUR1.00',
    );
  });

  test('account numbers of the wrong country or shape', () {
    // The check digits are right, but German ones have only digits.
    expect(GiroCode.normalizeIban('DE85A70400440532013000'), isNull);
    expect(GiroCode.normalizeIban('AT611904300234573201'), isNotNull);
    expect(GiroCode.normalizeIban('AT87A904300234573201'), isNull);
    expect(GiroCode.normalizeIban('NL91ABNA0417164300'), isNotNull);
    // Right length and check digits, but there is no bank called 1234.
    expect(GiroCode.normalizeIban('NL5312340417164300'), isNull);
    expect(GiroCode.normalizeIban('IE60123493115212345678'), isNull);
    // The examples of the IBAN registry, for all formats with letters.
    for (final example in [
      'BG80BNBG96611020345678', 'CY17002001280000001200527600', //
      'FR1420041010050500013M02606', 'GR1601101250000000012300695', //
      'IE29AIBK93115212345678', 'IT60X0542811101000000123456', //
      'LI21088100002324013AA', 'LU280019400644750000', //
      'LV80BANK0000435195001', 'MT84MALT011000012345MTLCAST001S', //
      'RO49AAAA1B31007593840000',
    ]) {
      expect(GiroCode.normalizeIban(example), example);
    }
    // Outside the EEA the code would need the BIC as well.
    const swiss = 'CH93 0076 2011 6238 5295 7';
    expect(GiroCode.normalizeIban(swiss), isNull);
    expect(GiroCode.isOutside(swiss), isTrue);
    expect(GiroCode.isOutside(iban), isFalse);
    expect(GiroCode.isOutside('12'), isFalse);
    expect(GiroCode.build(iban: swiss, name: 'Anna', cents: 1), isNull);
  });

  test('nothing the standard forbids', () {
    String? code({String name = 'A', int cents = 1, String purpose = ''}) =>
        GiroCode.build(iban: iban, name: name, cents: cents, purpose: purpose);
    expect(code(), contains('EUR0.01'));
    expect(code(cents: 0), isNull);
    expect(code(cents: 99999999999), contains('EUR999999999.99'));
    expect(code(cents: 100000000000), isNull);
    expect(code(name: ' '), isNull);
    final long = code(name: 'n' * 100, purpose: 'p' * 200)!.split('\n');
    expect((long[5].length, long[10].length), (70, 140));
    final wide = code(name: '\u{1F355}' * 70, purpose: '\u{1F355}' * 140);
    expect(wide == null || utf8.encode(wide).length <= 331, isTrue);
  });
}
