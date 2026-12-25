import 'currency.dart';

/// Largest converted amount, in minor units. Thousands of them still fit into
/// a 64-bit integer, so a balance cannot overflow and change its sign.
const int maxConvertedMinor = 1000000000000000;

/// An exchange rate that is stored with an expense and never changes again.
///
/// [value] is a decimal string: 1 [from] = [value] [to]. All arithmetic uses
/// integers of arbitrary size, never floating point.
class ExchangeRate {
  ExchangeRate({
    required this.from,
    required this.to,
    required this.value,
    required this.source,
    required this.date,
  }) : _parsed = _Decimal.parse(value) {
    if (_parsed.unscaled <= BigInt.zero) {
      throw ArgumentError.value(value, 'value', 'must be positive');
    }
  }

  final String from;
  final String to;
  final String value;

  /// The [source] of a rate that a person entered.
  static const manual = 'manual';

  /// Where the rate came from, [manual] or the name of the service.
  final String source;
  final DateTime date;
  final _Decimal _parsed;

  /// Derives a rate from two quotes against the same base currency:
  /// 1 base = [fromQuote] [from] and 1 base = [toQuote] [to].
  factory ExchangeRate.cross({
    required String from,
    required String fromQuote,
    required String to,
    required String toQuote,
    required String source,
    required DateTime date,
  }) {
    final a = _Decimal.parse(fromQuote);
    final b = _Decimal.parse(toQuote);
    if (a.unscaled <= BigInt.zero || b.unscaled <= BigInt.zero) {
      throw ArgumentError('quotes must be positive');
    }
    return ExchangeRate(
      from: from,
      to: to,
      value: _divide(
        b.unscaled * _pow10(a.scale),
        a.unscaled * _pow10(b.scale),
      ),
      source: source,
      date: date,
    );
  }

  static bool isValid(String value) {
    final parsed = _Decimal.tryParse(value);
    return parsed != null && parsed.unscaled > BigInt.zero;
  }

  /// Converts minor units of [from] into minor units of [to], half away from
  /// zero. Null if the result is larger than [maxConvertedMinor], which only
  /// happens with a mistyped rate.
  int? convert(int minor) {
    final numerator =
        BigInt.from(minor.abs()) *
        _parsed.unscaled *
        _pow10(Currency.of(to).digits);
    final denominator = _pow10(Currency.of(from).digits + _parsed.scale);
    final rounded =
        (numerator * BigInt.two + denominator) ~/ (denominator * BigInt.two);
    if (rounded > BigInt.from(maxConvertedMinor)) return null;
    return minor < 0 ? -rounded.toInt() : rounded.toInt();
  }

  /// Decimal string with twelve significant digits.
  static String _divide(BigInt numerator, BigInt denominator) {
    var scale = 0;
    var quotient = numerator ~/ denominator;
    while (quotient.toString().length < 12 && scale < 30) {
      scale++;
      quotient = numerator * _pow10(scale) ~/ denominator;
    }
    final doubled = numerator * _pow10(scale) * BigInt.two + denominator;
    final digits = (doubled ~/ (denominator * BigInt.two)).toString();
    if (scale == 0) return digits;
    final padded = digits.padLeft(scale + 1, '0');
    final cut = padded.length - scale;
    return '${padded.substring(0, cut)}.${padded.substring(cut)}'.replaceFirst(
      RegExp(r'\.?0+$'),
      '',
    );
  }
}

class _Decimal {
  const _Decimal(this.unscaled, this.scale);

  final BigInt unscaled;
  final int scale;

  static final _pattern = RegExp(r'^\d{1,18}(\.\d{1,30})?$');

  static _Decimal? tryParse(String text) {
    if (!_pattern.hasMatch(text)) return null;
    final dot = text.indexOf('.');
    if (dot < 0) return _Decimal(BigInt.parse(text), 0);
    return _Decimal(
      BigInt.parse(text.replaceFirst('.', '')),
      text.length - dot - 1,
    );
  }

  static _Decimal parse(String text) =>
      tryParse(text) ?? (throw FormatException('not a decimal number', text));
}

BigInt _pow10(int exponent) => BigInt.from(10).pow(exponent);
