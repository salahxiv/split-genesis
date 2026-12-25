import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../core/money/allocation.dart';
import '../core/money/currency.dart';
import '../core/money/split.dart';
import '../domain/models.dart';
import 'store.dart';

/// What the import did. Kept in the database and shown once to the user.
class ImportReport {
  const ImportReport({
    required this.groups,
    required this.expenses,
    required this.payments,
    required this.needsReview,
    required this.skipped,
  });

  final int groups;
  final int expenses;
  final int payments;

  /// Expenses whose old numbers did not add up and were repaired.
  final int needsReview;

  /// Rows without any meaning, such as an amount of zero.
  final int skipped;

  Json toJson() => {
    'groups': groups,
    'expenses': expenses,
    'payments': payments,
    'needsReview': needsReview,
    'skipped': skipped,
  };

  factory ImportReport.fromJson(Json j) => ImportReport(
    groups: j['groups']! as int,
    expenses: j['expenses']! as int,
    payments: j['payments']! as int,
    needsReview: j['needsReview']! as int,
    skipped: j['skipped']! as int,
  );
}

/// Copies the data of older app versions (database schema 1 to 15).
///
/// The old file is opened read-only and stays where it is. Each group is
/// written in one transaction and skipped if it is already there, so an
/// interrupted import simply continues on the next start.
class LegacyImport {
  LegacyImport(this.store, {this.factory, DateTime Function()? now})
    : _now = now ?? DateTime.now;

  static const oldFileName = 'split_genesis.db';
  static const _doneKey = 'legacy_import';

  final Store store;
  final DatabaseFactory? factory;
  final DateTime Function() _now;

  /// Returns null if there is nothing to import or it was done before.
  /// [myName] is the name the user entered in the old app.
  Future<ImportReport?> run({String? path, String? myName}) async {
    if (await store.meta(_doneKey) != null) return null;
    final f = factory ?? databaseFactory;
    final file = path ?? p.join(await f.getDatabasesPath(), oldFileName);
    if (!File(file).existsSync()) return null;

    final old = await f.openDatabase(
      file,
      options: OpenDatabaseOptions(readOnly: true, singleInstance: false),
    );
    try {
      final report = await _Importer(store, old, _now(), myName).run();
      await store.setMeta(_doneKey, jsonEncode(report.toJson()));
      return report;
    } finally {
      await old.close();
    }
  }
}

typedef _Row = Map<String, Object?>;

class _Importer {
  _Importer(this.store, this.old, this.now, this.myName);

  final Store store;
  final Database old;
  final DateTime now;
  final String? myName;

  var _expenses = 0;
  var _payments = 0;
  var _review = 0;
  var _skipped = 0;

