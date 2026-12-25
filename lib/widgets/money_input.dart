import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app/context.dart';
import '../core/money/currency.dart';
import '../core/money/money_format.dart';

/// The typed amount in large digits. What is still missing after the decimal
/// sign is shown in a lighter colour.
class AmountDisplay extends StatelessWidget {
  const AmountDisplay({
    super.key,
    required this.input,
    required this.currency,
    this.onCurrencyTap,
  });

  final AmountInput input;
  final String currency;
  final VoidCallback? onCurrencyTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final money = context.money;
    final style = context.text.displayMedium!;
    final full = money.plain(input.minor, currency);
    final open = input.hasFraction ? input.openDigits : null;
    // Without a decimal sign the whole fraction is still open.
    final tail =
        input.digits == 0
            ? 0
            : open ?? input.digits + money.decimalSeparator.length;
    final cut = full.length - tail;
    return Column(
      children: [
        Semantics(
          liveRegion: true,
          label: money.format(input.minor, currency),
          excludeSemantics: true,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: full.substring(0, cut),
                    style: TextStyle(color: input.isEmpty ? c.line : c.ink),
                  ),
                  if (tail > 0)
                    TextSpan(
                      text: full.substring(cut),
                      style: TextStyle(color: c.line),
                    ),
                ],
              ),
              style: style,
              textScaler: TextScaler.noScaling,
              maxLines: 1,
            ),
          ),
        ),
        TextButton(
          onPressed: onCurrencyTap,
          child: Text(
            currency,
            semanticsLabel: context.l10n.currencyButton(currency),
          ),
        ),
      ],
    );
  }
}

/// A form with the number pad below it. With the largest text, or with the
/// phone on its side, there is no space for both. Then the pad moves into the
/// form, right after the amount.
class NumberPadForm extends StatelessWidget {
  const NumberPadForm({
    super.key,
    required this.amount,
    required this.children,
    required this.pad,
  });

  final Widget amount;
  final List<Widget> children;
  final Widget? pad;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: _build);

  Widget _build(BuildContext context, BoxConstraints space) {
    final inside = context.hugeText || space.maxHeight < NumberPad.height + 160;
    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: amount,
                ),
                if (inside && pad != null) pad!,
                ...children,
              ],
            ),
          ),
        ),
        if (!inside && pad != null) pad!,
      ],
    );
  }
}

/// Number pad with a decimal key in the language of the app.
class NumberPad extends StatelessWidget {
  static const height = 4 * (_Key.height + 2 * _Key.gap);

  const NumberPad({super.key, required this.input, required this.onChanged});

  final AmountInput input;
  final ValueChanged<AmountInput> onChanged;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    void set(AmountInput next) {
      HapticFeedback.selectionClick();
      onChanged(next);
    }

    Widget digit(int n) => _Key(label: '$n', onTap: () => set(input.press(n)));

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        children: [
          for (final row in const [
            [1, 2, 3],
            [4, 5, 6],
            [7, 8, 9],
          ])
            Row(children: [for (final n in row) digit(n)]),
          Row(
            children: [
              _Key(
                label: context.money.decimalSeparator,
                semantics: l.decimalKey,
                onTap: input.digits == 0 ? null : () => set(input.comma()),
              ),
              digit(0),
              _Key(
                icon: Icons.backspace_outlined,
                semantics: l.deleteDigit,
                onTap: () => set(input.backspace()),
                onLongPress: () => set(AmountInput.empty(input.digits)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Key extends StatelessWidget {
  const _Key({
    this.label,
    this.icon,
    this.semantics,
    required this.onTap,
    this.onLongPress,
  });

  final String? label;
  final IconData? icon;
  final String? semantics;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  static const height = 52.0;
  static const gap = 3.0;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Padding(
      padding: const EdgeInsets.all(gap),
      child: Semantics(
        button: true,
        enabled: onTap != null,
        label: semantics ?? label,
        excludeSemantics: true,
        onTap: onTap,
        child: Material(
          color: context.colors.sheet,
          borderRadius: BorderRadius.circular(12),
          child: InkWell(
            onTap: onTap,
            onLongPress: onLongPress,
            borderRadius: BorderRadius.circular(12),
            child: SizedBox(
              height: height,
              child: Center(
                child:
                    icon != null
                        ? Icon(icon, color: context.colors.ink)
                        : Text(
                          label!,
                          textScaler: TextScaler.noScaling,
                          style: context.text.headlineMedium?.copyWith(
                            fontSize: 25,
                            fontWeight: FontWeight.w500,
                            color: onTap == null ? context.colors.line : null,
                          ),
                        ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// Asks for a currency. The most likely ones come first.
Future<String?> pickCurrency(
  BuildContext context, {
  required String selected,
  List<String> first = const [],
}) => showModalBottomSheet<String>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  builder: (_) => _CurrencyPicker(selected: selected, first: first),
);

class _CurrencyPicker extends StatefulWidget {
  const _CurrencyPicker({required this.selected, required this.first});

  final String selected;
  final List<String> first;

  @override
  State<_CurrencyPicker> createState() => _CurrencyPickerState();
}

class _CurrencyPickerState extends State<_CurrencyPicker> {
  var _query = '';

  @override
  Widget build(BuildContext context) {
    final q = _query.trim().toUpperCase();
    final codes = {
      ...widget.first,
      widget.selected,
      for (final c in Currency.all) c.code,
    }.where(
      (c) => q.isEmpty || c.contains(q) || Currency.of(c).symbol.contains(q),
    );
    return FractionallySizedBox(
      heightFactor: 0.8,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: TextField(
              decoration: InputDecoration(
                hintText: context.l10n.searchCurrency,
                prefixIcon: const Icon(Icons.search),
              ),
              textCapitalization: TextCapitalization.characters,
              autocorrect: false,
              onChanged: (v) => setState(() => _query = v),
            ),
          ),
          Expanded(
            child: ListView(
              children: [
                for (final code in codes)
                  ListTile(
                    title: Text(code),
                    subtitle:
                        Currency.of(code).symbol == code
                            ? null
                            : Text(Currency.of(code).symbol),
                    selected: code == widget.selected,
                    trailing:
                        code == widget.selected
                            ? const Icon(Icons.check)
                            : null,
                    onTap: () => Navigator.pop(context, code),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
