import 'package:flutter/material.dart';

import '../../app/context.dart';
import '../../core/money/currency.dart';
import '../../widgets/common.dart';
import '../../widgets/value_field.dart';
import 'expense_draft.dart';
import 'expense_text.dart';

/// Who paid: one person with a tap, or several with their amounts.
class PayersScreen extends StatelessWidget {
  const PayersScreen({super.key, required this.draft});

  final ExpenseDraft draft;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: draft,
    builder: (context, _) {
      final l = context.l10n;
      final several = draft.payer == null;
      final missing = draft.payersMissing;
      String money(int v) => context.money.format(v, draft.currency);
      return PopScope(
        // A number that cannot be read must not disappear unnoticed.
        canPop: draft.isReadable,
        child: Scaffold(
          appBar: AppBar(title: Text(draft.isRefund ? l.whoGot : l.whoPaid)),
          body: ListView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.only(bottom: 24),
            children: [
              for (final m in draft.people)
                if (several)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 6,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            m.id == draft.group.me ? l.you : m.name,
                            style: context.text.titleMedium,
                          ),
                        ),
                        if (missing > 0)
                          TextButton(
                            onPressed:
                                () => draft.setPayerAmount(
                                  m.id,
                                  (draft.payers[m.id] ?? 0) + missing,
                                ),
                            child: Text(l.theRest),
                          ),
                        const SizedBox(width: 4),
                        ValueField(
                          key: ValueKey(m.id),
                          value: draft.payers[m.id] ?? 0,
                          currency: draft.currency,
                          suffix: Currency.of(draft.currency).symbol,
                          label: l.valueFor(
                            payerNameFor(context, draft.group, m.id),
                          ),
                          onChanged: (v) => draft.setPayerAmount(m.id, v),
                        ),
                      ],
                    ),
                  )
                else
                  ListTile(
                    title: Text(m.id == draft.group.me ? l.you : m.name),
                    selected: draft.payer == m.id,
                    trailing:
                        draft.payer == m.id ? const Icon(Icons.check) : null,
                    onTap: () {
                      draft.setPayer(m.id);
                      Navigator.pop(context);
                    },
                  ),
              if (draft.people.length > 1)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: TextButton(
                      onPressed:
                          several
                              ? () => draft.setPayer(
                                draft.payers.keys.firstOrNull ??
                                    draft.people.first.id,
                              )
                              : draft.setSeveralPayers,
                      child: Text(several ? l.onlyOnePaid : l.severalPaid),
                    ),
                  ),
                ),
            ],
          ),
          bottomNavigationBar:
              several
                  ? Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (missing != 0)
                        Marked(
                          missing > 0
                              ? l.stillMissing(money(missing))
                              : l.tooMuch(money(-missing)),
                        ),
                      BottomAction(
                        label: l.done,
                        onPressed:
                            draft.isReadable
                                ? () => Navigator.pop(context)
                                : null,
                      ),
                    ],
                  )
                  : null,
        ),
      );
    },
  );
}
