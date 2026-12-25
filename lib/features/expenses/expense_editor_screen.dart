import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/catalog.dart';
import '../../app/context.dart';
import '../../app/providers.dart';
import '../../core/money/exchange_rate.dart';
import '../../core/money/split.dart';
import '../../data/store.dart';
import '../../domain/group_data.dart';
import '../../domain/models.dart';
import '../../sync/merge.dart';
import '../../widgets/common.dart';
import '../../widgets/money_input.dart';
import '../../widgets/prompt.dart';
import '../../widgets/rate_prompt.dart';
import 'expense_draft.dart';
import 'expense_text.dart';
import 'payers_screen.dart';
import 'recurring_service.dart';
import 'split_screen.dart';

/// Enters and edits an expense. The usual case, paid by me and split equally,
/// needs nothing but the amount.
class ExpenseEditorScreen extends ConsumerStatefulWidget {
  const ExpenseEditorScreen({super.key, required this.group, this.existing});

  final GroupData group;
  final ExpenseItem? existing;

  @override
  ConsumerState<ExpenseEditorScreen> createState() =>
      _ExpenseEditorScreenState();
}

class _ExpenseEditorScreenState extends ConsumerState<ExpenseEditorScreen> {
  late final ExpenseDraft _draft =
      widget.existing == null
          ? ExpenseDraft.create(widget.group)
          : ExpenseDraft.edit(
            widget.group,
            widget.existing!.expense,
            opened: widget.existing!.entry.payload,
          );
  late final _title = TextEditingController(text: _draft.title);
  final _titleFocus = FocusNode();
  var _loadingRate = false;
  var _saving = false;

  GroupData get _group => widget.group;

  @override
  void initState() {
    super.initState();
    _titleFocus.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _title.dispose();
    _titleFocus.dispose();
    _draft.dispose();
    super.dispose();
  }

  bool get _changed {
    if (_draft.isNew) return _draft.amount > 0 || _draft.title.isNotEmpty;
    if (!_draft.canSave) return true;
    return !jsonEquals(_draft.build().toJson(), {
      ..._draft.opened!,
      'review': false,
    });
  }

  Future<void> _loadRate() async {
    final draft = _draft;
    if (!draft.isForeign || draft.rate?.source == ExchangeRate.manual) return;
    final (currency, date) = (draft.currency, draft.date);
    setState(() => _loadingRate = true);
    final rate = await ref
        .read(ratesProvider)
        .find(currency, _group.currency, date);
    // Something else may have been chosen while waiting.
    if (!mounted || draft.currency != currency || draft.date != date) return;
    draft.rate = rate;
    setState(() => _loadingRate = false);
  }

  Future<void> _pickCurrency() async {
    final used = {
      _group.currency,
      for (final e in _group.expenses.take(50)) e.currency,
    };
    final code = await pickCurrency(
      context,
      selected: _draft.currency,
      first: used.toList(),
    );
    if (code == null) return;
    _draft.setCurrency(code);
    unawaited(_loadRate());
  }

  Future<void> _enterRate() async {
    final rate = await promptRate(
      context,
      from: _draft.currency,
      to: _group.currency,
      day: _draft.date,
      current: _draft.rate,
    );
    if (rate != null) _draft.rate = rate;
  }

