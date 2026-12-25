import 'package:flutter/material.dart';

import '../app/context.dart';
import '../core/money/exchange_rate.dart';
import 'prompt.dart';

/// Asks for an exchange rate, for example the one from the card statement.
Future<ExchangeRate?> promptRate(
  BuildContext context, {
  required String from,
  required String to,
  required DateTime day,
  ExchangeRate? current,
}) async {
  final l = context.l10n;
  String? read(String text) {
    final value = text.trim().replaceFirst(',', '.');
    return ExchangeRate.isValid(value) ? value : null;
  }

  final text = await promptText(
    context,
    title: l.exchangeRate,
    initial: (current?.value ?? '').replaceFirst(
      '.',
      context.money.decimalSeparator,
    ),
    prefix: '1 $from = ',
    suffix: to,
    help: l.rateHint,
    keyboard: const TextInputType.numberWithOptions(decimal: true),
    check: (t) => read(t) == null ? l.rateInvalid : null,
  );
  if (text == null) return null;
  return ExchangeRate(
    from: from,
    to: to,
    value: read(text)!,
    source: ExchangeRate.manual,
    date: day,
  );
}

/// `about 12,00 €, rate of 24 Dec`.
String convertedText(BuildContext context, ExchangeRate rate, int amount) {
  final l = context.l10n;
  final converted = rate.convert(amount);
  if (converted == null) return l.rateTooLarge;
  return l.converted(
    context.money.format(converted, rate.to),
    rate.source == ExchangeRate.manual
        ? l.rateManual
        : l.rateFrom(context.shortDay(rate.date)),
  );
}
