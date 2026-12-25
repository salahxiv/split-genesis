import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/models.dart';
import 'sync_server.dart';

/// What an invitation code or recovery code is good for right now.
enum CodeStatus { ok, invalid, expired, revoked, usedUp, full, throttled }

class InvitePreview {
  const InvitePreview(this.status, {this.groupName, this.memberCount});

  final CodeStatus status;
  final String? groupName;
  final int? memberCount;
}

class Invite {
  const Invite({
    required this.id,
    required this.expiresAt,
    required this.maxUses,
    this.uses = 0,
    this.code,
  });

  final String id;
  final DateTime expiresAt;
  final int maxUses;
  final int uses;

  /// Only known right after creating it. The server keeps a hash.
  final String? code;
}

/// A device that can read and write a group.
class Access {
  const Access({
    required this.id,
    required this.isOwner,
    required this.isMe,
    required this.joinedAt,
    required this.person,
    this.invitedBy,
    this.memberId,
  });

  final String id;

  /// Who they say they are. Anybody can choose any name.
  final String? memberId;
  final bool isOwner;
  final bool isMe;
  final DateTime joinedAt;

  /// The same for all devices of one person, as far as the server knows.
  final String person;

  /// The [person] whose invitation was used, null for who created the group.
  final String? invitedBy;
}

/// The server side of shared groups. Nothing here is needed for a group that
/// stays on the device: the anonymous user is created with the first call that
/// needs one.
class Cloud implements SyncServer {
  Cloud(
    this._client, {
    this.timeout = const Duration(seconds: 20),
    this.hasSharedGroups,
  });

  final SupabaseClient _client;
  final Duration timeout;

  /// Whether this device has groups that only its previous user can open. Then a
  /// lost session is not replaced by a new user on the quiet: to the server
  /// that would be a stranger, and every group would look like it was taken
  /// away.
  final Future<bool> Function()? hasSharedGroups;
  Future<void>? _signingIn;

  bool get isSignedIn => _client.auth.currentSession != null;

  Future<void> _signIn({required bool asNewUser}) async {
    if (isSignedIn) return;
    if (!asNewUser && await (hasSharedGroups?.call() ?? Future.value(false))) {
      throw const SyncSignedOut();
    }
    if (isSignedIn) return;
    await (_signingIn ??= _client.auth.signInAnonymously().whenComplete(
      () => _signingIn = null,
    ));
  }

  /// Calls a server function and turns every failure into one of the two
  /// exceptions the app knows. [asNewUser]: works for a lost session, too.
  Future<dynamic> _call(
    String name, [
    Map<String, Object?>? params,
    bool asNewUser = false,
  ]) async {
    try {
      return await _signIn(asNewUser: asNewUser)
          .then((_) => _client.rpc<dynamic>(name, params: params))
          .timeout(timeout);
    } on PostgrestException catch (e) {
      // Only the functions themselves say this. Any other missing permission
      // is a problem of the server or the session, not of the membership, and
      // must not make the app believe that it was removed from the group.
      if (e.message == 'sg_denied') throw const SyncAccessDenied();
      throw SyncUnavailable(e.message);
    } on SyncUnavailable {
      rethrow;
    } catch (e) {
      throw SyncUnavailable('$e');
    }
  }

  // ------------------------------------------------------------------ sync

  @override
  Future<void> createGroup(String groupId, String? myMemberId) => _call(
    'sg_create_group',
    {'p_group_id': groupId, 'p_member_id': myMemberId},
  );

  @override
  Future<List<PushResult>> push(String groupId, List<PushOp> ops) async {
    final answer = await _call('sg_push', {
      'p_group_id': groupId,
      'p_ops': [
        for (final op in ops)
          {
            'op_id': op.opId,
            'type': op.type,
            'id': op.id,
            'base_version': op.baseVersion,
            'payload': op.payload,
            'deleted': op.deleted,
          },
      ],
    });
    return _read(() => [for (final r in answer as List) _result(r as Json)]);
  }

  @override
  Future<PullPage> pull(String groupId, int cursor) async {
    final answer = await _call('sg_pull', {
      'p_group_id': groupId,
      'p_after': cursor,
    });
    return _read(() {
      final page = answer as Json;
      return PullPage(
        changes: [for (final c in page['changes'] as List) _change(c as Json)],
        cursor: page['cursor'] as int,
        hasMore: page['has_more'] as bool,
      );
    });
  }

  /// An answer that does not look as expected counts as a server problem.
  T _read<T>(T Function() read) {
    try {
      return read();
    } on TypeError catch (e) {
      throw SyncUnavailable('unexpected answer: $e');
    } on FormatException catch (e) {
      throw SyncUnavailable('unexpected answer: $e');
    }
  }

  PushResult _result(Json r) {
    final opId = r['op_id'] as String;
    return switch (r['status']) {
      'accepted' => PushAccepted(opId, r['version'] as int),
      'conflict' => PushConflict(opId, _change(r['current'] as Json)),
      'rejected' => PushRejected(opId, r['reason'] as String),
      final other => throw FormatException('unknown status $other'),
    };
  }

  RemoteChange _change(Json c) => RemoteChange(
    seq: c['seq'] as int,
    opId: c['op_id'] as String,
    type: c['type'] as String,
    id: c['id'] as String,
    version: c['version'] as int,
    payload: c['payload'] as Json,
    deleted: c['deleted'] as bool,
    at: DateTime.parse(c['at'] as String),
    memberId: c['member_id'] as String?,
  );

