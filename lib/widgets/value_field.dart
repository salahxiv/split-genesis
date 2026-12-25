import 'package:flutter/material.dart';

import '../app/context.dart';

/// A small field for an amount or a percentage at the end of a row.
class ValueField extends StatefulWidget {
  const ValueField({
    super.key,
    required this.value,
    required this.currency,
    required this.label,
    required this.onChanged,
    this.suffix,
  });

  /// Minor units of [currency].
  final int value;

  /// Decides how many digits may follow the decimal sign.
  final String currency;

  /// Read out by screen readers.
  final String label;
  final String? suffix;

  /// Null while the text is not a number.
  final ValueChanged<int?> onChanged;

  @override
  State<ValueField> createState() => _ValueFieldState();
}

class _ValueFieldState extends State<ValueField>
    with AutomaticKeepAliveClientMixin {
  final _text = TextEditingController();
  late int _shown = widget.value;
  var _invalid = false;

  /// In a long list the field would be built anew after scrolling, and what is
  /// wrong with it would be gone.
  @override
  bool get wantKeepAlive => _invalid;

  String _format(int v) =>
      v == 0 ? '' : context.money.plain(v, widget.currency);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_text.text.isEmpty) _text.text = _format(widget.value);
  }

  @override
  void didUpdateWidget(ValueField old) {
    super.didUpdateWidget(old);
    // Changed from outside, for example by "the rest".
    if (widget.value != _shown) {
      _shown = widget.value;
      _invalid = false;
      _text.text = _format(widget.value);
      updateKeepAlive();
    }
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _read(String text) {
    final value =
        text.trim().isEmpty ? 0 : context.money.parse(text, widget.currency);
    setState(() => _invalid = value == null);
    updateKeepAlive();
    if (value != null) _shown = value;
    widget.onChanged(value);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return SizedBox(
      width: MediaQuery.textScalerOf(
        context,
      ).scale(132).clamp(132, MediaQuery.sizeOf(context).width / 2),
      child: Semantics(
        label: widget.label,
        child: TextField(
          controller: _text,
          textAlign: TextAlign.end,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
            hintText: context.money.plain(0, widget.currency),
            suffixText: widget.suffix,
            errorText: _invalid ? context.l10n.notANumber : null,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 12,
            ),
          ),
          onTap:
              () =>
                  _text.selection = TextSelection(
                    baseOffset: 0,
                    extentOffset: _text.text.length,
                  ),
          onChanged: _read,
        ),
      ),
    );
  }
}
