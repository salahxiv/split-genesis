import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/context.dart';
import '../app/providers.dart';
import '../domain/group_data.dart';
import 'common.dart';

/// Builds a screen from the current state of a group. While something new is
/// being calculated the old state stays visible, but not if that failed: what
/// has just been paid would still be there to be paid.
class WithGroup extends ConsumerWidget {
  const WithGroup({super.key, required this.id, required this.builder});

  final String id;
  final Widget Function(BuildContext context, GroupData group) builder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final group = ref.watch(groupProvider(id));
    if (!group.hasError) {
      if (group.valueOrNull case final data?) return builder(context, data);
    }
    return Scaffold(
      appBar: AppBar(),
      body:
          group.hasError
              ? LoadError(onRetry: () => ref.invalidate(groupProvider(id)))
              : group.isLoading
              ? null
              : Lead(context.l10n.groupGone),
    );
  }
}
