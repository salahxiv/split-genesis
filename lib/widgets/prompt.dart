import 'package:flutter/material.dart';

import '../app/context.dart';

/// Asks for one line of text. Returns null if cancelled.
Future<String?> promptText(
  BuildContext context, {
  required String title,
  String initial = '',
  String? hint,
  String? prefix,
  String? suffix,
  String? help,
  String? action,
  int maxLength = 100,
  int maxLines = 1,
  TextInputType? keyboard,
  TextCapitalization capitalization = TextCapitalization.sentences,

  /// Returns a message if the text cannot be used.
  String? Function(String text)? check,
}) => showDialog<String>(
  context: context,
  builder:
      (_) => _Prompt(
        title: title,
        initial: initial,
        decoration: InputDecoration(
          hintText: hint,
          prefixText: prefix,
          suffixText: suffix,
          helperText: help,
          helperMaxLines: 4,
          counterText: '',
        ),
        action: action,
        maxLength: maxLength,
        maxLines: maxLines,
        keyboard: keyboard,
        capitalization: capitalization,
        check: check,
      ),
);

class _Prompt extends StatefulWidget {
  const _Prompt({
    required this.title,
    required this.initial,
    required this.decoration,
    required this.action,
    required this.maxLength,
    required this.maxLines,
    required this.keyboard,
    required this.capitalization,
    required this.check,
  });

  final String title;
  final String initial;
  final InputDecoration decoration;
  final String? action;
  final int maxLength;
  final int maxLines;
  final TextInputType? keyboard;
  final TextCapitalization capitalization;
  final String? Function(String text)? check;

  @override
  State<_Prompt> createState() => _PromptState();
}

class _PromptState extends State<_Prompt> {
  late final _text = TextEditingController(text: widget.initial);
  String? _error;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _done() {
    final text = _text.text.trim();
    final error = widget.check?.call(text);
    if (error != null) {
      setState(() => _error = error);
    } else {
      Navigator.pop(context, text);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: Text(widget.title),
    content: TextField(
      controller: _text,
      autofocus: true,
      maxLength: widget.maxLength,
      maxLines: widget.maxLines,
      keyboardType: widget.keyboard,
      textCapitalization: widget.capitalization,
      decoration: widget.decoration.copyWith(
        errorText: _error,
        errorMaxLines: 3,
      ),
      onSubmitted: widget.maxLines == 1 ? (_) => _done() : null,
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text(context.l10n.cancel),
      ),
      TextButton(
        onPressed: _done,
        child: Text(widget.action ?? context.l10n.save),
      ),
    ],
  );
}