  Future<ImportReport> run() async {
    final tables = {
      for (final r in await old.query(
        'sqlite_master',
        columns: ['name'],
        where: "type = 'table'",
      ))
        r['name']! as String,
    };
    // Tables and columns were added over time; what is missing stays null.
    Future<List<_Row>> read(String table) async =>
        tables.contains(table) ? old.query(table) : const [];
    Map<Object?, List<_Row>> by(List<_Row> rows, String key) {
      final result = <Object?, List<_Row>>{};
      for (final r in rows) {
        (result[r[key]] ??= []).add(r);
      }
      return result;
    }

    final groups = await read('groups');
    final members = by(await read('members'), 'group_id');
    final expenses = by(await read('expenses'), 'group_id');
    final payments = by(await read('settlements'), 'group_id');
    final shares = by(await read('expense_splits'), 'expense_id');
    final payers = by(await read('expense_payers'), 'expense_id');
    final comments = by(await read('expense_comments'), 'expense_id');

    for (final g in groups) {
      final id = g['id']! as String;
      final currency = _currency(g['currency']);
      final people = {
        for (final m in members[id] ?? const <_Row>[])
          m['id']! as String: Member(
            id: m['id']! as String,
            name: _text(m['name'], '?', 60),
          ),
      };
      // Someone may be named in an expense but missing in the member list.
      String person(Object? memberId, [Object? name]) {
        final key = memberId! as String;
        people[key] ??= Member(
          id: key,
          name: _text(name, '?', 60),
          removed: true,
        );
        return key;
      }

      final writes = <Write>[];
      for (final e in expenses[id] ?? const <_Row>[]) {
        final expense = _expense(
          e,
          payers[e['id']] ?? const [],
          shares[e['id']] ?? const [],
          comments[e['id']] ?? const [],
          person,
        );
        if (expense == null) {
          _skipped++;
          continue;
        }
        _expenses++;
        if (expense.needsReview) _review++;
        final createdAt = _date(e['created_at']);
        writes.add(
          Write(
            EntryType.expense,
            expense.id,
            expense.toJson(),
            createdAt: createdAt,
          ),
        );
        if (_recurring(e, expense) case final rule?) {
          writes.add(Write(EntryType.recurring, rule.id, rule.toJson()));
        }
      }
      for (final s in payments[id] ?? const <_Row>[]) {
        final amount = _minor(null, s['amount'], currency);
        if (amount <= 0 || s['from_member_id'] == s['to_member_id']) {
          _skipped++;
          continue;
        }
        _payments++;
        final payment = Payment(
          id: s['id']! as String,
          from: person(s['from_member_id'], s['from_member_name']),
          to: person(s['to_member_id'], s['to_member_name']),
          amount: amount,
          currency: currency,
          date: _date(s['created_at']),
        );
        writes.add(
          Write(
            EntryType.payment,
            payment.id,
            payment.toJson(),
            createdAt: _date(s['created_at']),
          ),
        );
      }

      if (await store.group(id) != null) continue;
      final createdAt = _date(g['created_at']);
      final me = [
        for (final m in people.values)
          if (myName != null &&
              m.name.trim().toLowerCase() == myName!.trim().toLowerCase())
            m.id,
      ];
      await store.createGroup(
        id: id,
        myMemberId: me.length == 1 ? me.single : null,
        createdAt: createdAt,
        writes: [
          Write(
            EntryType.group,
            id,
            GroupInfo(
              id: id,
              name: _text(g['name'], '?', 100),
              currency: currency,
              icon: _text(g['type'], 'other', 40),
            ).toJson(),
            createdAt: createdAt,
          ),
          for (final m in people.values)
            Write(EntryType.member, m.id, m.toJson(), createdAt: createdAt),
          ...writes,
        ],
      );
    }
    return ImportReport(
      groups: groups.length,
      expenses: _expenses,
      payments: _payments,
      needsReview: _review,
      skipped: _skipped,
    );
  }

