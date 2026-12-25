import 'dart:convert';

/// Account numbers and the QR code European banking apps read (EPC069-12).
class GiroCode {
  /// The countries of the European Economic Area and how long their account
  /// numbers are. For others the code would need the BIC of the bank, too.
  static const _lengths = {
    'AT': 20, 'BE': 16, 'BG': 22, 'CY': 28, 'CZ': 24, 'DE': 22, 'DK': 18, //
    'EE': 20, 'ES': 24, 'FI': 18, 'FR': 27, 'GR': 27, 'HR': 21, 'HU': 28, //
    'IE': 22, 'IS': 26, 'IT': 27, 'LI': 21, 'LT': 20, 'LU': 20, 'LV': 21, //
    'MT': 31, 'NL': 18, 'NO': 15, 'PL': 28, 'PT': 25, 'RO': 24, 'SE': 24, //
    'SI': 19, 'SK': 24,
  };

  /// Here banks and accounts have only digits, as in the IBAN registry.
  static const _onlyDigits = {
    'AT', 'BE', 'CZ', 'DE', 'DK', 'EE', 'ES', 'FI', 'HR', 'HU', 'IS', 'LT', //
    'NO', 'PL', 'PT', 'SE', 'SI', 'SK',
  };

  static String _compact(String text) =>
      text.replaceAll(RegExp(r'\s'), '').toUpperCase();

  /// Whether this belongs to a country the code does not work with.
  static bool isOutside(String text) {
    final country = RegExp(r'^[A-Z]{2}(?=\d{2})').stringMatch(_compact(text));
    return country != null && !_lengths.containsKey(country);
  }

  /// Removes spaces and checks country, length and check digits. Null if not
  /// valid.
  static String? normalizeIban(String text) {
    final iban = _compact(text);
    if (!RegExp(r'^[A-Z]{2}\d{2}[A-Z0-9]+$').hasMatch(iban)) return null;
    final country = iban.substring(0, 2);
    if (iban.length != _lengths[country]) return null;
    if (_onlyDigits.contains(country) &&
        iban.substring(2).contains(RegExp('[A-Z]'))) {
      return null;
    }
    var rest = 0;
    for (final c in (iban.substring(4) + iban.substring(0, 4)).codeUnits) {
      final value = c < 58 ? c - 48 : c - 55;
      rest = (rest * (value > 9 ? 100 : 10) + value) % 97;
    }
    return rest == 1 ? iban : null;
  }

  /// `DE02 1203 0000 0000 2020 51`
  static String prettyIban(String iban) =>
      iban.replaceAllMapped(RegExp('.{4}'), (m) => '${m[0]} ').trim();

  /// The content of the QR code, or null if the standard does not allow it.
  /// [cents] is always euro.
  static String? build({
    required String iban,
    required String name,
    required int cents,
    String purpose = '',
  }) {
    final account = normalizeIban(iban);
    final receiver = _line(name, 70);
    if (account == null || receiver.isEmpty) return null;
    if (cents < 1 || cents > 99999999999) return null;
    final amount =
        '${cents ~/ 100}.${(cents % 100).toString().padLeft(2, '0')}';
    final content =
        [
          'BCD', '002', '1', 'SCT', '', receiver, account, 'EUR$amount', '', '',
          _line(purpose, 140), //
        ].join('\n').trimRight(); // The last line must not be empty.
    return utf8.encode(content).length <= 331 ? content : null;
  }

  static String _line(String text, int max) {
    final t = text.replaceAll(RegExp(r'\s+'), ' ').trim();
    return String.fromCharCodes(t.runes.take(max));
  }
}
