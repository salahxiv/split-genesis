import 'dart:async';

import 'package:flutter/material.dart';

/// Runs one action at a time. When an entry is done, the next one moves up
/// under the finger, and a double tap must not decide that one as well. So
/// everything inside stays locked until the action has finished and a moment
/// has passed.
class OneAtATime extends StatefulWidget {
  const OneAtATime({super.key, required this.builder});

  final Widget Function(
    BuildContext context,
    void Function(FutureOr<void> Function() action) run,
  )
  builder;

  @override
  State<OneAtATime> createState() => _OneAtATimeState();
}

class _OneAtATimeState extends State<OneAtATime>
    with SingleTickerProviderStateMixin {
  late final AnimationController _moment;
  var _busy = false;

  @override
  void initState() {
    super.initState();
    _moment = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
      animationBehavior: AnimationBehavior.preserve,
    );
  }

  Future<void> _run(FutureOr<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
      if (mounted) await _moment.forward(from: 0);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    _moment.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      AbsorbPointer(absorbing: _busy, child: widget.builder(context, _run));
}
