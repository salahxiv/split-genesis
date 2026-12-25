import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../../core/money/allocation.dart';
import '../../core/money/currency.dart';
import '../../core/money/exchange_rate.dart';
import '../../core/money/money_format.dart';
import '../../core/money/split.dart';
import '../../domain/group_data.dart';
import '../../domain/models.dart';

/// An expense while it is being entered or edited. Holds no widgets, so every
/// rule can be tested on its own.
class ExpenseDraft extends ChangeNotifier {
  ExpenseDraft._(
    this.group,
    this.id,
    this.opened,
    this._before,
    this._input,
    this._currency,
    this._date,
    this.payer,
    this.mode,
    this.inputs,
  );

  /// Everybody takes part, paid by the person using the app.
  factory ExpenseDraft.create(GroupData group, {DateTime? today}) {
    final people = group.active;
    final day = today ?? DateTime.now();
    return ExpenseDraft._(
      group,
      const Uuid().v4(),
      null,
      null,
      AmountInput.empty(Currency.of(group.currency).digits),
      group.currency,
      DateTime(day.year, day.month, day.day),
      people.any((m) => m.id == group.me) ? group.me : people.firstOrNull?.id,
      SplitMode.equal,
      {for (final m in people) m.id: 1},
    );
  }

  factory ExpenseDraft.edit(GroupData group, Expense e, {Json? opened}) {
    final draft =
        ExpenseDraft._(
            group,
            e.id,
            opened ?? e.toJson(),
            e,
            AmountInput.of(e.amount, Currency.of(e.currency).digits),
            e.currency,
            e.date,
            e.payers.length == 1 ? e.payers.keys.single : null,
            e.mode,
            Map.of(e.inputs),
          )
          ..payers = Map.of(e.payers)
          .._rate = e.rate
          ..title = e.title
          ..category = e.category
          ..note = e.note
          .._isRefund = e.isRefund
          .._recurringId = e.recurringId;
    // Old data can lack the entered values. The amounts are what counts then.
    if (computeSplit(
          mode: e.mode,
          total: e.amount,
          inputs: e.inputs,
          seed: e.id,
        )
        is! SplitOk) {
      draft
        ..mode = SplitMode.exact
        ..inputs = Map.of(e.shares);
    }
    return draft;
  }

  final GroupData group;
  final String id;

  /// The stored state when editing began, null for a new expense.
  final Json? opened;
  final Expense? _before;

  String title = '';
  String category = 'general';
  String note = '';

  /// Repeat as (unit, every). Only for new expenses.
  (RecurrenceUnit, int)? repeat;

  AmountInput _input;
  String _currency;
  ExchangeRate? _rate;
  DateTime _date;
  bool _isRefund = false;
  String? _recurringId;

  /// The one person who paid, or null if several did, see [payers].
  String? payer;
  Map<String, int> payers = {};
  SplitMode mode;

  /// Per participant: 1, a weight, basis points or minor units.
  Map<String, int> inputs;

  bool get isNew => opened == null;
  AmountInput get input => _input;
  int get amount => _input.minor;
  String get currency => _currency;
  ExchangeRate? get rate => _rate;
  DateTime get date => _date;
  bool get isRefund => _isRefund;
  bool get isForeign => _currency != group.currency;

  /// Members to choose from: active ones, and former ones already in here.
  List<Member> get people => [
    for (final m in group.members.values)
      if (!m.removed ||
          inputs.containsKey(m.id) ||
          payers.containsKey(m.id) ||
          payer == m.id)
        m,
  ];

  set input(AmountInput v) => _set(() => _input = v);
  set date(DateTime v) => _set(() => _date = v);
  set isRefund(bool v) => _set(() => _isRefund = v);

  /// Ignores a rate for other currencies. It can arrive late, after the person
  /// has already chosen another currency.
  set rate(ExchangeRate? v) {
    if (v != null && (v.from != _currency || v.to != group.currency)) return;
    _set(() => _rate = v);
  }

