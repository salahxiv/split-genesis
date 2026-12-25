import 'dart:convert';

import '../core/money/exchange_rate.dart';
import '../core/money/ledger.dart';
import '../core/money/split.dart';

/// Everything a group consists of is an entry: one JSON document that is
/// written, synchronised and versioned as a whole. An expense and its payers
/// and shares can therefore never drift apart.
enum EntryType {
  group,
  member,
  expense,
  payment,
  recurring;

  static EntryType? tryParse(String name) => values.asNameMap()[name];
}

typedef Json = Map<String, Object?>;

/// A calendar day without time or time zone, stored as `2026-12-25`.
String dayToString(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-'
    '${d.month.toString().padLeft(2, '0')}-'
    '${d.day.toString().padLeft(2, '0')}';

DateTime dayFromString(String s) {
  final d = DateTime.parse(s.length > 10 ? s.substring(0, 10) : s);
  return DateTime(d.year, d.month, d.day);
}

Map<String, int> _amounts(Object? json) => {
  for (final MapEntry(:key, :value) in (json as Map? ?? const {}).entries)
    key as String: (value as num).toInt(),
};

Map<String, int> _sorted(Map<String, int> m) => {
  for (final k in m.keys.toList()..sort()) k: m[k]!,
};

Json? rateToJson(ExchangeRate? r) =>
    r == null
        ? null
        : {
          'from': r.from,
          'to': r.to,
          'value': r.value,
          'source': r.source,
          'date': dayToString(r.date),
        };

/// Null if the stored rate belongs to other currencies: using it anyway would
/// silently produce a wrong balance.
ExchangeRate? rateFromJson(Object? json, String from, String to) {
  if (json is! Map || from == to) return null;
  if (json['from'] != from || json['to'] != to) return null;
  final value = json['value'];
  if (value is! String || !ExchangeRate.isValid(value)) return null;
  return ExchangeRate(
    from: from,
    to: to,
    value: value,
    source: json['source'] as String? ?? 'manual',
    date: dayFromString(json['date'] as String? ?? '1970-01-01'),
  );
}

class GroupInfo {
  const GroupInfo({
    required this.id,
    required this.name,
    required this.currency,
    this.icon = 'other',
  });

  final String id;
  final String name;

  /// Settlement currency. Fixed as soon as the group has expenses.
  final String currency;
  final String icon;

  Json toJson() => {'name': name, 'currency': currency, 'icon': icon};

  factory GroupInfo.fromJson(String id, Json json) => GroupInfo(
    id: id,
    name: _string(json['name'], ''),
    currency: _string(json['currency'], 'EUR'),
    icon: _string(json['icon'], 'other'),
  );

  /// Never throws: a group with an odd symbol has to open all the same.
  static String _string(Object? value, String fallback) =>
      value is String ? value : fallback;

  GroupInfo copyWith({String? name, String? currency, String? icon}) =>
      GroupInfo(
        id: id,
        name: name ?? this.name,
        currency: currency ?? this.currency,
        icon: icon ?? this.icon,
      );
}

class Member {
  const Member({required this.id, required this.name, this.removed = false});

  final String id;
  final String name;

  /// Removed members stay in the group's history and keep their balance.
  final bool removed;

  Json toJson() => {'name': name, 'removed': removed};

  factory Member.fromJson(String id, Json json) => Member(
    id: id,
    name: json['name'] as String? ?? '?',
    removed: json['removed'] == true,
  );

  Member copyWith({String? name, bool? removed}) =>
      Member(id: id, name: name ?? this.name, removed: removed ?? this.removed);
}

class Expense {
  const Expense({
    required this.id,
    required this.amount,
    required this.currency,
    required this.date,
    required this.payers,
    required this.mode,
    required this.inputs,
    required this.shares,
    this.title = '',
    this.category = 'general',
    this.note = '',
    this.isRefund = false,
    this.rate,
    this.recurringId,
    this.needsReview = false,
  });

  final String id;
  final String title;
  final String category;
  final String note;
  final DateTime date;

  /// Minor units of [currency], always positive.
  final int amount;
  final String currency;
  final ExchangeRate? rate;
  final Map<String, int> payers;
  final SplitMode mode;

  /// What the user entered per participant, see [computeSplit].
  final Map<String, int> inputs;
  final Map<String, int> shares;
  final bool isRefund;
  final String? recurringId;

  /// Set by the import of old data when the numbers did not add up.
  final bool needsReview;

  Json toJson() => {
    'title': title,
    'category': category,
    'note': note,
    'date': dayToString(date),
    'amount': amount,
    'currency': currency,
    'rate': rateToJson(rate),
    'payers': _sorted(payers),
    'mode': mode.name,
    'inputs': _sorted(inputs),
    'shares': _sorted(shares),
    'refund': isRefund,
    'recurring': recurringId,
    'review': needsReview,
  };

  factory Expense.fromJson(String id, Json json, String groupCurrency) {
    final currency = json['currency'] as String? ?? groupCurrency;
    return Expense(
      id: id,
      title: json['title'] as String? ?? '',
      category: json['category'] as String? ?? 'general',
      note: json['note'] as String? ?? '',
      date: dayFromString(json['date'] as String),
      amount: (json['amount'] as num).toInt(),
      currency: currency,
      rate: rateFromJson(json['rate'], currency, groupCurrency),
      payers: _amounts(json['payers']),
      mode: SplitMode.parse(json['mode'] as String?),
      inputs: _amounts(json['inputs']),
      shares: _amounts(json['shares']),
      isRefund: json['refund'] == true,
      recurringId: json['recurring'] as String?,
      needsReview: json['review'] == true,
    );
  }

  LedgerExpense toLedger() => LedgerExpense(
    id: id,
    amount: amount,
    currency: currency,
    payers: payers,
    shares: shares,
    rate: rate,
    isRefund: isRefund,
  );
}

class Payment {
  const Payment({
    required this.id,
    required this.from,
    required this.to,
    required this.amount,
    required this.currency,
    required this.date,
    this.note = '',
    this.rate,
  });

  final String id;
  final String from;
  final String to;
  final int amount;
  final String currency;
  final DateTime date;
  final String note;
  final ExchangeRate? rate;

  Json toJson() => {
    'from': from,
    'to': to,
    'amount': amount,
    'currency': currency,
    'rate': rateToJson(rate),
    'date': dayToString(date),
    'note': note,
  };

  factory Payment.fromJson(String id, Json json, String groupCurrency) {
    final currency = json['currency'] as String? ?? groupCurrency;
    return Payment(
      id: id,
      from: json['from'] as String,
      to: json['to'] as String,
      amount: (json['amount'] as num).toInt(),
      currency: currency,
      date: dayFromString(json['date'] as String),
      note: json['note'] as String? ?? '',
      rate: rateFromJson(json['rate'], currency, groupCurrency),
    );
  }

  LedgerPayment toLedger() => LedgerPayment(
    id: id,
    from: from,
    to: to,
    amount: amount,
    currency: currency,
    rate: rate,
  );
}

enum RecurrenceUnit { week, month, year }

/// A template that produces one expense per due date.
class Recurring {
  const Recurring({
    required this.id,
    required this.template,
    required this.unit,
    required this.every,
    required this.start,
    this.from,
    this.paused = false,
  });

  final String id;

  /// The expense to repeat; its date is ignored.
  final Expense template;
  final RecurrenceUnit unit;
  final int every;
  final DateTime start;

  /// Due dates before this day are skipped. Rules from old data keep their
  /// rhythm this way without creating expenses for the past.
  final DateTime? from;
  final bool paused;

  Json toJson() => {
    'template': template.toJson(),
    'unit': unit.name,
    'every': every,
    'start': dayToString(start),
    'from': from == null ? null : dayToString(from!),
    'paused': paused,
  };

  factory Recurring.fromJson(
    String id,
    Json json,
    String groupCurrency,
  ) => Recurring(
    id: id,
    template: Expense.fromJson(
      id,
      (json['template'] as Map).cast<String, Object?>(),
      groupCurrency,
    ),
    unit:
        RecurrenceUnit.values.asNameMap()[json['unit']] ?? RecurrenceUnit.month,
    every: (json['every'] as num? ?? 1).toInt().clamp(1, 1000),
    start: dayFromString(json['start'] as String),
    from: json['from'] == null ? null : dayFromString(json['from'] as String),
    paused: json['paused'] == true,
  );

  /// Due date number [index]. Always counted from [start], so the 31st stays
  /// the 31st after a short month.
  DateTime dueDate(int index) {
    final n = index * every;
    return switch (unit) {
      RecurrenceUnit.week => DateTime(
        start.year,
        start.month,
        start.day + 7 * n,
      ),
      RecurrenceUnit.month => _clamped(start.year, start.month + n),
      RecurrenceUnit.year => _clamped(start.year + n, start.month),
    };
  }

  DateTime _clamped(int year, int month) {
    final last = DateTime(year, month + 1, 0);
    return start.day <= last.day
        ? DateTime(last.year, last.month, start.day)
        : last;
  }

  /// All due dates up to and including [today].
  Iterable<DateTime> dueUntil(DateTime today) sync* {
    for (var i = 0; ; i++) {
      final due = dueDate(i);
      if (due.isAfter(today)) return;
      if (from == null || !due.isBefore(from!)) yield due;
    }
  }
}

/// Numbers that JSON cannot express (somebody sent `1e400`) become null. The
/// entry is unreadable then, but the rest of the group is not held up.
String encodeJson(Json json) => jsonEncode(
  json,
  toEncodable: (o) => o is double ? null : throw JsonUnsupportedObjectError(o),
);

Json decodeJson(String text) =>
    (jsonDecode(text) as Map).cast<String, Object?>();
