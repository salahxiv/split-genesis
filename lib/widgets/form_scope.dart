import 'package:flutter/material.dart';

import '../app/context.dart';

/// Asks before a form closes that holds something not saved yet.
class FormScope extends StatelessWidget {
  const FormScope({
    super.key,
    required this.changed,
    required this.saving,
    required this.child,
  });

  final bool changed;

  /// What is being saved can no longer be changed.
  final bool saving;
  final Widget child;

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !changed && !saving,
    onPopInvokedWithResult: (didPop, _) async {
      if (didPop || saving) return;
      final l = context.l10n;
      final navigator = Navigator.of(context);
      final route = ModalRoute.of(context)!;
      if (await context.confirm(
        title: l.discardTitle,
        body: l.discardBody,
        action: l.discard,
      )) {
        navigator.close(route);
      }
    },
    // The keyboard is another way in.
    child: ExcludeFocus(
      excluding: saving,
      child: AbsorbPointer(absorbing: saving, child: child),
    ),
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
