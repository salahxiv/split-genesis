import 'dart:async';
import 'dart:math';

import '../data/store.dart';
import 'sync_engine.dart';
import 'sync_server.dart';

/// Decides when to synchronise: shortly after a change, when the network comes
/// back, when the app is opened and when the server reports news. After a
/// failure it waits longer each time.
class SyncRunner {
  SyncRunner(
    this.store,
    SyncServer server, {
    this.delay = const Duration(milliseconds: 800),
    this.firstRetry = const Duration(seconds: 5),
    this.maxRetry = const Duration(minutes: 5),
  }) : engine = SyncEngine(store, server);

  final Store store;
  final SyncEngine engine;

  /// Collects quick successive changes into one transfer.
  final Duration delay;
  final Duration firstRetry;
  final Duration maxRetry;

  final _timers = <String, Timer>{};
  final _failures = <String, int>{};
  final _active = <String>{};
  final _activity = StreamController<Set<String>>.broadcast();
  final _subscriptions = <StreamSubscription<void>>[];
  var _stopped = false;

  /// Groups that are being transferred right now.
  Stream<Set<String>> get activity => _activity.stream;

  /// [remoteChanges] carries group ids, [online] fires when a network is there.
  void start({Stream<String>? remoteChanges, Stream<void>? online}) {
    _subscriptions
      ..add(store.changes.listen(_onLocalChange))
      ..addAll([
        if (remoteChanges != null)
          remoteChanges.listen((id) => unawaited(sync(id)), onError: (_) {}),
        if (online != null) online.listen((_) => unawaited(syncAll())),
      ]);
    unawaited(syncAll());
  }

  Future<void> stop() async {
    _stopped = true;
    for (final t in _timers.values) {
      t.cancel();
    }
    _timers.clear();
    for (final s in _subscriptions) {
      await s.cancel();
    }
    await _activity.close();
  }

  Future<void> _onLocalChange(String groupId) async {
    // The sync itself changes the store, too. Only unsent entries count, and
    // groups that were just joined and are still empty.
    if (_active.contains(groupId) || _timers.containsKey(groupId)) return;
    final group = await store.group(groupId);
    if (group?.syncState != GroupSyncState.on) return;
    if (group!.lastSyncedAt != null && await store.pendingCount(groupId) == 0) {
      return;
    }
    _schedule(groupId, delay);
  }

  void _schedule(String groupId, Duration wait) {
    if (_stopped) return;
    _timers.remove(groupId)?.cancel();
    _timers[groupId] = Timer(wait, () {
      _timers.remove(groupId);
      unawaited(sync(groupId));
    });
  }

  Future<void> syncAll() async {
    for (final g in await store.groups()) {
      if (g.syncState == GroupSyncState.on) await sync(g.id);
    }
  }

  /// Never throws. A failure is stored with the group and repeated later.
  Future<void> sync(String groupId) async {
    if (_stopped) return;
    _timers.remove(groupId)?.cancel();
    _setActive(groupId, true);
    try {
      await engine.sync(groupId);
      _failures.remove(groupId);
    } on SyncUnavailable {
      final n = _failures[groupId] = (_failures[groupId] ?? 0) + 1;
      final wait = firstRetry * pow(2, min(n - 1, 10)).toInt();
      _schedule(groupId, wait < maxRetry ? wait : maxRetry);
    } finally {
      _setActive(groupId, false);
    }
    // Something may have been entered while the last answer was on its way.
    if (!_failures.containsKey(groupId)) await _onLocalChange(groupId);
  }

  void _setActive(String groupId, bool active) {
    active ? _active.add(groupId) : _active.remove(groupId);
    if (!_activity.isClosed) _activity.add(Set.of(_active));
  }
}
