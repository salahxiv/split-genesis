import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/legacy_import.dart';
import '../data/rates.dart';
import '../data/store.dart';
import '../domain/group_data.dart';
import '../features/sharing/sharing.dart';
import '../sync/cloud.dart';
import '../sync/sync_runner.dart';
import 'settings.dart';

/// Set in main.dart.
final storeProvider = Provider<Store>((_) => throw UnimplementedError());

/// Null when the app was built without a server. Everything except sharing
/// works then, too.
final cloudProvider = Provider<Cloud?>((_) => null);
final syncRunnerProvider = Provider<SyncRunner?>((_) => null);

final sharingProvider = Provider<Sharing?>((ref) {
  final cloud = ref.watch(cloudProvider);
  final runner = ref.watch(syncRunnerProvider);
  if (cloud == null || runner == null) return null;
  return Sharing(ref.watch(storeProvider), cloud, runner);
});

final ratesProvider = Provider<Rates>(
  (ref) => Rates(ref.watch(storeProvider).db),
);

/// One group with balances, recalculated whenever something in it changes.
/// Null once the group is no longer on this device.
final groupProvider = FutureProvider.family<GroupData?, String>((
  ref,
  groupId,
) async {
  final store = ref.watch(storeProvider);
  final changes = store.changes
      .where((id) => id == groupId)
      .listen((_) => ref.invalidateSelf());
  ref.onDispose(changes.cancel);
  final row = await store.group(groupId);
  if (row == null) return null;
  return GroupData.build(
    row,
    await store.entries(groupId, includeDeleted: true),
    await store.conflicts(groupId),
  );
});

final _groupIdsProvider = FutureProvider<List<String>>((ref) async {
  final store = ref.watch(storeProvider);
  final changes = store.changes.listen((_) => ref.invalidateSelf());
  ref.onDispose(changes.cancel);
  return [for (final g in await store.groups()) g.id];
});

/// All groups, the one with the latest entry first.
final groupsProvider = FutureProvider<List<GroupData>>((ref) async {
  final ids = await ref.watch(_groupIdsProvider.future);
  final groups =
      [
        for (final id in ids) await ref.watch(groupProvider(id).future),
      ].nonNulls.toList();
  DateTime latest(GroupData g) => g.timeline.fold(
    g.row.createdAt,
    (a, i) => i.entry.createdAt.isAfter(a) ? i.entry.createdAt : a,
  );
  final order = {for (final g in groups) g.id: latest(g)};
  return groups..sort((a, b) => order[b.id]!.compareTo(order[a.id]!));
});

/// Groups that are being transferred right now.
final syncActivityProvider = StreamProvider<Set<String>>(
  (ref) => ref.watch(syncRunnerProvider)?.activity ?? const Stream.empty(),
);

/// Open invitations and devices of a shared group, straight from the server.
final invitesProvider = FutureProvider.autoDispose.family<List<Invite>, String>(
  (ref, id) async => await ref.watch(cloudProvider)?.invites(id) ?? const [],
);
final accessProvider = FutureProvider.autoDispose.family<List<Access>, String>((
  ref,
  id,
) async {
  // A group that is only on this phone is nobody else's business.
  final group = await ref.watch(storeProvider).group(id);
  if (group?.syncState != GroupSyncState.on) return const [];
  return await ref.watch(cloudProvider)?.access(id) ?? const [];
});

/// Whether the data of the old app version could not be taken over. It is
/// still in its own file and can be tried again.
final importFailedProvider = NotifierProvider<ImportNotifier, bool>(
  ImportNotifier.new,
);

class ImportNotifier extends Notifier<bool> {
  @override
  bool build() => false;

  /// Returns what was taken over, null if there was nothing to do.
  Future<ImportReport?> retry() async {
    try {
      final report = await LegacyImport(
        ref.read(storeProvider),
      ).run(myName: ref.read(settingsProvider).name);
      state = false;
      return report;
    } catch (error, stack) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stack,
          library: 'import of old data',
        ),
      );
      state = true;
      return null;
    }
  }
}
