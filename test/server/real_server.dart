import 'dart:io';

import 'package:split_genesis/sync/cloud.dart';
import 'package:split_genesis/sync/sync_server.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../sync/fake_server.dart';

/// These tests need a local Supabase, never a real one:
/// `supabase start`, then set SG_TEST_URL and SG_TEST_KEY.
final _url = Platform.environment['SG_TEST_URL'] ?? '';
final _key = Platform.environment['SG_TEST_KEY'] ?? '';

final bool hasRealtime = Platform.environment['SG_TEST_REALTIME'] == '1';

/// Reason to skip, or null when a server is configured.
final String? skipReason =
    _url.isEmpty ? 'no local Supabase (SG_TEST_URL)' : null;

/// A new installation: its own anonymous user.
SupabaseClient newClient() => SupabaseClient(
  _url,
  _key,
  authOptions: const AuthClientOptions(
    autoRefreshToken: false,
    authFlowType: AuthFlowType.implicit,
  ),
);

class RealServer implements TestServer {
  final _clouds = <String, Cloud>{};

  /// The first person who connects owns the group.
  Cloud get _owner => _clouds.values.first;

  @override
  Future<SyncServer> connect(String memberId) async =>
      _clouds[memberId] = Cloud(newClient());

  @override
  Future<void> addAccess(String groupId, String memberId) async {
    final invite = await _owner.createInvite(groupId);
    final cloud = _clouds[memberId]!;
    await cloud.redeemInvite(invite.code!);
    await cloud.setMyMember(groupId, memberId);
  }

  @override
  Future<void> removeAccess(String groupId, String memberId) async {
    final all = await _owner.access(groupId);
    await _owner.removeAccess(
      groupId,
      all.firstWhere((a) => a.memberId == memberId).id,
    );
  }

  @override
  Future<List<RemoteChange>> log(String groupId) async =>
      (await _owner.pull(groupId, 0)).changes;
}
