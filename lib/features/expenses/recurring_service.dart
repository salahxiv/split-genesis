import 'package:uuid/uuid.dart';

import '../../core/money/exchange_rate.dart';
import '../../data/rates.dart';
import '../../data/store.dart';
import '../../domain/models.dart';

/// Creates the expenses that are due from recurring ones.
///
/// The id of each expense follows from the template and the day. Two devices
/// that do this at the same time create the same entry, and an expense that
/// was deleted does not come back.
class RecurringService {
  RecurringService(this.store, {this.rates, DateTime Function()? now})
    : _now = now ?? DateTime.now;

  final Store store;
  final Rates? rates;
  final DateTime Function() _now;

  static String expenseId(String recurringId, DateTime day) =>
      const Uuid().v5(Namespace.url.value, '$recurringId/${dayToString(day)}');

  /// The first expense carries the id of day one, so it is not created twice.
  static List<Write> start(Expense first, RecurrenceUnit unit, int every) {
    final id = first.id;
    final template = Recurring(
      id: id,
      template: first,
      unit: unit,
      every: every,
      start: first.date,
    );
    return [
      Write(EntryType.recurring, id, template.toJson()),
      Write(
        EntryType.expense,
        expenseId(id, first.date),
        _on(template, first.date, first.rate).toJson(),
      ),
    ];
  }

  static Expense _on(Recurring r, DateTime day, ExchangeRate? rate) {
    final t = r.template;
    return Expense(
      id: expenseId(r.id, day),
      title: t.title,
      category: t.category,
      note: t.note,
      date: day,
      amount: t.amount,
      currency: t.currency,
      rate: rate,
      payers: t.payers,
      mode: t.mode,
      inputs: t.inputs,
      shares: t.shares,
      isRefund: t.isRefund,
      recurringId: r.id,
    );
  }

  /// Returns how many expenses were created.
  Future<int> run(String groupId) async {
    final now = _now();
    final today = DateTime(now.year, now.month, now.day);
    final entries = await store.entries(groupId, includeDeleted: true);
    final known = {
      for (final e in entries)
        if (e.type == EntryType.expense) e.id,
    };
    var currency = 'EUR';
    for (final e in entries) {
      if (e.type == EntryType.group) {
        currency = GroupInfo.fromJson(e.id, e.payload).currency;
      }
    }
    final writes = <Write>[];
    for (final e in entries) {
      if (e.type != EntryType.recurring || e.deleted) continue;
      final Recurring r;
      try {
        r = Recurring.fromJson(e.id, e.payload, currency);
      } catch (_) {
        continue; // Written by an app version this one does not know.
      }
      if (r.paused) continue;
      for (final day in r.dueUntil(today)) {
        final id = expenseId(r.id, day);
        if (known.contains(id)) continue;
        final from = r.template.currency;
        final rate =
            from == currency
                ? null
                : await rates?.find(from, currency, day) ?? r.template.rate;
        writes.add(
          Write(
            EntryType.expense,
            id,
            _on(r, day, rate).toJson(),
            onlyIfNew: true,
          ),
        );
      }
    }
    await store.write(groupId, writes);
    return writes.length;
  }
}
