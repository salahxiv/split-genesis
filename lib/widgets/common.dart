import 'dart:async';

import 'package:flutter/material.dart';

import '../app/context.dart';
import 'one_at_a_time.dart';

/// The big sentence at the top of a screen.
class Lead extends StatelessWidget {
  const Lead(this.text, {super.key, this.color, this.sub});

  final String text;
  final Color? color;
  final String? sub;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(
            text,
            style: context.text.headlineMedium?.copyWith(color: color),
            // Large already. Any larger and words would not fit on a line.
            textScaler: MediaQuery.textScalerOf(
              context,
            ).clamp(maxScaleFactor: 1.6),
          ),
        ),
        if (sub case final sub?)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              sub,
              style: context.text.bodyMedium?.copyWith(
                color: context.colors.soft,
              ),
            ),
          ),
      ],
    ),
  );
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 24, 20, 4),
    child: Semantics(
      header: true,
      child: Text(text, style: context.text.titleSmall),
    ),
  );
}

/// Highlighted text: somebody has to look at this. Used for nothing else.
class Marked extends StatelessWidget {
  const Marked(this.text, {super.key, this.actions = const []});

  final String text;
  final List<(String, FutureOr<void> Function())> actions;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    margin: const EdgeInsets.fromLTRB(20, 8, 20, 4),
    padding: EdgeInsets.fromLTRB(14, 12, 14, actions.isEmpty ? 12 : 2),
    decoration: BoxDecoration(
      color: context.colors.mark,
      borderRadius: BorderRadius.circular(6),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          text,
          style: context.text.bodyMedium?.copyWith(
            color: context.colors.onMark,
          ),
        ),
        if (actions.isNotEmpty)
          OneAtATime(
            builder:
                (context, run) => Wrap(
                  spacing: 18,
                  children: [
                    for (final (label, onTap) in actions)
                      TextButton(
                        onPressed: () => run(onTap),
                        style: TextButton.styleFrom(
                          foregroundColor: context.colors.onMark,
                          padding: EdgeInsets.zero,
                          textStyle: context.text.labelLarge?.copyWith(
                            decoration: TextDecoration.underline,
                          ),
                        ),
                        child: Text(label),
                      ),
                  ],
                ),
          ),
      ],
    ),
  );
}

/// A few highlighted words inside a row.
class Highlight extends StatelessWidget {
  const Highlight(String this.text, {super.key});
  const Highlight.needsYou({super.key}) : text = null;

  final String? text;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(top: 4),
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
    color: context.colors.mark,
    child: Text(
      text ?? context.l10n.needsYou,
      style: context.text.labelMedium?.copyWith(color: context.colors.onMark),
    ),
  );
}

/// The one main action of a screen, always in reach of the thumb.
class BottomAction extends StatelessWidget {
  const BottomAction({
    super.key,
    required this.label,
    required this.onPressed,
    this.busy = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    // Not every keyboard has a key that closes it, so the button must not be
    // behind it. Only on a phone on its side there is no space for both.
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    final fits = MediaQuery.sizeOf(context).height - keyboard > 300;
    return Padding(
      padding: EdgeInsets.only(bottom: fits ? keyboard : 0),
      child: SafeArea(
        minimum: const EdgeInsets.fromLTRB(20, 8, 20, 16),
        child: FilledButton(
          onPressed: busy ? null : onPressed,
          child:
              busy
                  ? const SizedBox.square(
                    dimension: 22,
                    child: CircularProgressIndicator(strokeWidth: 2.5),
                  )
                  : Text(
                    label,
                    textAlign: TextAlign.center,
                    textScaler: MediaQuery.textScalerOf(
                      context,
                    ).clamp(maxScaleFactor: 2),
                  ),
        ),
      ),
    );
  }
}

/// A line with a title on the left and an amount on the right. With large text
/// the amount moves below the title.
class AmountRow extends StatelessWidget {
  const AmountRow({
    super.key,
    required this.title,
    required this.amount,
    this.subtitle,
    this.amountNote,
    this.amountColor,
    this.leading,
    this.badge,
    this.onTap,
    this.divider = true,
    this.padding = const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
  });

