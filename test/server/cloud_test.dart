import 'package:flutter_test/flutter_test.dart';
import 'package:split_genesis/domain/models.dart';
import 'package:split_genesis/sync/cloud.dart';
import 'package:split_genesis/sync/sync_server.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import 'real_server.dart';

const _uuid = Uuid();

PushOp _member(String id, {String? name, int base = 0, bool removed = false}) =>
    PushOp(
      opId: _uuid.v4(),
      type: 'member',
      id: id,
      baseVersion: base,
      payload: Member(id: id, name: name ?? id, removed: removed).toJson(),
      deleted: false,
    );

final _denied = throwsA(isA<SyncAccessDenied>());

void main() => group('real server', () {
  late String g;
  late Cloud anna;

  setUp(() async {
    g = _uuid.v4();
    anna = Cloud(newClient());
    await anna.createGroup(g, 'anna');
    await anna.push(g, [
      PushOp(
        opId: _uuid.v4(),
        type: 'group',
        id: g,
        baseVersion: 0,
        payload: GroupInfo(id: g, name: 'Trip', currency: 'EUR').toJson(),
        deleted: false,
      ),
      _member('anna'),
      _member('ben'),
    ]);
  });

  Future<Cloud> join(String member) async {
    final cloud = Cloud(newClient());
    final code = (await anna.createInvite(g)).code!;
    expect(await cloud.redeemInvite(code), (CodeStatus.ok, g));
    await cloud.setMyMember(g, member);
    return cloud;
  }

  test('a stranger gets nothing, through no function', () async {
    final eve = Cloud(newClient());
    await expectLater(eve.pull(g, 0), _denied);
    await expectLater(eve.push(g, [_member('eve')]), _denied);
    await expectLater(eve.createGroup(g, 'eve'), _denied);
    await expectLater(eve.access(g), _denied);
    await expectLater(eve.invites(g), _denied);
    await expectLater(eve.createInvite(g), _denied);
    await expectLater(eve.setMyMember(g, 'anna'), _denied);
    await expectLater(eve.leaveGroup(g), _denied);
    await expectLater(eve.deleteGroup(g), _denied);
    expect(await eve.myGroups(), isEmpty);
  });

  test('no table can be read or written directly', () async {
    final client = newClient();
    await client.auth.signInAnonymously();
    for (final (table, column) in [
      ('sg_memberships', 'group_id'),
      ('sg_entries', 'group_id'),
      ('sg_changes', 'group_id'),
      ('sg_invites', 'group_id'),
      ('sg_recovery_codes', 'user_id'),
      ('sg_attempts', 'user_id'),
    ]) {
      final denied = throwsA(
        isA<PostgrestException>().having((e) => e.code, 'code', '42501'),
      );
      await expectLater(client.from(table).select(), denied, reason: table);
      await expectLater(client.from(table).insert({}), denied, reason: table);
      await expectLater(
        client.from(table).delete().neq(column, _uuid.v4()),
        denied,
        reason: table,
      );
    }
    expect(await client.from('sg_groups').select('id, seq'), isEmpty);
  });

  test('without a session nothing works, and nobody seems removed', () async {
    final raw = newClient();
    await expectLater(
      raw.rpc<dynamic>('sg_pull', params: {'p_group_id': g, 'p_after': 0}),
      throwsA(
        isA<PostgrestException>().having(
          (e) => e.message,
          'message',
          isNot('sg_denied'),
        ),
      ),
    );
  });

  test('an unreachable server is a temporary problem', () async {
    final cloud = Cloud(
      SupabaseClient(
        'http://127.0.0.1:9',
        'key',
        authOptions: const AuthClientOptions(autoRefreshToken: false),
      ),
      timeout: const Duration(seconds: 3),
    );
    await expectLater(cloud.pull(g, 0), throwsA(isA<SyncUnavailable>()));
  });

  test('invitation: preview, join, revoke', () async {
    final invite = await anna.createInvite(g);
    final ben = Cloud(newClient());
    final typed = invite.code!.toLowerCase();
    final preview = await ben.previewInvite(
      '${typed.substring(0, 4)}-${typed.substring(4, 8)} ${typed.substring(8)}',
    );
    expect(
      (preview.status, preview.groupName, preview.memberCount),
      (CodeStatus.ok, 'Trip', 2),
    );
    expect(await ben.myGroups(), isEmpty, reason: 'looking is not joining');
    expect(await ben.redeemInvite(typed), (CodeStatus.ok, g));
    expect(await ben.myGroups(), {g: null});
    expect((await anna.invites(g)).single.uses, 1);
    expect((await anna.invites(g)).single.code, isNull);

    await anna.revokeInvite(g, invite.id);
    final cem = Cloud(newClient());
    expect((await cem.redeemInvite(typed)).$1, CodeStatus.revoked);
    expect(
      (await cem.previewInvite('0000-0000-0000')).status,
      CodeStatus.invalid,
    );
  });

  test('removing a person ends access at once, on every device', () async {
    final phone = await join('ben');
    final tablet = Cloud(newClient());
    final code = await phone.createRecoveryCode();
    expect(await tablet.redeemRecoveryCode(code), CodeStatus.ok);
    expect(await tablet.myGroups(), {g: 'ben'});
    final invite = await phone.createInvite(g);

    await expectLater(
      phone.removeAccess(g, (await phone.access(g)).first.id),
      _denied,
      reason: 'only the owner can do this',
    );
    final entry = (await anna.access(g)).firstWhere((a) => a.memberId == 'ben');
    await anna.removeAccess(g, entry.id);
    for (final device in [phone, tablet]) {
      await expectLater(device.pull(g, 0), _denied);
      await expectLater(device.push(g, [_member('x')]), _denied);
      expect((await device.redeemInvite(invite.code!)).$1, CodeStatus.revoked);
    }
    expect((await anna.access(g)).single.isMe, isTrue);
  });

  test('a lost session is reported, not replaced by a stranger', () async {
    final code = await anna.createRecoveryCode();
    var shared = true;
    final client = newClient();
    final phone = Cloud(client, hasSharedGroups: () async => shared);
    await expectLater(phone.pull(g, 0), throwsA(isA<SyncSignedOut>()));
    await expectLater(phone.createInvite(g), throwsA(isA<SyncSignedOut>()));
    // Even looking at an invitation would make this device a stranger to the
    // groups it already has.
    await expectLater(phone.previewInvite('x'), throwsA(isA<SyncSignedOut>()));
    await expectLater(phone.redeemInvite('x'), throwsA(isA<SyncSignedOut>()));
    expect(phone.isSignedIn, isFalse, reason: 'no new user on the quiet');
    expect(await phone.redeemRecoveryCode(code), CodeStatus.ok);
    expect((await phone.pull(g, 0)).changes, isNotEmpty);

    shared = false;
    final fresh = Cloud(newClient(), hasSharedGroups: () async => shared);
    expect(await fresh.myGroups(), isEmpty);
  });

  test('who invited whom, and removing them together', () async {
    final ben = await join('ben');
    final eve = Cloud(newClient());
    await eve.redeemInvite((await ben.createInvite(g)).code!);
    await eve.setMyMember(g, 'anna');
    var access = await anna.access(g);
    final benHere = access.firstWhere((a) => a.memberId == 'ben');
    final eveHere = access.firstWhere((a) => a.invitedBy == benHere.person);
    expect(eveHere.memberId, 'anna', reason: 'names can be chosen freely');
    expect(access.firstWhere((a) => a.isMe).invitedBy, isNull);

    await anna.removeAccess(g, benHere.id, withInvited: true);
    access = await anna.access(g);
    expect(access.single.isMe, isTrue);
    await expectLater(eve.pull(g, 0), _denied);
  });

  test('recovery code opens the groups on a new phone', () async {
    final code = await anna.createRecoveryCode();
    expect(code, hasLength(20));
    final fresh = Cloud(newClient());
    expect(await fresh.redeemRecoveryCode('wrong'), CodeStatus.invalid);
    expect(await fresh.redeemRecoveryCode(code), CodeStatus.ok);
    expect(await fresh.myGroups(), {g: 'anna'});
    expect((await fresh.pull(g, 0)).changes, hasLength(3));
  });

  test('guessing codes is slowed down', () async {
    final eve = Cloud(newClient());
    var last = CodeStatus.invalid;
    for (var i = 0; i < 25; i++) {
      last = (await eve.previewInvite('1111-1111-11$i')).status;
    }
    expect(last, CodeStatus.throttled);
  });

  test('deleting the account keeps shared groups for the others', () async {
    final ben = await join('ben');
    await anna.deleteAccount();
    expect(anna.isSignedIn, isFalse);
    final access = (await ben.access(g)).single;
    expect((access.memberId, access.isOwner), ('ben', true));
    expect((await ben.pull(g, 0)).changes, hasLength(3));
  });

  test(
    'members hear about changes, strangers do not',
    () async {
      final ben = await join('ben');
      final eve = Cloud(newClient());
      final heard = <String>[];
      final overheard = <String>[];
      final subscriptions = [
        ben.groupChanges().listen(heard.add),
        eve.groupChanges().listen(overheard.add),
      ];
      // The subscription needs a moment; a missed event is no error.
      for (var i = 0; i < 20 && heard.isEmpty; i++) {
        await anna.push(g, [_member('new$i')]);
        await Future<void>.delayed(const Duration(seconds: 1));
      }
      expect(heard, contains(g));
      expect(overheard, isEmpty);
      for (final s in subscriptions) {
        await s.cancel();
      }
    },
    skip: hasRealtime ? null : 'needs the realtime service',
  );

  test('ten devices write at once: nothing lost, no gaps', () async {
    final devices = [anna];
    for (var i = 0; i < 9; i++) {
      devices.add(await join('ben'));
    }
    final answers = await Future.wait([
      for (var d = 0; d < devices.length; d++)
        for (var i = 0; i < 5; i++) devices[d].push(g, [_member('m$d-$i')]),
    ]);
    expect(answers.every((a) => a.single is PushAccepted), isTrue);
    final log = (await anna.pull(g, 0)).changes;
    expect([for (final c in log) c.seq], [for (var i = 1; i <= 53; i++) i]);

    // All of them change the same entry: exactly one wins.
    final race = await Future.wait([
      for (final d in devices) d.push(g, [_member('ben', name: 'B', base: 1)]),
    ]);
    expect(race.where((a) => a.single is PushAccepted), hasLength(1));
    expect(race.where((a) => a.single is PushConflict), hasLength(9));
  });
}, skip: skipReason);
