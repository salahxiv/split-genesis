import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../app/context.dart';
import '../../app/providers.dart';
import '../../core/money/currency.dart';
import '../../core/money/ledger.dart';
import '../../core/money/money_format.dart';
import '../../data/store.dart';
import '../../domain/group_data.dart';
import '../../domain/models.dart';
import '../../widgets/common.dart';
import '../../widgets/form_scope.dart';
import '../../widgets/money_input.dart';
import '../../widgets/prompt.dart';
import '../../widgets/rate_prompt.dart';

/// Enters or edits money that changed hands between two members.
class PaymentEditorScreen extends ConsumerStatefulWidget {
  const PaymentEditorScreen({
    super.key,
    required this.group,
    this.existing,
    this.suggestion,
  });

  final GroupData group;
  final PaymentItem? existing;
  final Transfer? suggestion;

  @override
  ConsumerState<PaymentEditorScreen> createState() =>
      _PaymentEditorScreenState();
}

class _PaymentEditorScreenState extends ConsumerState<PaymentEditorScreen> {
  late final _old = widget.existing?.payment;
  late final String _id = _old?.id ?? const Uuid().v4();
  late final String _currency = _old?.currency ?? widget.group.currency;
  late var _rate = _old?.rate;
  late var _input = AmountInput.of(
    _old?.amount ?? widget.suggestion?.amount ?? 0,
    Currency.of(_currency).digits,
  );
  late String _from =
      _old?.from ?? widget.suggestion?.from ?? widget.group.me ?? _people.first;
  late String _to =
      _old?.to ??
      widget.suggestion?.to ??
      _people.firstWhere((id) => id != _from, orElse: () => _from);
  late var _date =
      _old?.date ??
      DateTime(DateTime.now().year, DateTime.now().month, DateTime.now().day);
  late var _note = _old?.note ?? '';
  late final Object _atStart;
  var _saving = false;

  Object get _entered => (_from, _to, _input.minor, _date, _note, _rate?.value);

  @override
  void initState() {
    super.initState();
    _atStart = _entered;
  }

  GroupData get _group => widget.group;
  bool get _canEdit => _group.row.syncState != GroupSyncState.removed;

  late final List<String> _people = [
    for (final m in _group.members.values)
      if (!m.removed ||
          _group.balance(m.id) != 0 ||
          m.id == _old?.from ||
          m.id == _old?.to)
        m.id,
  ];

  String _name(String id) =>
      id == _group.me ? context.l10n.you : _group.name(id);

  Future<void> _pick({required bool payer}) async {
    final id = await showModalBottomSheet<String>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      builder:
          (context) => ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.only(bottom: 24),
            children: [
              for (final id in _people)
                ListTile(
                  title: Text(_name(id)),
                  selected: id == (payer ? _from : _to),
                  trailing:
                      id == (payer ? _from : _to)
                          ? const Icon(Icons.check)
                          : null,
                  onTap: () => Navigator.pop(context, id),
                ),
            ],
          ),
    );
    if (id == null) return;
    setState(() {
      // Choosing the other person swaps both.
      if (payer) {
        if (id == _to) _to = _from;
        _from = id;
      } else {
        if (id == _from) _from = _to;
        _to = id;
      }
    });
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() => _saving = true);
    final navigator = Navigator.of(context);
    final payment = Payment(
      id: _id,
      from: _from,
      to: _to,
      amount: _input.minor,
      currency: _currency,
      date: _date,
      note: _note,
      rate: _rate,
    );
    final done = await context.save(
      () => ref.read(storeProvider).write(_group.id, [
        Write(
          EntryType.payment,
          _id,
          payment.toJson(),
          basedOn: widget.existing?.entry.payload,
        ),
      ]),
    );
    if (done) {
      unawaited(HapticFeedback.mediumImpact());
      navigator.pop();
    } else if (mounted) {
      setState(() => _saving = false);
    }
  }

  Future<void> _delete() async {
    final l = context.l10n;
    final store = ref.read(storeProvider);
    final messenger = ScaffoldMessenger.of(context);
    Navigator.pop(context);
    await store.write(_group.id, [Write.delete(EntryType.payment, _id)]);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(l.deleted),
          action: SnackBarAction(
            label: l.undo,
            onPressed:
                () => store.write(_group.id, [
                  Write.restore(EntryType.payment, _id),
                ]),
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final foreign = _currency != _group.currency;
    Widget person(String id, {required bool payer}) => TextButton(
      onPressed: _canEdit ? () => _pick(payer: payer) : null,
      child: Text(_name(id)),
    );
    return FormScope(
      changed: _entered != _atStart,
      child: Scaffold(
        appBar: AppBar(
          leading: const CloseFormButton(),
          title: Text(l.payment),
          actions: [
            if (widget.existing != null && _canEdit)
              IconButton(
                tooltip: l.delete,
                icon: const Icon(Icons.delete_outline),
                onPressed: _delete,
              ),
          ],
        ),
        body: NumberPadForm(
          amount: AmountDisplay(input: _input, currency: _currency),
          pad:
              _canEdit
                  ? NumberPad(
                    input: _input,
                    onChanged: (v) => setState(() => _input = v),
                  )
                  : null,
          children: [
            if (foreign)
              _rate == null
                  ? Marked(
                    l.rateMissingLong,
                    actions: [(l.enterRate, _enterRate)],
                  )
                  : TextButton(
                    onPressed: _enterRate,
                    child: Text(convertedText(context, _rate!, _input.minor)),
                  ),
            Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                person(_from, payer: true),
                Text(_from == _group.me ? l.havePaidTo : l.hasPaidTo),
                person(_to, payer: false),
              ],
            ),
            Center(
              child: Wrap(
                spacing: 8,
                children: [
                  ActionChip(
                    avatar: Icon(
                      Icons.event,
                      size: 18,
                      color: context.colors.pen,
                    ),
                    label: Text(context.shortDay(_date)),
                    onPressed: _canEdit ? _pickDate : null,
                  ),
                  ActionChip(
                    avatar: Icon(
                      Icons.notes,
                      size: 18,
                      color: context.colors.pen,
                    ),
                    label: Text(_note.isEmpty ? l.note : _note),
                    onPressed: _canEdit ? _enterNote : null,
                  ),
                ],
              ),
            ),
          ],
        ),
        bottomNavigationBar:
            _canEdit
                ? BottomAction(
                  label: l.save,
                  busy: _saving,
                  onPressed:
                      _input.minor > 0 &&
                              _from != _to &&
                              (!foreign ||
                                  _rate == null ||
                                  _rate!.convert(_input.minor) != null)
                          ? _save
                          : null,
                )
                : null,
      ),
    );
  }

  Future<void> _enterRate() async {
    final rate = await promptRate(
      context,
      from: _currency,
      to: _group.currency,
      day: _date,
      current: _rate,
    );
    if (rate != null) setState(() => _rate = rate);
  }

  Future<void> _pickDate() async {
    final date = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: DateTime(DateTime.now().year + 1),
    );
    if (date != null) setState(() => _date = date);
  }

  Future<void> _enterNote() async {
    final text = await promptText(
      context,
      title: context.l10n.note,
      initial: _note,
      maxLength: 200,
    );
    if (text != null) setState(() => _note = text);
  }
}
