import 'dart:convert';

/// Account numbers and the QR code European banking apps read (EPC069-12).
class GiroCode {
  /// Removes spaces and checks length and check digits. Null if not valid.
  static String? normalizeIban(String text) {
    final iban = text.replaceAll(RegExp(r'\s'), '').toUpperCase();
    if (!RegExp(r'^[A-Z]{2}\d{2}[A-Z0-9]{11,30}$').hasMatch(iban)) return null;
    if (iban.startsWith('DE') && iban.length != 22) return null;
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
    final content = [
      'BCD', '002', '1', 'SCT', '', receiver, account, 'EUR$amount', '', '',
      _line(purpose, 140), //
    ].join('\n');
    return utf8.encode(content).length <= 331 ? content : null;
  }

  static String _line(String text, int max) {
    final t = text.replaceAll(RegExp(r'\s+'), ' ').trim();
    return String.fromCharCodes(t.runes.take(max));
  }
}
