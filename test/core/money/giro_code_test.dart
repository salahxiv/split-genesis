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
