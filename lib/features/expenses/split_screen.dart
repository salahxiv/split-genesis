import 'package:flutter/material.dart';

import '../../app/context.dart';
import '../../core/money/currency.dart';
import '../../core/money/split.dart';
import '../../domain/models.dart';
import '../../widgets/common.dart';
import '../../widgets/value_field.dart';
import 'expense_draft.dart';
import 'expense_text.dart';

/// Who takes part, and with how much.
class SplitScreen extends StatelessWidget {
  const SplitScreen({super.key, required this.draft});

  final ExpenseDraft draft;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: draft,
    builder: (context, _) {
      final l = context.l10n;
      final shares = draft.shares;
      return PopScope(
        // A number that cannot be read must not disappear unnoticed.
        canPop: draft.isReadable,
        child: Scaffold(
          appBar: AppBar(title: Text(l.splitTitle)),
          body: ListView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.only(bottom: 24),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
                child: Wrap(
                  spacing: 8,
                  children: [
                    for (final (mode, label) in [
                      (SplitMode.equal, l.modeEqual),
                      (SplitMode.shares, l.modeShares),
                      (SplitMode.exact, l.modeAmounts),
                      (SplitMode.percent, l.modePercent),
                    ])
                      ChoiceChip(
                        label: Text(label),
                        selected: draft.mode == mode,
                        onSelected: (_) => draft.setMode(mode),
                      ),
                  ],
                ),
              ),
              for (final m in draft.people) _person(context, m, shares[m.id]),
            ],
          ),
          bottomNavigationBar: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (splitProblem(context, draft) case final text?) Marked(text),
              BottomAction(
                label: l.done,
                onPressed:
                    draft.isReadable ? () => Navigator.pop(context) : null,
              ),
            ],
          ),
        ),
      );
    },
  );

  Widget _person(BuildContext context, Member m, int? share) {
    final l = context.l10n;
    final name = m.id == draft.group.me ? l.you : m.name;
    final amount =
        share == null ? '' : context.money.format(share, draft.currency);
    final takesPart = draft.inputs.containsKey(m.id);
    if (draft.mode == SplitMode.equal) {
      return CheckboxListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 20),
        title: Text(name),
        secondary: Text(amount, style: context.text.bodyMedium),
        value: takesPart,
        onChanged: (v) => draft.setParticipant(m.id, v ?? false),
      );
    }
    final value = draft.inputs[m.id] ?? 0;
    final missing = switch (draft.split) {
      SplitMismatch(:final missing) => missing,
      _ => 0,
    };
    final nameFor = payerNameFor(context, draft.group, m.id);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name, style: context.text.titleMedium),
                if (draft.mode != SplitMode.exact)
                  Text(amount, style: context.text.bodySmall),
              ],
            ),
          ),
          if (draft.mode == SplitMode.shares) ...[
            IconButton(
              tooltip: l.lessFor(nameFor),
              icon: const Icon(Icons.remove_circle_outline),
              color: context.colors.pen,
              onPressed:
                  value == 0 ? null : () => draft.setInput(m.id, value - 1),
            ),
            SizedBox(
              width: 32,
              child: Text(
                '$value',
                textAlign: TextAlign.center,
                style: context.text.titleLarge,
              ),
            ),
            IconButton(
              tooltip: l.moreFor(nameFor),
              icon: const Icon(Icons.add_circle_outline),
              color: context.colors.pen,
              onPressed:
                  value >= 999 ? null : () => draft.setInput(m.id, value + 1),
            ),
          ] else ...[
            if (missing != 0 && value + missing >= 0)
              TextButton(
                onPressed: () => draft.setInput(m.id, value + missing),
                child: Text(l.theRest),
              ),
            const SizedBox(width: 4),
            ValueField(
              key: ValueKey((draft.mode, m.id)),
              value: value,
              // Percent has two digits like the euro.
              currency:
                  draft.mode == SplitMode.percent ? 'EUR' : draft.currency,
              suffix:
                  draft.mode == SplitMode.percent
                      ? '%'
                      : Currency.of(draft.currency).symbol,
              label: l.valueFor(nameFor),
              onChanged: (v) => draft.setInput(m.id, v),
            ),
          ],
        ],
      ),
    );
  }
}

/// Why the split does not add up yet, null if it does.
String? splitProblem(BuildContext context, ExpenseDraft draft) {
  final l = context.l10n;
  switch (draft.split) {
    case SplitOk():
      return null;
    case SplitEmpty():
      return l.nobodyTakesPart;
    case SplitMismatch(:final missing):
      final amount =
          draft.mode == SplitMode.percent
              ? _percent(context, missing.abs())
              : context.money.format(missing.abs(), draft.currency);
      return missing > 0 ? l.stillMissing(amount) : l.tooMuch(amount);
  }
}

String _percent(BuildContext context, int basisPoints) {
  final text = context.money.plain(basisPoints, 'EUR');
  final zeros = '${context.money.decimalSeparator}00';
  return '${text.endsWith(zeros) ? text.substring(0, text.length - 3) : text} %';
}