  /// Emits a group id whenever something changed in one of the groups of this
  /// user. Only a hint to pull; a missed event does no harm.
  ///
  /// Listening alone never creates a user: as long as nothing is shared, this
  /// device stays unknown to the server.
  Stream<String> groupChanges() {
    late final StreamController<String> controller;
    StreamSubscription<AuthState>? sessions;
    RealtimeChannel? channel;

    RealtimeChannel subscribe() =>
        _client
            .channel('sg_groups')
            .onPostgresChanges(
              event: PostgresChangeEvent.update,
              schema: 'public',
              table: 'sg_groups',
              callback: (change) {
                final id = change.newRecord['id'];
                if (id is String && !controller.isClosed) controller.add(id);
              },
            )
            .subscribe();

    Future<void> unsubscribe() async {
      final c = channel;
      channel = null;
      if (c != null) await _client.removeChannel(c);
    }

    controller = StreamController(
      onListen: () {
        if (isSignedIn) channel = subscribe();
        sessions = _client.auth.onAuthStateChange.listen((state) {
          if (state.session == null) {
            unawaited(unsubscribe());
          } else {
            channel ??= subscribe();
          }
        }, onError: (_) {}); // No network. The regular sync takes over.
      },
      onCancel: () async {
        await sessions?.cancel();
        await unsubscribe();
      },
    );
    return controller.stream;
  }

  // ----------------------------------------------------------- invitations

  Future<Invite> createInvite(String groupId, {int days = 7}) async {
    final r = await _call('sg_create_invite', {
      'p_group_id': groupId,
      'p_days': days,
    });
    return _read(() => _invite(r as Json));
  }

  Future<List<Invite>> invites(String groupId) async {
    final rows = await _call('sg_list_invites', {'p_group_id': groupId});
    return _read(() => [for (final r in rows as List) _invite(r as Json)]);
  }

  Invite _invite(Json r) => Invite(
    id: r['id'] as String,
    code: r['code'] as String?,
    expiresAt: DateTime.parse(r['expires_at'] as String),
    maxUses: r['max_uses'] as int,
    uses: r['uses'] as int? ?? 0,
  );

  Future<void> revokeInvite(String groupId, String inviteId) => _call(
    'sg_revoke_invite',
    {'p_group_id': groupId, 'p_invite_id': inviteId},
  );

  Future<InvitePreview> previewInvite(String code) async {
    final r = await _call('sg_preview_invite', {'p_code': code});
    return _read(() {
      final json = r as Json;
      return InvitePreview(
        _status(json),
        groupName: json['group_name'] as String?,
        memberCount: json['member_count'] as int?,
      );
    });
  }

  /// Joins the group and returns its id, or null with the reason.
  Future<(CodeStatus, String?)> redeemInvite(String code) async {
    final r = await _call('sg_redeem_invite', {'p_code': code});
    return _read(() => (_status(r as Json), r['group_id'] as String?));
  }

  CodeStatus _status(Json r) => switch (r['status']) {
    'ok' => CodeStatus.ok,
    'invalid' => CodeStatus.invalid,
    'expired' => CodeStatus.expired,
    'revoked' => CodeStatus.revoked,
    'used_up' => CodeStatus.usedUp,
    'full' => CodeStatus.full,
    'throttled' => CodeStatus.throttled,
    final other => throw FormatException('unknown status $other'),
  };

  // ---------------------------------------------------------------- access

  /// Groups this user can open, with the member the user is in each of them.
  Future<Map<String, String?>> myGroups() async {
    final rows = await _call('sg_my_groups');
    return _read(
      () => {
        for (final r in rows as List)
          (r as Json)['group_id'] as String: r['member_id'] as String?,
      },
    );
  }

  Future<void> setMyMember(String groupId, String memberId) => _call(
    'sg_set_my_member',
    {'p_group_id': groupId, 'p_member_id': memberId},
  );

  Future<List<Access>> access(String groupId) async {
    final rows = await _call('sg_list_access', {'p_group_id': groupId});
    return _read(
      () => [
        for (final r in (rows as List).cast<Json>())
          Access(
            id: r['id'] as String,
            memberId: r['member_id'] as String?,
            isOwner: r['role'] == 'owner',
            isMe: r['is_me'] as bool,
            joinedAt: DateTime.parse(r['joined_at'] as String),
            person: r['person'] as String,
            invitedBy: r['invited_by'] as String?,
          ),
      ],
    );
  }

  /// Ends the access of a person on all their devices and all invitations.
  /// [withInvited]: also of everybody who came by an invitation of theirs.
  Future<void> removeAccess(
    String groupId,
    String accessId, {
    bool withInvited = false,
  }) => _call('sg_remove_access', {
    'p_group_id': groupId,
    'p_access_id': accessId,
    'p_with_invited': withInvited,
  });

  Future<void> leaveGroup(String groupId) =>
      _call('sg_leave_group', {'p_group_id': groupId});

  Future<void> deleteGroup(String groupId) =>
      _call('sg_delete_group', {'p_group_id': groupId});

  // --------------------------------------------- recovery and own account

  Future<String> createRecoveryCode() async =>
      await _call('sg_create_recovery_code') as String;

  Future<CodeStatus> redeemRecoveryCode(String code) async {
    // Only this code opens the groups of this device again.
    final r = await _call('sg_redeem_recovery_code', {'p_code': code}, true);
    return _read(() => _status(r as Json));
  }

  /// Removes everything the server knows about this user. Entries in groups
  /// that others still use stay there without a link to the user.
  Future<void> deleteAccount() async {
    if (!isSignedIn) return;
    await _call('sg_delete_account');
    await _client.auth.signOut(scope: SignOutScope.local);
  }
}
