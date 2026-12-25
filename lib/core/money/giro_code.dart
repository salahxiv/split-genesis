import 'dart:convert';

/// Account numbers and the QR code European banking apps read (EPC069-12).
class GiroCode {
  /// The countries of the European Economic Area and what follows the check
  /// digits there, as in the IBAN registry. For other countries the code would
  /// need the BIC of the bank, too.
  static const _formats = {
    'AT': r'\d{16}',
    'BE': r'\d{12}',
    'BG': r'[A-Z]{4}\d{6}\w{8}',
    'CY': r'\d{8}\w{16}',
    'CZ': r'\d{20}',
    'DE': r'\d{18}',
    'DK': r'\d{14}',
    'EE': r'\d{16}',
    'ES': r'\d{20}',
    'FI': r'\d{14}',
    'FR': r'\d{10}\w{11}\d{2}',
    'GR': r'\d{7}\w{16}',
    'HR': r'\d{17}',
    'HU': r'\d{24}',
    'IE': r'[A-Z]{4}\d{14}',
    'IS': r'\d{22}',
    'IT': r'[A-Z]\d{10}\w{12}',
    'LI': r'\d{5}\w{12}',
    'LT': r'\d{16}',
    'LU': r'\d{3}\w{13}',
    'LV': r'[A-Z]{4}\w{13}',
    'MT': r'[A-Z]{4}\d{5}\w{18}',
    'NL': r'[A-Z]{4}\d{10}',
    'NO': r'\d{11}',
    'PL': r'\d{24}',
    'PT': r'\d{21}',
    'RO': r'[A-Z]{4}\w{16}',
    'SE': r'\d{20}',
    'SI': r'\d{15}',
    'SK': r'\d{20}',
  };

  static String _compact(String text) =>
      text.replaceAll(RegExp(r'\s'), '').toUpperCase();

  /// Whether this belongs to a country the code does not work with.
  static bool isOutside(String text) {
    final country = RegExp(r'^[A-Z]{2}(?=\d{2})').stringMatch(_compact(text));
    return country != null && !_formats.containsKey(country);
  }

  /// Removes spaces and checks country, format and check digits. Null if not
  /// valid.
  static String? normalizeIban(String text) {
    final iban = _compact(text);
    // Only letters and digits, so that `\w` in the formats is no more than that.
    if (!RegExp(r'^[A-Z]{2}\d{2}[A-Z0-9]+$').hasMatch(iban)) return null;
    final format = _formats[iban.substring(0, 2)];
    if (format == null || !RegExp('^$format\$').hasMatch(iban.substring(4))) {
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
