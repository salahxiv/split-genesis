import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:split_genesis/data/store.dart';
import 'package:split_genesis/domain/models.dart';
import 'package:split_genesis/sync/sync_runner.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:uuid/uuid.dart';

import 'fake_server.dart';
import 'sync_scenarios.dart' show Device, dinner, g;
import 'sync_scenarios.dart' as scenarios;

Future<void> _pause([int ms = 60]) =>
    Future<void>.delayed(Duration(milliseconds: ms));

void main() {
  sqfliteFfiInit();
  late FakeServer server;
  late Device anna;
  late SyncRunner runner;

  setUp(() async {
    scenarios.g = const Uuid().v4();
    server = FakeServer();
    anna = await Device.create('anna', server);
    await anna.store.createGroup(
      id: g,
      myMemberId: 'anna',
      writes: [
        Write(
          EntryType.group,
          g,
          GroupInfo(id: g, name: 'Trip', currency: 'EUR').toJson(),
        ),
        Write(
          EntryType.member,
          'anna',
          const Member(id: 'anna', name: 'Anna').toJson(),
        ),
      ],
    );
    runner = SyncRunner(
      anna.store,
      anna.net,
      delay: const Duration(milliseconds: 5),
      firstRetry: const Duration(milliseconds: 10),
      maxRetry: const Duration(milliseconds: 20),
    );
    addTearDown(runner.stop);
  });

  test('a local group is left alone', () async {
    runner.start();
    await anna.save(dinner());
    await _pause();
    expect(anna.net.pushCalls, 0);
  });

  test('changes are sent on their own, and then it is quiet', () async {
    await anna.store.setSyncState(g, GroupSyncState.on);
    runner.start();
    await _pause();
    await anna.save(dinner());
    await _pause();
    expect((await server.log(g)).map((c) => c.id), contains('e1'));
    final calls = anna.net.pushCalls;
    await _pause(150);
    expect(anna.net.pushCalls, calls);
  });

  test('a refused entry does not cause an endless loop', () async {
    await anna.store.setSyncState(g, GroupSyncState.on);
    runner.start();
    await _pause();
    final bad = dinner(id: 'bad').toJson()..['shares'] = {'anna': 1};
    await anna.store.write(g, [Write(EntryType.expense, 'bad', bad)]);
    await _pause();
    expect(
      (await anna.store.entry(g, EntryType.expense, 'bad'))!.rejected,
      'invalid_shares',
    );
    final calls = anna.net.pushCalls;
    await _pause(150);
    expect(anna.net.pushCalls, calls);
  });

  test('a group that was just joined fills itself', () async {
    await anna.store.setSyncState(g, GroupSyncState.on);
    await anna.save(dinner());
    await anna.sync();
    await server.addAccess(g, 'ben');
    final ben = await Device.create('ben', server);
    final his = SyncRunner(
      ben.store,
      ben.net,
      delay: const Duration(milliseconds: 5),
    );
    addTearDown(his.stop);
    his.start();
    await ben.store.addJoinedGroup(g, myMemberId: 'ben');
    await _pause();
    expect(await ben.titles(), ['Dinner']);
    final calls = ben.net.pullCalls;
    await _pause(100);
    expect(ben.net.pullCalls, calls, reason: 'quiet afterwards');
  });

  test('tries again after a failure until it works', () async {
    await anna.store.setSyncState(g, GroupSyncState.on);
    anna.net.offline = true;
    runner.start();
    await anna.save(dinner());
    await _pause();
    expect((await anna.store.group(g))!.syncError, 'offline');
    expect(await anna.store.pendingCount(g), greaterThan(0));
    anna.net.offline = false;
    await _pause(120);
    expect(await anna.store.pendingCount(g), 0);
    expect((await anna.store.group(g))!.syncError, isNull);
  });

  test('news from the server is fetched', () async {
    final ben = await Device.create('ben', server);
    await anna.store.setSyncState(g, GroupSyncState.on);
    final news = StreamController<String>();
    addTearDown(news.close);
    runner.start(remoteChanges: news.stream);
    await _pause();
    await server.addAccess(g, 'ben');
    await ben.store.addJoinedGroup(g);
    await ben.sync();
    await ben.save(dinner(id: 'from-ben', title: 'Taxi'));
    await ben.sync();
    news.add(g);
    await _pause();
    expect(await anna.titles(), ['Taxi']);
  });
}
