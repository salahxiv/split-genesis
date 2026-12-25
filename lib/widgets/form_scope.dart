import 'package:flutter/material.dart';

import '../app/context.dart';

/// Asks before a form closes that holds something not saved yet.
class FormScope extends StatelessWidget {
  const FormScope({super.key, required this.changed, required this.child});

  final bool changed;
  final Widget child;

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !changed,
    onPopInvokedWithResult: (didPop, _) async {
      if (didPop) return;
      final l = context.l10n;
      final navigator = Navigator.of(context);
      if (await context.confirm(
        title: l.discardTitle,
        body: l.discardBody,
        action: l.discard,
      )) {
        navigator.pop();
      }
    },
    child: child,
  );
}

/// Closes the form it belongs to, see [FormScope].
class CloseFormButton extends StatelessWidget {
  const CloseFormButton({super.key});

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: context.l10n.close,
    icon: const Icon(Icons.close),
    onPressed: () => Navigator.maybePop(context),
  );
}
