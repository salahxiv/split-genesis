import 'package:split_genesis/data/store.dart';
import 'package:split_genesis/sync/cloud.dart';
import 'package:split_genesis/sync/sync_server.dart';

import '../sync/fake_server.dart';

/// The server for the screens: groups in memory, one open invitation, and a
/// list of devices that a test can fill.
class FakeCloud implements Cloud {
  FakeCloud(this._net, this._server, this._me);

  static Future<FakeCloud> connect(FakeServer server, String me) async =>
      FakeCloud(server, await server.connect(me), me);

  final FakeServer _net;
  final SyncServer _server;
  final String _me;
  final calls = <String>[];
  var devices = <Access>[];

  /// What the code `ABCD-EFGH-JKMN` opens.
  String? invitedTo;

  /// Names behind other codes, for the preview only.
  final otherInvites = <String, String>{};

  /// Holds back the answer to a preview until the test lets it go.
  Future<void> Function(String code)? duringPreview;

  /// What happens while the server is told that this person leaves.
  Future<void> Function()? duringLeave;

  /// What happens while the server lets somebody in.
  Future<void> Function()? duringJoin;

  /// Every call fails like without a network, or like without a session.
  SyncUnavailable? problem;

  Future<T> _answer<T>(String call, T value) async {
    calls.add(call);
    if (problem case final p?) throw p;
    return value;
  }

  static Access device(
    String id,
    String? memberId, {
    String? person,
    String? invitedBy,
    bool isOwner = false,
    bool isMe = false,
  }) => Access(
    id: id,
    memberId: memberId,
    person: person ?? id,
    invitedBy: invitedBy,
    isOwner: isOwner,
    isMe: isMe,
    joinedAt: DateTime.utc(2026, 12, 20),
  );

  Invite _invite(String? code) => Invite(
    id: 'invite',
    code: code,
    expiresAt: DateTime.utc(2027, 1, 1, 12),
    maxUses: 20,
    uses: 1,
  );

  @override
  bool isSignedIn = true;

  @override
  Future<void> createGroup(String groupId, String? myMemberId) => _answer(
    'createGroup',
    null,
  ).then((_) => _server.createGroup(groupId, myMemberId));

  @override
  Future<List<PushResult>> push(String groupId, List<PushOp> ops) =>
      _answer('push', null).then((_) => _server.push(groupId, ops));

  @override
  Future<PullPage> pull(String groupId, int cursor) =>
      _answer('pull', null).then((_) => _server.pull(groupId, cursor));

  @override
  Future<Invite> createInvite(String groupId, {int days = 7}) =>
      _answer('createInvite', _invite('ABCDEFGHJKMN'));

  @override
  Future<List<Invite>> invites(String groupId) =>
      _answer('invites', [_invite(null)]);

  @override
  Future<void> revokeInvite(String groupId, String inviteId) =>
      _answer('revokeInvite', null);

  @override
  Future<InvitePreview> previewInvite(String code) async {
    await duringPreview?.call(code);
    final name =
        code == 'ABCDEFGHJKMN' && invitedTo != null
            ? 'Rom 2026'
            : otherInvites[code];
    return _answer(
      'previewInvite',
      name == null
          ? const InvitePreview(CodeStatus.expired)
          : InvitePreview(CodeStatus.ok, groupName: name, memberCount: 3),
    );
  }

  @override
  Future<(CodeStatus, String?)> redeemInvite(String code) async {
    await _answer('redeemInvite $code', null);
    final id = code == 'ABCDEFGHJKMN' ? invitedTo : null;
    await duringJoin?.call();
    if (id == null) return (CodeStatus.invalid, null);
    await _net.addAccess(id, _me);
    return (CodeStatus.ok, id);
  }

  @override
  Future<Map<String, String?>> myGroups() => _answer('myGroups', {});

  @override
  Future<void> setMyMember(String groupId, String memberId) =>
      _answer('setMyMember $memberId', null);

  @override
  Future<List<Access>> access(String groupId) => _answer('access', devices);

  @override
  Future<void> removeAccess(
    String groupId,
    String accessId, {
    bool withInvited = false,
  }) => _answer('removeAccess $accessId $withInvited', null);

  @override
  Future<void> leaveGroup(String groupId) async {
    await _answer('leaveGroup', null);
    await _net.removeAccess(groupId, _me);
    await duringLeave?.call();
  }

  @override
  Future<String> createRecoveryCode() =>
      _answer('createRecoveryCode', 'ABCDEFGHJKMNPQRSTVWX');

  @override
  Future<CodeStatus> redeemRecoveryCode(String code) =>
      _answer('redeemRecoveryCode', CodeStatus.ok);

  @override
  Future<void> deleteAccount() => _answer('deleteAccount', null);

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('$_me: ${invocation.memberName}');
}

/// Marks a group as shared without waiting for a transfer.
Future<void> share(Store store, String groupId) =>
    store.setSyncState(groupId, GroupSyncState.on, synced: true);