  Expense? _expense(
    _Row e,
    List<_Row> payerRows,
    List<_Row> shareRows,
    List<_Row> commentRows,
    String Function(Object?, [Object?]) person,
  ) {
    final currency = _currency(e['currency']);
    final signed = _minor(e['amount_cents'], e['amount'], currency);
    if (signed == 0) return null;
    final amount = signed.abs();
    final id = e['id']! as String;
    var review = amount > maxAmountMinor;
    if (review) return null;

    Map<String, int> parts(List<_Row> rows) {
      final result = <String, int>{};
      for (final r in rows) {
        final key = person(r['member_id']);
        final minor = _minor(r['amount_cents'], r['amount'], currency).abs();
        result[key] = (result[key] ?? 0) + minor;
      }
      return result;
    }

    // Old versions rounded each part on its own. A difference of up to one
    // unit per person is that rounding; more means the numbers were wrong.
    // The same seed for payers and shares keeps equal parts equal: who paid
    // exactly their own share must not end up with a debt.
    Map<String, int> repaired(Map<String, int> parts) {
      final sum = parts.values.fold<int>(0, (a, b) => a + b);
      if (sum == amount) return parts;
      if ((sum - amount).abs() > parts.length) review = true;
      return allocate(total: amount, weights: parts, seed: id);
    }

    bool empty(Map<String, int> m) => m.values.every((v) => v == 0);

    var payers = parts(payerRows);
    payers =
        empty(payers) ? {person(e['paid_by_id']): amount} : repaired(payers);
    var shares = parts(shareRows);
    if (empty(shares)) {
      // Nobody is known to owe anything, so the balances stay untouched.
      shares = Map.of(payers);
      review = true;
    } else {
      shares = repaired(shares);
    }

    final values = shares.values.toList()..sort();
    final title = _text(e['description'], '');
    final note = [
      for (final c in commentRows)
        '${_text(c['member_name'], '?')}: ${_text(c['content'], '')}',
    ].join('\n');
    final shortTitle = _cut(title, 200);
    final shortNote = _cut(note, 4000);
    if (shortTitle != title || shortNote != note) review = true;
    final equal =
        (e['split_type'] ?? 'equal') == 'equal' &&
        values.last - values.first <= 1;
    return Expense(
      id: id,
      title: shortTitle,
      category: _text(e['category'], 'general', 40),
      note: shortNote,
      date: _date(e['expense_date'] ?? e['created_at']),
      amount: amount,
      currency: currency,
      payers: payers,
      mode: equal ? SplitMode.equal : SplitMode.exact,
      inputs: equal ? {for (final k in shares.keys) k: 0} : shares,
      shares: shares,
      isRefund: signed < 0,
      needsReview: review,
    );
  }

  /// Repeating expenses never ran in old versions. The rule keeps its rhythm
  /// and continues with the next due date after today and after the expense it
  /// comes from, so no balance changes because of the update.
  Recurring? _recurring(_Row e, Expense expense) {
    if (e['is_recurring'] != 1 || e['recurring_parent_id'] != null) return null;
    final (unit, every) = switch (e['recurrence_interval']) {
      'weekly' => (RecurrenceUnit.week, 1),
      'biweekly' => (RecurrenceUnit.week, 2),
      _ => (RecurrenceUnit.month, 1),
    };
    final last = expense.date.isAfter(now) ? expense.date : now;
    return Recurring(
      id: '${expense.id}-r',
      template: expense,
      unit: unit,
      every: every,
      start: DateTime(expense.date.year, expense.date.month, expense.date.day),
      from: DateTime(last.year, last.month, last.day + 1),
    );
  }

  static String _text(Object? value, String fallback, [int? limit]) {
    final text = value is String ? value.trim() : '';
    if (text.isEmpty) return fallback;
    return limit == null ? text : _cut(text, limit);
  }

  /// The server refuses longer texts, and with a person every expense of theirs.
  static String _cut(String text, int limit) =>
      text.runes.length <= limit
          ? text
          : '${String.fromCharCodes(text.runes.take(limit - 1))}…';

  static String _currency(Object? value) {
    final code = _text(value, 'USD').toUpperCase();
    return RegExp(r'^[A-Z]{3}$').hasMatch(code) ? code : 'USD';
  }

  DateTime _date(Object? value) =>
      DateTime.tryParse(value is String ? value : '') ?? now;

  /// Old versions stored hundredths for every currency, even for yen, and the
  /// decimal amount next to it. The decimal amount is more precise for
  /// currencies with three digits, so it counts as long as both agree.
  static int _minor(Object? hundredths, Object? amount, String currency) {
    final value = (hundredths as num?)?.toInt() ?? 0;
    final decimal = (amount as num?) ?? 0;
    final units = Currency.of(currency).unitsPerMajor;
    if (value == 0 || (decimal * 100).round() == value) {
      return (decimal * units).round();
    }
    final scaled = value * units;
    return scaled % 100 == 0 ? scaled ~/ 100 : (scaled / 100).round();
  }
}
