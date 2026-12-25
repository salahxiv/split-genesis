import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:sqflite/sqflite.dart';

import '../core/money/exchange_rate.dart';
import '../domain/models.dart';

/// Daily exchange rates. They are fetched once per day and kept, so an expense
/// can be converted without a network as long as a recent rate is known.
///
/// The request always asks for all currencies and names only the day. It says
/// nothing about the group or the amount.
class Rates {
  Rates(this.db, {http.Client? client, DateTime Function()? now})
    : _client = client ?? http.Client(),
      _now = now ?? DateTime.now;

  static const _host = 'api.frankfurter.dev';
  static const _timeout = Duration(seconds: 8);

  /// How old a stored rate may be when no exact one can be fetched.
  static const _maxAge = Duration(days: 7);

  final Database db;
  final http.Client _client;
  final DateTime Function() _now;
  final _loading = <String, Future<void>>{};

  /// The rate of [day], or the last one before it. Null if none is known; the
  /// app then asks for it and never guesses.
  Future<ExchangeRate?> find(String from, String to, DateTime day) async {
    if (from == to) return null;
    try {
      return await _find(from, to, day);
    } on DatabaseException {
      return null;
    }
  }

  Future<ExchangeRate?> _find(String from, String to, DateTime day) async {
    final today = _now();
    final wanted = day.isAfter(today) ? today : day;
    final exact = await _stored(from, to, wanted, maxAge: Duration.zero);
    if (exact != null) return exact;
    final key = dayToString(wanted);
    try {
      // The block body matters: returning the removed future would make it wait
      // for itself.
      await (_loading[key] ??= _load(wanted).whenComplete(() {
        _loading.remove(key);
      }));
    } catch (_) {
      // No network or no answer. A recent stored rate is good enough.
    }
    return _stored(from, to, wanted, maxAge: _maxAge);
  }

  Future<ExchangeRate?> _stored(
    String from,
    String to,
    DateTime day, {
    required Duration maxAge,
  }) async {
    final rows = await db.rawQuery(
      '''
      SELECT ${_quote('a', from)} AS a, ${_quote('b', to)} AS b,
             min(a.quoted_on, b.quoted_on) AS quoted_on
      FROM rates a JOIN rates b ON b.day = a.day
      WHERE a.currency = ? AND b.currency = ? AND a.day <= ?
        AND (a.day = ? OR min(a.quoted_on, b.quoted_on) >= ?)
      ORDER BY a.day DESC LIMIT 1
      ''',
      [
        from == 'EUR' ? to : from,
        to == 'EUR' ? from : to,
        dayToString(day),
        dayToString(day),
        dayToString(DateTime(day.year, day.month, day.day - maxAge.inDays)),
      ],
    );
    if (rows.isEmpty) return null;
    final r = rows.single;
    return ExchangeRate.cross(
      from: from,
      fromQuote: r['a']! as String,
      to: to,
      toQuote: r['b']! as String,
      source: 'frankfurter',
      date: dayFromString(r['quoted_on']! as String),
    );
  }

  /// The euro itself has no row, one euro is one euro.
  static final _day = RegExp(r'^\d{4}-\d{2}-\d{2}$');

  static String _quote(String table, String currency) =>
      currency == 'EUR' ? "'1'" : '$table.per_euro';

  Future<void> _load(DateTime day) async {
    final answer = await _client
        .get(
          Uri.https(_host, '/v2/rates', {
            'date': dayToString(day),
            'base': 'EUR',
          }),
        )
        .timeout(_timeout);
    if (answer.statusCode != 200) return;
    final quotes = parse(answer.body);
    final batch = db.batch();
    for (final q in quotes) {
      batch.insert('rates', {
        // Weekends and holidays are answered with the last trading day. The
        // rate is stored for the day that was asked for, so the question is
        // not repeated, together with the day it is really from.
        'day': dayToString(day),
        'currency': q.currency,
        'per_euro': q.perEuro,
        'quoted_on': q.date ?? dayToString(day),
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    }
    await batch.commit(noResult: true);
  }

  /// Reads the answer of the service and skips everything that is not a plain
  /// positive rate.
  static List<({String currency, String perEuro, String? date})> parse(
    String body,
  ) {
    final json = jsonDecode(body);
    if (json is! List) return const [];
    final result = <({String currency, String perEuro, String? date})>[];
    for (final row in json) {
      if (row is! Map || row['base'] != 'EUR') continue;
      final currency = row['quote'];
      final rate = row['rate'];
      if (currency is! String || rate is! num) continue;
      var text = '$rate';
      if (text.contains('e')) text = rate.toStringAsFixed(20);
      if (ExchangeRate.isValid(text)) {
        final date = row['date'];
        result.add((
          currency: currency,
          perEuro: text,
          date: date is String && _day.hasMatch(date) ? date : null,
        ));
      }
    }
    return result;
  }
}