  void touch() => notifyListeners();

  void _set(void Function() change) {
    change();
    notifyListeners();
  }

  void setCurrency(String code) => _set(() {
    if (code == _currency) return;
    _currency = code;
    _rate = null;
    _input = _input.withDigits(Currency.of(code).digits);
  });

  void setPayer(String memberId) => _set(() {
    payer = memberId;
    payers = {};
  });

  /// Switches to several payers, starting with what is known.
  void setSeveralPayers() => _set(() {
    if (payer case final p?) payers = {p: amount};
    payer = null;
  });

  void setPayerAmount(String memberId, int value) => _set(() {
    value > 0 ? payers[memberId] = value : payers.remove(memberId);
  });

  /// What is still missing from the payers; negative if it is too much.
  int get payersMissing =>
      payer != null ? 0 : amount - payers.values.fold<int>(0, (a, b) => a + b);

  /// As long as nobody touches amount or split, the stored shares stay. They
  /// can carry the extra cent elsewhere, for example after a repetition.
  SplitResult get split {
    final b = _before;
    if (b != null &&
        b.amount == amount &&
        b.mode == mode &&
        mapEquals(b.inputs, inputs)) {
      return SplitOk(b.shares);
    }
    return computeSplit(mode: mode, total: amount, inputs: inputs, seed: id);
  }

  /// Amount per person, for as long as the split adds up.
  Map<String, int> get shares => switch (split) {
    SplitOk(:final amounts) => amounts,
    _ => mode == SplitMode.exact ? inputs : const {},
  };

  /// Changes the mode and keeps the result as close as possible to before.
  void setMode(SplitMode next) => _set(() {
    if (next == mode) return;
    final before = shares;
    final people = [
      for (final e in inputs.entries)
        if (e.value > 0 || mode == SplitMode.equal) e.key,
    ];
    if (people.isEmpty) people.addAll(group.active.map((m) => m.id));
    final even = {for (final p in people) p: 1};
    final weights = before.values.any((v) => v > 0) ? before : even;
    inputs = switch (next) {
      SplitMode.equal || SplitMode.shares => even,
      SplitMode.percent => allocate(
        total: fullPercent,
        weights: weights,
        seed: id,
      ),
      SplitMode.exact => allocate(total: amount, weights: weights, seed: id),
    };
    mode = next;
  });

  void setParticipant(String memberId, bool takesPart) => _set(() {
    if (!takesPart) {
      inputs.remove(memberId);
    } else {
      inputs[memberId] =
          mode == SplitMode.equal || mode == SplitMode.shares ? 1 : 0;
    }
  });

  void setInput(String memberId, int value) =>
      _set(() => inputs[memberId] = value);

  bool get canSave =>
      amount > 0 &&
      amount <= maxAmountMinor &&
      (payer != null || payersMissing == 0) &&
      split is SplitOk &&
      !rateTooLarge;

  /// The rate must be mistyped: the result is beyond every sensible amount.
  bool get rateTooLarge =>
      isForeign && _rate != null && _rate!.convert(amount) == null;

  /// The amount in the currency of the group, null while the rate is unknown.
  int? get converted => isForeign ? _rate?.convert(amount) : amount;

  Expense build() {
    final amounts = (split as SplitOk).amounts;
    final takesPart = {
      for (final e in inputs.entries)
        if (mode == SplitMode.equal || e.value > 0) e.key: e.value,
    };
    return Expense(
      id: id,
      title: title.trim(),
      category: category,
      note: note.trim(),
      date: _date,
      amount: amount,
      currency: _currency,
      rate: isForeign ? _rate : null,
      payers: payer != null ? {payer!: amount} : Map.of(payers),
      mode: mode,
      inputs: takesPart,
      shares: {
        for (final e in amounts.entries)
          if (takesPart.containsKey(e.key)) e.key: e.value,
      },
      isRefund: _isRefund,
      recurringId: _recurringId,
    );
  }
}