  final String title;
  final String amount;
  final String? subtitle;
  final String? amountNote;
  final Color? amountColor;
  final Widget? leading;
  final Widget? badge;
  final VoidCallback? onTap;
  final bool divider;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final large = context.largeText;
    final left = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(title, style: context.text.titleMedium),
        if (subtitle != null) Text(subtitle!, style: context.text.bodySmall),
        if (badge != null) badge!,
      ],
    );
    final right = Column(
      crossAxisAlignment:
          large ? CrossAxisAlignment.start : CrossAxisAlignment.end,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          amount,
          style: context.text.titleMedium?.copyWith(color: amountColor),
        ),
        if (amountNote != null)
          Text(amountNote!, style: context.text.bodySmall),
      ],
    );
    return MergeSemantics(
      child: InkWell(
        onTap: onTap,
        child: Container(
          decoration:
              divider
                  ? BoxDecoration(
                    border: Border(
                      bottom: BorderSide(color: context.colors.line),
                    ),
                  )
                  : null,
          constraints: const BoxConstraints(minHeight: 56),
          padding: padding,
          child: Row(
            children: [
              if (leading != null) ...[leading!, const SizedBox(width: 14)],
              Expanded(
                child:
                    large
                        ? Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [left, const SizedBox(height: 4), right],
                        )
                        : Row(
                          children: [
                            Expanded(child: left),
                            const SizedBox(width: 12),
                            right,
                          ],
                        ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A row with one thing to do. With large text it moves below the title.
class ActionRow extends StatelessWidget {
  const ActionRow({
    super.key,
    required this.title,
    required this.subtitle,
    required this.action,
    required this.onAction,
  });

  final String title;
  final String subtitle;
  final String action;

  /// Without it there is only the text.
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final button =
        onAction == null
            ? null
            : TextButton(onPressed: onAction, child: Text(action));
    if (!context.largeText || button == null) {
      return ListTile(
        title: Text(title),
        subtitle: Text(subtitle),
        trailing: button,
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ListTile(title: Text(title), subtitle: Text(subtitle)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: button,
        ),
      ],
    );
  }
}

/// A sheet of paper with a torn lower edge, like the end of a receipt.
class TornEdge extends StatelessWidget {
  const TornEdge({super.key});

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CustomPaint(
      size: const Size(double.infinity, 9),
      painter: _TornPainter(context.colors.sheet),
    ),
  );
}

class _TornPainter extends CustomPainter {
  const _TornPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final teeth = (size.width / 16).round().clamp(1, 200);
    final step = size.width / teeth;
    final path = Path()..moveTo(0, -1);
    for (var i = 0; i < teeth; i++) {
      path
        ..lineTo(i * step, 0)
        ..lineTo((i + 0.5) * step, size.height);
    }
    path
      ..lineTo(size.width, 0)
      ..lineTo(size.width, -1)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_TornPainter old) => old.color != color;
}

/// Shown instead of content that could not be loaded.
class LoadError extends StatelessWidget {
  const LoadError({super.key, required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
    child: Marked(
      context.l10n.loadError,
      actions: [(context.l10n.tryAgain, onRetry)],
    ),
  );
}

/// One of several to choose from. The chosen one shows a check mark in place of
/// its symbol: drawn on top of it, nobody could make it out.
class IconChip extends StatelessWidget {
  const IconChip({
    super.key,
    required this.icon,
    required this.label,
    required this.selected,
    required this.onSelected,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onSelected;

  @override
  Widget build(BuildContext context) => ChoiceChip(
    avatar: Icon(
      selected ? Icons.check : icon,
      size: 18,
      color: context.colors.pen,
    ),
    showCheckmark: false,
    label: Text(label),
    selected: selected,
    onSelected: (_) => onSelected(),
  );
}
