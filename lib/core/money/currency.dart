/// Currencies and their number of minor-unit digits (ISO 4217).
///
/// Amounts are always stored as integers in the smallest unit of the currency:
/// 12.50 EUR is 1250, 1000 JPY is 1000 and 1.250 KWD is 1250.
class Currency {
  const Currency._(this.code, this.symbol, this.digits);

  final String code;
  final String symbol;

  /// Digits after the decimal separator: 2 for EUR, 0 for JPY, 3 for KWD.
  final int digits;

  /// Minor units per major unit: 100 for EUR, 1 for JPY.
  int get unitsPerMajor => switch (digits) {
    0 => 1,
    1 => 10,
    2 => 100,
    3 => 1000,
    _ => 10000,
  };

  /// Looks up [code]. Unknown codes are kept and treated as two-digit
  /// currencies, so data from a newer app version never gets lost.
  factory Currency.of(String code) {
    final upper = code.toUpperCase();
    return _byCode[upper] ?? Currency._(upper, upper, 2);
  }

  static bool isKnown(String code) => _byCode.containsKey(code.toUpperCase());

  static final List<Currency> all = List.unmodifiable(_byCode.values);

  static final Map<String, Currency> _byCode = {
    for (final c in const [
      Currency._('EUR', '€', 2),
      Currency._('USD', r'$', 2),
      Currency._('GBP', '£', 2),
      Currency._('CHF', 'CHF', 2),
      Currency._('TRY', '₺', 2),
      Currency._('SEK', 'kr', 2),
      Currency._('NOK', 'kr', 2),
      Currency._('DKK', 'kr', 2),
      Currency._('PLN', 'zł', 2),
      Currency._('CZK', 'Kč', 2),
      Currency._('HUF', 'Ft', 2),
      Currency._('RON', 'lei', 2),
      Currency._('ISK', 'kr', 0),
      Currency._('UAH', '₴', 2),
      Currency._('RUB', '₽', 2),
      Currency._('CAD', r'CA$', 2),
      Currency._('AUD', r'A$', 2),
      Currency._('NZD', r'NZ$', 2),
      Currency._('JPY', '¥', 0),
      Currency._('CNY', 'CN¥', 2),
      Currency._('KRW', '₩', 0),
      Currency._('HKD', r'HK$', 2),
      Currency._('SGD', r'S$', 2),
      Currency._('THB', '฿', 2),
      Currency._('VND', '₫', 0),
      Currency._('IDR', 'Rp', 2),
      Currency._('MYR', 'RM', 2),
      Currency._('PHP', '₱', 2),
      Currency._('INR', '₹', 2),
      Currency._('ILS', '₪', 2),
      Currency._('AED', 'AED', 2),
      Currency._('SAR', 'SAR', 2),
      Currency._('QAR', 'QAR', 2),
      Currency._('KWD', 'KWD', 3),
      Currency._('BHD', 'BHD', 3),
      Currency._('OMR', 'OMR', 3),
      Currency._('JOD', 'JOD', 3),
      Currency._('IQD', 'IQD', 3),
      Currency._('EGP', 'EGP', 2),
      Currency._('SYP', 'SYP', 2),
      Currency._('LBP', 'LBP', 2),
      Currency._('MAD', 'MAD', 2),
      Currency._('TND', 'TND', 3),
      Currency._('ZAR', 'R', 2),
      Currency._('MXN', r'MX$', 2),
      Currency._('BRL', r'R$', 2),
      Currency._('CLP', r'CL$', 0),
      Currency._('COP', r'CO$', 2),
      Currency._('ARS', r'AR$', 2),
    ])
      c.code: c,
  };

  @override
  bool operator ==(Object other) => other is Currency && other.code == code;

  @override
  int get hashCode => code.hashCode;

  @override
  String toString() => code;
}
