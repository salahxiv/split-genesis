import '../../data/store.dart';
import '../../sync/cloud.dart';
import '../../sync/sync_runner.dart';
import '../../sync/sync_server.dart';

/// Everything that involves other devices. Every method needs a network and
/// throws [SyncUnavailable] without one.
class Sharing {
  Sharing(this.store, this.cloud, this.runner);

  final Store store;
  final Cloud cloud;
  final SyncRunner runner;

  /// Puts the group on the server. From then on it is kept in sync.
  Future<void> turnOn(String groupId) async {
    final group = await store.group(groupId);
    if (group?.syncState == GroupSyncState.local) {
      await store.setSyncState(groupId, GroupSyncState.on);
    }
    await runner.engine.sync(groupId);
  }

  Future<Invite> invite(String groupId) async {
    await turnOn(groupId);
    return cloud.createInvite(groupId);
  }

  /// Joins and fetches the group. Returns its id, or null with the reason.
  Future<(CodeStatus, String?)> join(String code) async {
    await _leaving;
    final (status, groupId) = await cloud.redeemInvite(code);
    if (groupId == null) return (status, null);
    await store.addJoinedGroup(groupId);
    await runner.engine.sync(groupId);
    return (status, groupId);
  }

  /// Tells the group who is using this device.
  Future<void> chooseMember(String groupId, String memberId) async {
    final group = await store.group(groupId);
    if (group?.syncState == GroupSyncState.on) {
      // A person who was just added has to be there first.
      await runner.engine.sync(groupId);
      await cloud.setMyMember(groupId, memberId);
    }
    await store.setMyMember(groupId, memberId);
  }

  /// Own changes are sent first, so nobody misses them. Returns how many did
  /// not get through: then the group stays, unless the person agreed to [lose]
  /// as many.
  Future<int> leave(String groupId, {int lose = 0}) {
    final result = _leave(groupId, lose);
    _leaving = result.then((_) {}, onError: (_) {});
    return result;
  }

  /// Whoever joins the same group again must not lose that access to an answer
  /// that is still on its way.
  Future<void> _leaving = Future.value();

  Future<int> _leave(String groupId, int lose) async {
    Future<bool> hasAccess() async =>
        (await store.group(groupId))?.syncState == GroupSyncState.on;
    if (await hasAccess()) await runner.engine.sync(groupId);
    final unsent = await store.unsentCount(groupId);
    if (unsent > lose) return unsent;
    if (await hasAccess()) {
      try {
        await cloud.leaveGroup(groupId);
      } on SyncAccessDenied {
        // Removed in the meantime. Nothing left to leave.
      }
    }
    // Something may have been entered while the server was answering. The access
    // is over all the same: the group says so and can go on as an own copy.
    final entered = await store.forgetGroup(groupId, lose: lose);
    if (entered > 0) await store.setSyncState(groupId, GroupSyncState.removed);
    return entered;
  }

  Future<void> deleteForEverybody(String groupId) async {
    await cloud.deleteGroup(groupId);
    await store.forgetGroup(groupId);
  }

  /// Fetches the groups of this account that are not on the device yet, for
  /// example after installing the app again. Returns how many.
  Future<int> fetchMyGroups() async {
    if (!cloud.isSignedIn) return 0;
    var added = 0;
    for (final MapEntry(:key, :value) in (await cloud.myGroups()).entries) {
      final known = await store.group(key);
      if (known?.syncState != GroupSyncState.on) {
        await store.addJoinedGroup(key, myMemberId: value);
      } else if (known?.syncError != SyncSignedOut.code) {
        continue;
      }
      added++;
    }
    if (added > 0) await runner.syncAll();
    return added;
  }

  Future<(CodeStatus, int)> recover(String code) async {
    final status = await cloud.redeemRecoveryCode(code);
    if (status != CodeStatus.ok) return (status, 0);
    return (status, await fetchMyGroups());
  }

  /// Ends the access of a person who was removed from the group. Only the
  /// owner can do that. Returns whether nobody has access as this person now.
  ///
  /// Everybody chooses for themselves who they are. If two people say they are
  /// this one, the owner has to decide in the list of accesses.
  Future<bool> endAccessOf(String groupId, String memberId) async {
    try {
      final access = await cloud.access(groupId);
      final theirs = access.where((a) => a.memberId == memberId && !a.isMe);
      if (theirs.isEmpty) return true;
      final me = access.firstWhere((a) => a.isMe);
      final people = {for (final a in theirs) a.person};
      if (!me.isOwner || people.length > 1 || people.single == me.person) {
        return false;
      }
      await cloud.removeAccess(groupId, theirs.first.id);
      return true;
    } on SyncUnavailable {
      return false;
    }
  }

  /// Deletes the account on the server. The groups stay on this device as own
  /// copies.
  Future<void> deleteAccount() async {
    // Without its key the phone cannot delete anything there any more.
    if (!cloud.isSignedIn && await store.hasSharedGroups()) {
      throw const SyncSignedOut();
    }
    await cloud.deleteAccount();
    await continueWithoutServer();
  }

  /// Turns all shared groups into own copies. Also the way out when the session
  /// is lost and there is no recovery code. Returns the ids that are gone.
  Future<List<String>> continueWithoutServer() async {
    final shared = [
      for (final g in await store.groups())
        if (g.syncState == GroupSyncState.on) g.id,
    ];
    for (final id in shared) {
      await store.continueAsCopy(id);
    }
    return shared;
  }
}
