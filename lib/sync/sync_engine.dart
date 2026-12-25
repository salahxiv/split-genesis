import 'dart:async';

import '../data/store.dart';
import 'sync_server.dart';

/// Brings one group in line with the server: send own changes, then fetch
/// foreign ones. Safe to interrupt at any point.
class SyncEngine {
  SyncEngine(this.store, this.server);

  final Store store;
  final SyncServer server;
  final _running = <String, Future<void>>{};
  final _again = <String>{};

  /// Runs at most once per group at a time. A call during a run makes that run
  /// start over, so no change is missed.
  Future<void> sync(String groupId) {
    final running = _running[groupId];
    if (running != null) {
      _again.add(groupId);
      return running;
    }
    final run = _loop(groupId).whenComplete(() {
      _running.remove(groupId);
      _again.remove(groupId);
    });
    return _running[groupId] = run;
  }

  Future<void> _loop(String groupId) async {
    do {
      _again.remove(groupId);
      await _once(groupId);
    } while (_again.contains(groupId));
  }

  Future<void> _once(String groupId) async {
    final group = await _shared(groupId);
    if (group == null) return;
    try {
      // The cursor is 0 until the first pull succeeded.
      if (group.cursor == 0) {
        await server.createGroup(groupId, group.myMemberId);
      }
      // Fetching can produce merged entries that have to be sent again. Two
      // devices editing at the same moment settle after a few rounds; the
      // limit only guards against an endless loop.
      for (var round = 0; round < 10; round++) {
        final sent = await _push(groupId);
        final fetched = await _pull(groupId);
        if (!sent && !fetched) break;
      }
      await _finish(groupId, GroupSyncState.on, synced: true);
    } on SyncAccessDenied {
      await _finish(groupId, GroupSyncState.removed);
    } on SyncUnavailable catch (e) {
      await _finish(groupId, GroupSyncState.on, error: e.message);
      rethrow;
    }
  }

  /// The person may have switched the group off while the answer was on its
  /// way. That decision stays.
  Future<void> _finish(
    String groupId,
    GroupSyncState state, {
    String? error,
    bool synced = false,
  }) => store.setSyncState(
    groupId,
    state,
    onlyFrom: GroupSyncState.on,
    error: error,
    synced: synced,
  );

  Future<GroupRow?> _shared(String groupId) async {
    final group = await store.group(groupId);
    return group?.syncState == GroupSyncState.on ? group : null;
  }

  Future<bool> _push(String groupId) async {
    var sent = false;
    while (true) {
      if (await _shared(groupId) == null) return false;
      final ops = await store.takeOutbox(groupId);
      if (ops.isEmpty) return sent;
      final results = await server.push(groupId, ops);
      final asked = {for (final o in ops) o.opId};
      final answered = {for (final r in results) r.opId};
      if (results.length != ops.length || !answered.containsAll(asked)) {
        throw const SyncUnavailable('incomplete answer from the server');
      }
      await store.applyPushResults(groupId, ops, results);
      sent = true;
    }
  }

  Future<bool> _pull(String groupId) async {
    var fetched = false;
    while (true) {
      final group = await _shared(groupId);
      if (group == null) return false;
      final page = await server.pull(groupId, group.cursor);
      await store.applyPull(groupId, page);
      if (page.changes.isNotEmpty) fetched = true;
      if (!page.hasMore) return fetched;
    }
  }
}