  Future<void> _pickDate() async {
    final today = DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: _draft.date,
      firstDate: DateTime(2000),
      lastDate: DateTime(today.year + 5),
    );
    if (date == null) return;
    _draft.date = date;
    unawaited(_loadRate());
  }

  Future<void> _pickCategory() async {
    final key = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder:
          (context) => SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
            child: Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final c in categories)
                  ChoiceChip(
                    avatar: Icon(c.icon, size: 18, color: context.colors.pen),
                    showCheckmark: false,
                    label: Text(c.label(context.l10n)),
                    selected: c.key == _draft.category,
                    onSelected: (_) => Navigator.pop(context, c.key),
                  ),
              ],
            ),
          ),
    );
    if (key != null) {
      _draft
        ..category = key
        ..touch();
    }
  }

  Future<void> _enterNote() async {
    final text = await promptText(
      context,
      title: context.l10n.note,
      initial: _draft.note,
      maxLength: 500,
      maxLines: 4,
    );
    if (text != null) {
      _draft
        ..note = text
        ..touch();
    }
  }

  Future<void> _pickRepeat() async {
    final l = context.l10n;
    const options = [
      (RecurrenceUnit.week, 1),
      (RecurrenceUnit.week, 2),
      (RecurrenceUnit.month, 1),
      (RecurrenceUnit.month, 3),
      (RecurrenceUnit.year, 1),
    ];
    final choice = await showModalBottomSheet<(RecurrenceUnit, int)?>(
      context: context,
      useSafeArea: true,
      builder:
          (context) => ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.only(bottom: 24),
            children: [
              ListTile(
                title: Text(l.repeatNever),
                onTap: () => Navigator.pop(context, (RecurrenceUnit.week, 0)),
              ),
              for (final (unit, every) in options)
                ListTile(
                  title: Text(repeatText(context, unit, every)),
                  selected: _draft.repeat == (unit, every),
                  onTap: () => Navigator.pop(context, (unit, every)),
                ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Text(l.repeatHint, style: context.text.bodySmall),
              ),
            ],
          ),
    );
    if (choice == null) return;
    _draft
      ..repeat = choice.$2 == 0 ? null : choice
      ..touch();
  }

  /// Expenses with the same beginning, to enter the weekly shopping again
  /// with one tap.
  List<Expense> get _suggestions {
    final text = _title.text.trim().toLowerCase();
    if (text.isEmpty || !_draft.isNew) return const [];
    final found = <String, Expense>{};
    for (final e in _group.expenses) {
      final title = e.title.toLowerCase();
      if (title.startsWith(text) && title != text) {
        found.putIfAbsent(title, () => e);
        if (found.length == 4) break;
      }
    }
    return found.values.toList();
  }

  void _useSuggestion(Expense e) {
    _title.text = e.title;
    _draft
      ..title = e.title
      ..category = e.category;
    final active = {for (final m in _group.active) m.id};
    if (e.mode != SplitMode.exact && active.containsAll(e.inputs.keys)) {
      _draft
        ..mode = e.mode
        ..inputs = Map.of(e.inputs);
    }
    _draft.touch();
    _titleFocus.unfocus();
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    final navigator = Navigator.of(context);
    final e = _draft.build();
    await ref
        .read(storeProvider)
        .write(
          _group.id,
          _draft.isNew && _draft.repeat != null
              ? RecurringService.start(e, _draft.repeat!.$1, _draft.repeat!.$2)
              : [
                Write(
                  EntryType.expense,
                  e.id,
                  e.toJson(),
                  basedOn: _draft.opened,
                ),
              ],
        );
    unawaited(HapticFeedback.mediumImpact());
    navigator.pop();
  }

  Future<void> _close() async {
    final l = context.l10n;
    final navigator = Navigator.of(context);
    if (!_changed ||
        await context.confirm(
          title: l.discardTitle,
          body: l.discardBody,
          action: l.discard,
        )) {
      navigator.pop();
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) unawaited(_close());
    },
    child: ListenableBuilder(listenable: _draft, builder: _build),
  );

  Widget _build(BuildContext context, _) {
    final l = context.l10n;
    final writing = _titleFocus.hasFocus;
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: l.close,
          icon: const Icon(Icons.close),
          onPressed: _close,
        ),
        title: Text(_draft.isNew ? l.newExpense : l.editExpense),
      ),
      body: NumberPadForm(
        amount: AmountDisplay(
          input: _draft.input,
          currency: _draft.currency,
          onCurrencyTap: _pickCurrency,
        ),
        // The keyboard needs the space while a title is typed.
        pad:
            writing
                ? null
                : NumberPad(
                  input: _draft.input,
                  onChanged: (v) => _draft.input = v,
                ),
        children: [
          if (_draft.isForeign) _rate(context),
          _sentence(context),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 4),
            child: TextField(
              controller: _title,
              focusNode: _titleFocus,
              maxLength: 100,
              textCapitalization: TextCapitalization.sentences,
              textInputAction: TextInputAction.done,
              decoration: InputDecoration(hintText: l.whatFor, counterText: ''),
              onChanged: (v) {
                _draft
                  ..title = v
                  ..touch();
              },
            ),
          ),
          if (writing && _suggestions.isNotEmpty)
            _chips([
              for (final e in _suggestions)
                ActionChip(
                  avatar: Icon(
                    categoryOf(e.category).icon,
                    size: 18,
                    color: context.colors.pen,
                  ),
                  label: Text(e.title),
                  onPressed: () => _useSuggestion(e),
                ),
            ]),
          _details(context),
        ],
      ),
      bottomNavigationBar:
          writing
              ? null
              : BottomAction(
                label:
                    _draft.amount == 0
                        ? l.save
                        : l.saveAmount(
                          context.money.format(_draft.amount, _draft.currency),
                        ),
                busy: _saving,
                onPressed: _draft.canSave ? _save : null,
              ),
    );
  }

  Widget _rate(BuildContext context) {
    final l = context.l10n;
    final rate = _draft.rate;
    if (rate == null) {
      return _loadingRate
          ? Padding(
            padding: const EdgeInsets.all(12),
            child: Text(l.loading, style: context.text.bodySmall),
          )
          : Marked(l.rateNotFound, actions: [(l.enterRate, _enterRate)]);
    }
    return TextButton(
      onPressed: _enterRate,
      child: Text(
        convertedText(context, rate, _draft.amount),
        textAlign: TextAlign.center,
      ),
    );
  }

  Widget _sentence(BuildContext context) {
    final payers = _draft.payer != null ? [_draft.payer!] : _draft.payers.keys;
    final splitOk = _draft.amount == 0 || _draft.split is SplitOk;
    final payersOk = _draft.amount == 0 || _draft.payersMissing == 0;
    Widget link(String text, bool ok, Widget screen) => TextButton(
      onPressed: () async {
        FocusScope.of(context).unfocus();
        await context.push(screen);
      },
      style: TextButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        minimumSize: const Size(44, 44),
        foregroundColor: ok ? null : context.colors.owes,
      ),
      child: Text(text),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Wrap(
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          link(
            payers.isEmpty
                ? context.l10n.choose
                : '${payerName(context, _group, payers)} '
                    '${paidVerb(context, _group, payers, isRefund: _draft.isRefund)},',
            payersOk,
            PayersScreen(draft: _draft),
          ),
          link(
            splitText(context, _group, _draft.mode, [
              for (final MapEntry(:key, :value) in _draft.inputs.entries)
                if (_draft.mode == SplitMode.equal || value > 0) key,
            ]),
            splitOk,
            SplitScreen(draft: _draft),
          ),
        ],
      ),
    );
  }

  Widget _details(BuildContext context) {
    final l = context.l10n;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final date = _draft.date;
    final category = categoryOf(_draft.category);
    Widget chip(IconData icon, String label, VoidCallback onPressed) =>
        ActionChip(
          avatar: Icon(icon, size: 18, color: context.colors.pen),
          label: Text(label),
          onPressed: onPressed,
        );
    return _chips([
      chip(
        Icons.event,
        date == today
            ? l.today
            : date == DateTime(now.year, now.month, now.day - 1)
            ? l.yesterday
            : context.shortDay(date),
        _pickDate,
      ),
      chip(category.icon, category.label(l), _pickCategory),
      chip(
        Icons.notes,
        _draft.note.isEmpty
            ? l.note
            : _draft.note.length > 20
            ? '${_draft.note.substring(0, 20)}…'
            : _draft.note,
        _enterNote,
      ),
      if (_draft.isNew)
        chip(
          Icons.repeat,
          _draft.repeat == null
              ? l.repeat
              : repeatText(context, _draft.repeat!.$1, _draft.repeat!.$2),
          _pickRepeat,
        ),
      FilterChip(
        label: Text(l.refund),
        selected: _draft.isRefund,
        onSelected: (v) => _draft.isRefund = v,
      ),
    ]);
  }

  Widget _chips(List<Widget> chips) => SizedBox(
    width: double.infinity,
    child: SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        children: [
          for (final c in chips)
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 8),
              child: c,
            ),
        ],
      ),
    ),
  );
}
