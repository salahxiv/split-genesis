import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers.dart';
import '../domain/group_data.dart';

/// Pulling down fetches the changes of others. Normally they arrive on their
/// own, but the live connection can be missing without the network being gone.
class PullToSync extends ConsumerWidget {
  const PullToSync({super.key, required this.groups, required this.child});

  final List<GroupData> groups;
  final ScrollView child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shared = [
      for (final g in groups)
        if (g.isShared) g.id,
    ];
    return RefreshIndicator(
      notificationPredicate:
          (n) => shared.isNotEmpty && defaultScrollNotificationPredicate(n),
      onRefresh: () async {
        // Failures are stored with the group and shown there.
        for (final id in shared) {
          await ref.read(syncRunnerProvider)?.sync(id);
        }
      },
      child: child,
    );
  }
}
