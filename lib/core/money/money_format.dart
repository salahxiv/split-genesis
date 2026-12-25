import 'package:intl/intl.dart';

import 'allocation.dart';
import 'currency.dart';

/// Shows and reads amounts in the language of the app.
class MoneyFormat {
  MoneyFormat(this.locale)
    : decimalSeparator =
          NumberFormat.decimalPattern(locale).symbols.DECIMAL_SEP;

  final String locale;

  /// `,` in German, `.` in English.
  final String decimalSeparator;
  final _formats = <String, NumberFormat>{};

  /// `12,50 €` or `€12.50`. Negative amounts get a real minus sign.
  String format(int minor, String currency) {
    final c = Currency.of(currency);
    final format =
        _formats[c.code] ??= NumberFormat.currency(
          locale: locale,
          symbol: c.symbol,
          decimalDigits: c.digits,
        );
    return format.format(minor / c.unitsPerMajor).replaceAll('-', '−');
  }

  /// Like [format], with a plus sign for positive amounts.
  String signed(int minor, String currency) =>
      minor > 0 ? '+${format(minor, currency)}' : format(minor, currency);

  /// The plain number for an input field, without symbol and grouping.
  String plain(int minor, String currency) {
    final digits = Currency.of(currency).digits;
    if (digits == 0) return '$minor';
    final text = '${minor.abs()}'.padLeft(digits + 1, '0');
    final cut = text.length - digits;
    return '${minor < 0 ? '−' : ''}${text.substring(0, cut)}'
        '$decimalSeparator${text.substring(cut)}';
  }

  /// `12 345`, `12’345`: only complete groups of three, so that two numbers
  /// next to each other are not read as one.
  static final _grouped = RegExp(
    "^\\d{1,3}([ \u00a0\u202f'’])\\d{3}(\\1\\d{3})*([.,]\\d*)?\$",
  );
  static final _spaces = RegExp("[ \u00a0\u202f'’]");
  static final _separator = RegExp('[.,]');

  /// Reads what a person typed or pasted. Accepts comma and point as decimal
  /// sign and grouped thousands. Returns null for anything unclear rather than
  /// guessing: a wrong guess would be off by a factor of a thousand.
  int? parse(String text, String currency) {
    var t = text.trim();
    if (_grouped.hasMatch(t)) t = t.replaceAll(_spaces, '');
    if (!RegExp(r'^\d*([.,]\d*)*$').hasMatch(t) || !t.contains(RegExp(r'\d'))) {
      return null;
    }
    final digits = Currency.of(currency).digits;
    var whole = t;
    var fraction = '';
    final last = t.lastIndexOf(_separator);
    if (last >= 0) {
      final sign = t[last];
      final tail = t.length - last - 1;
      final used = _separator.allMatches(t).map((m) => m[0]).toList();
      final repeated = used.where((s) => s == sign).length > 1;
      final mixed = used.toSet().length > 1;
      final groups =
          repeated || (!mixed && tail == 3 && sign != decimalSeparator);
      if (!groups) {
        whole = t.substring(0, last);
        fraction = t.substring(last + 1);
      }
    }
    if (whole.contains(_separator)) {
      final sign = _separator.firstMatch(whole)![0]!;
      final pattern = RegExp('^\\d{1,3}(${RegExp.escape(sign)}\\d{3})+\$');
      if (!pattern.hasMatch(whole)) return null;
      whole = whole.replaceAll(sign, '');
    }
    if (fraction.length > digits) return null;
    final minor = int.tryParse('$whole${fraction.padRight(digits, '0')}');
    return minor == null || minor > maxAmountMinor ? null : minor;
  }
}

/// What has been typed on the number pad of the expense editor.
class AmountInput {
  const AmountInput._(this.digits, this._whole, this._fraction);

  const AmountInput.empty(int digits) : this._(digits, '', null);

  factory AmountInput.of(int minor, int digits) {
    if (minor <= 0) return AmountInput.empty(digits);
    if (digits == 0) return AmountInput._(0, '$minor', null);
    final text = '$minor'.padLeft(digits + 1, '0');
    final cut = text.length - digits;
    final fraction = text.substring(cut);
    return AmountInput._(
      digits,
      text.substring(0, cut),
      int.parse(fraction) == 0 ? null : fraction,
    );
  }

  /// Decimal digits of the currency.
  final int digits;
  final String _whole;
  final String? _fraction;

  bool get isEmpty => _whole.isEmpty && _fraction == null;
  bool get hasFraction => _fraction != null;

  int get minor {
    if (isEmpty) return 0;
    return int.parse(
      '${_whole.isEmpty ? '0' : _whole}'
      '${(_fraction ?? '').padRight(digits, '0')}',
    );
  }

  /// Digits after the decimal sign that were not typed yet.
  int get openDigits => _fraction == null ? 0 : digits - _fraction.length;

  AmountInput press(int digit) {
    final AmountInput next;
    if (_fraction != null) {
      if (_fraction.length == digits) return this;
      next = AmountInput._(digits, _whole, '$_fraction$digit');
    } else {
      final whole = _whole == '0' ? '$digit' : '$_whole$digit';
      next = AmountInput._(digits, whole, null);
    }
    return next.minor > maxAmountMinor ? this : next;
  }

  AmountInput comma() =>
      digits == 0 || _fraction != null
          ? this
          : AmountInput._(digits, _whole.isEmpty ? '0' : _whole, '');

  AmountInput backspace() {
    if (_fraction != null) {
      return AmountInput._(
        digits,
        _whole,
        _fraction.isEmpty ? null : _fraction.substring(0, _fraction.length - 1),
      );
    }
    return _whole.isEmpty
        ? this
        : AmountInput._(digits, _whole.substring(0, _whole.length - 1), null);
  }

  /// Keeps the number when the currency changes, cutting digits that the new
  /// one does not have. A number that is too large in the new one is cleared.
  AmountInput withDigits(int newDigits) {
    var f = _fraction;
    if (newDigits == 0) f = null;
    if (f != null && f.length > newDigits) f = f.substring(0, newDigits);
    final next = AmountInput._(newDigits, _whole, f);
    return next.minor > maxAmountMinor ? AmountInput.empty(newDigits) : next;
  }
}
