import 'package:split_genesis/domain/models.dart';
import 'package:split_genesis/sync/merge.dart';
import 'package:split_genesis/sync/sync_server.dart';

/// What the sync scenarios need from a server, real or not.
abstract interface class TestServer {
  Future<SyncServer> connect(String memberId);
  Future<void> addAccess(String groupId, String memberId);
  Future<void> removeAccess(String groupId, String memberId);

  /// Everything the server stored for the group. Fails for unknown groups.
  Future<List<RemoteChange>> log(String groupId);
}

/// In-memory server with the same rules as the SQL functions `sg_push` and
/// `sg_pull`. The scenarios also run against the real ones, see test/server.
class FakeServer implements TestServer {
  final _groups = <String, _Group>{};

  @override
  Future<SyncServer> connect(String memberId) async => _Client(this, memberId);

  @override
  Future<void> removeAccess(String groupId, String memberId) async =>
      _groups[groupId]!.members.remove(memberId);

  @override
  Future<void> addAccess(String groupId, String memberId) async =>
      _groups[groupId]!.members.add(memberId);

  @override
  Future<List<RemoteChange>> log(String groupId) async => _groups[groupId]!.log;

  /// The server lost everything after change number [seq].
  void restoreBackup(String groupId, int seq) {
    final g = _groups[groupId]!;
    g.log.removeWhere((c) => c.seq > seq);
    g.current
      ..clear()
      ..addAll({for (final c in g.log) '${c.type}/${c.id}': c});
  }
}

class _Group {
  final members = <String>{};
  final log = <RemoteChange>[];
  final current = <String, RemoteChange>{};
}

class _Client implements SyncServer {
  _Client(this.server, this.memberId);

  final FakeServer server;
  final String memberId;

  _Group _group(String id) {
    final g = server._groups[id];
    if (g == null || !g.members.contains(memberId)) {
      throw const SyncAccessDenied();
    }
    return g;
  }

  @override
  Future<void> createGroup(String groupId, String? myMemberId) async {
    final g = server._groups[groupId];
    if (g != null) {
      _group(groupId);
      return;
    }
    server._groups[groupId] = _Group()..members.add(memberId);
  }

  @override
  Future<List<PushResult>> push(String groupId, List<PushOp> ops) async {
    final g = _group(groupId);
    return [for (final op in ops) _apply(g, op)];
  }

  PushResult _apply(_Group g, PushOp op) {
    for (final c in g.log) {
      if (c.opId == op.opId) return PushAccepted(op.opId, c.version);
    }
    final key = '${op.type}/${op.id}';
    final current = g.current[key];
    if (op.baseVersion != (current?.version ?? 0)) {
      // The same content twice is no conflict, for example a recurring
      // expense that two devices created on the same day.
      return PushConflict(op.opId, current!);
    }
    final payload = decodeJson(encodeJson(op.payload));
    if (op.type == EntryType.expense.name && !op.deleted) {
      int sum(Object? m) =>
          (m! as Map).values.fold(0, (a, b) => a + (b as int));
      if (sum(payload['shares']) != payload['amount']) {
        return PushRejected(op.opId, 'invalid_shares');
      }
    }
    final change = RemoteChange(
      seq: g.log.length + 1,
      opId: op.opId,
      type: op.type,
      id: op.id,
      version: op.baseVersion + 1,
      payload: payload,
      deleted: op.deleted,
      at: DateTime.utc(2026, 1, 1).add(Duration(seconds: g.log.length)),
      memberId: memberId,
    );
    assert(current == null || !jsonEquals(change.opId, current.opId));
    g.log.add(change);
    g.current[key] = change;
    return PushAccepted(op.opId, change.version);
  }

  @override
  Future<PullPage> pull(String groupId, int cursor) async {
    final g = _group(groupId);
    const pageSize = 3; // Small, so that paging is exercised.
    final rest = g.log.where((c) => c.seq > cursor).toList();
    final page = rest.take(pageSize).toList();
    return PullPage(
      changes: page,
      cursor: page.isEmpty ? cursor : page.last.seq,
      hasMore: rest.length > page.length,
    );
  }
}

/// Wraps a server and breaks calls the way a mobile network does.
class FlakyServer implements SyncServer {
  FlakyServer(this.inner);

  final SyncServer inner;

  /// The request never arrives.
  bool offline = false;

  /// The server does the work, but the answer to the next push is lost.
  bool loseNextPushAnswer = false;

  /// The next pull fails after the push went through.
  bool failNextPull = false;
  int pushCalls = 0;
  int pullCalls = 0;

  /// Answers the next push with the id of another operation.
  bool mixUpNextPush = false;

  /// Runs while a push is on its way.
  Future<void> Function()? duringPush;

  /// Runs while a pull is on its way.
  Future<void> Function()? duringPull;

  void _check() {
    if (offline) throw const SyncUnavailable('offline');
  }

  @override
  Future<void> createGroup(String groupId, String? myMemberId) async {
    _check();
    return inner.createGroup(groupId, myMemberId);
  }

  @override
  Future<List<PushResult>> push(String groupId, List<PushOp> ops) async {
    _check();
    pushCalls++;
    final results = await inner.push(groupId, ops);
    final hook = duringPush;
    duringPush = null;
    await hook?.call();
    if (mixUpNextPush) {
      mixUpNextPush = false;
      return [for (final _ in results) const PushAccepted('unknown', 2)];
    }
    if (loseNextPushAnswer) {
      loseNextPushAnswer = false;
      throw const SyncUnavailable('connection lost');
    }
    return results;
  }

  @override
  Future<PullPage> pull(String groupId, int cursor) async {
    _check();
    pullCalls++;
    if (failNextPull) {
      failNextPull = false;
      throw const SyncUnavailable('500');
    }
    final page = await inner.pull(groupId, cursor);
    final hook = duringPull;
    duringPull = null;
    await hook?.call();
    return page;
  }
}
