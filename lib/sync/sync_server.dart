import '../domain/models.dart';

/// A local change on its way to the server. [opId] stays the same however often
/// the operation is repeated, so the server applies it once.
class PushOp {
  const PushOp({
    required this.opId,
    required this.type,
    required this.id,
    required this.baseVersion,
    required this.payload,
    required this.deleted,
  });

  final String opId;
  final String type;
  final String id;

  /// Version this change was made on; 0 for a new entry.
  final int baseVersion;
  final Json payload;
  final bool deleted;
}

/// A change as the server stored it.
class RemoteChange {
  const RemoteChange({
    required this.seq,
    required this.opId,
    required this.type,
    required this.id,
    required this.version,
    required this.payload,
    required this.deleted,
    required this.at,
    this.memberId,
  });

  /// Position in the change log of the group.
  final int seq;
  final String opId;
  final String type;
  final String id;
  final int version;
  final Json payload;
  final bool deleted;
  final DateTime at;
  final String? memberId;
}

sealed class PushResult {
  const PushResult(this.opId);

  final String opId;
}

class PushAccepted extends PushResult {
  const PushAccepted(super.opId, this.version);

  final int version;
}

/// Somebody else changed the entry first; nothing was stored.
class PushConflict extends PushResult {
  const PushConflict(super.opId, this.current);

  final RemoteChange current;
}

/// The change is not valid and would never be accepted.
class PushRejected extends PushResult {
  const PushRejected(super.opId, this.reason);

  final String reason;
}

class PullPage {
  const PullPage({
    required this.changes,
    required this.cursor,
    required this.hasMore,
  });

  final List<RemoteChange> changes;
  final int cursor;
  final bool hasMore;
}

/// The person is not (or no longer) a member of the group.
class SyncAccessDenied implements Exception {
  const SyncAccessDenied();
}

/// Temporary problem: no network, timeout, server error. Try again later.
class SyncUnavailable implements Exception {
  const SyncUnavailable(this.message);

  final String message;

  @override
  String toString() => message;
}

/// The session of this device is gone, and with it the access to its groups. A
/// recovery code or a new invitation brings it back.
class SyncSignedOut extends SyncUnavailable {
  const SyncSignedOut() : super(code);

  static const code = 'signed_out';
}

abstract interface class SyncServer {
  /// Makes the group known to the server. Repeating the call is harmless.
  Future<void> createGroup(String groupId, String? myMemberId);

  Future<List<PushResult>> push(String groupId, List<PushOp> ops);

  Future<PullPage> pull(String groupId, int cursor);
}
