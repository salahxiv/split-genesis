import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:split_genesis/data/store.dart';
import 'package:split_genesis/domain/group_data.dart';
import 'package:split_genesis/domain/models.dart';
import 'package:split_genesis/sync/sync_runner.dart';
import 'package:split_genesis/sync/sync_server.dart';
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

  RemoteChange foreign(
    int seq,
    EntryType type,
    String id,
    Json payload, {
    String? opId,
  }) => RemoteChange(
    seq: seq,
    opId: opId ?? const Uuid().v4(),
    type: type.name,
    id: id,
    version: 1,
    payload: payload,
    deleted: false,
    at: DateTime.utc(2026, 12, 24),
    memberId: 'eve',
  );

  test('a number no phone can store does not hold up the group', () async {
    await anna.store.setSyncState(g, GroupSyncState.on);
    await anna.sync();
    final log = await server.log(g);
    final last = log.length;
    // What `1e400` becomes when the answer of the server is read.
    final odd = jsonDecode('{"a": [1e400]}') as Json;
    log
      ..add(
        foreign(last + 1, EntryType.expense, 'odd', {
          ...dinner(id: 'odd').toJson(),
          'new': odd,
        }),
      )
      ..add(
        foreign(last + 2, EntryType.expense, 'broken', {
          ...dinner(id: 'broken').toJson(),
          'amount': double.infinity,
        }),
      )
      ..add(
        foreign(
          last + 3,
          EntryType.expense,
          'next',
          dinner(id: 'next').toJson(),
        ),
      );
    await anna.sync();
    final row = (await anna.store.group(g))!;
    expect((row.cursor, row.syncError), (log.length, null));
    final data = GroupData.build(row, await anna.store.entries(g), const []);
    expect({for (final i in data.timeline) i.id}, {'odd', 'next'});
    expect(data.unreadable, 1);
  });

  test('a server that went back in time ends in a mark, not a loop', () async {
    await anna.store.setSyncState(g, GroupSyncState.on);
    await anna.save(dinner());
    await anna.sync();
    final backup = (await server.log(g)).length;
    await anna.save(dinner(amount: 4000));
    await anna.sync();
    server.restoreBackup(g, backup);
    await anna.save(dinner(amount: 5000));
    final before = anna.net.pushCalls;
    await anna.sync().timeout(const Duration(seconds: 5));
    expect(anna.net.pushCalls - before, lessThan(3));
    final entry = (await anna.store.entry(g, EntryType.expense, 'e1'))!;
    expect(entry.rejected, 'server_behind');
    expect(entry.payload['amount'], 5000, reason: 'nothing is lost here');
  });

  test('the same change number in another group is another change', () async {
    await anna.store.setSyncState(g, GroupSyncState.on);
    await anna.save(dinner());
    await anna.sync();
    final mine = (await server.log(g)).last;
    final other = const Uuid().v4();
    await (await server.connect('eve')).createGroup(other, null);
    (await server.log(other)).add(
      foreign(
        1,
        EntryType.expense,
        'x',
        dinner(id: 'x').toJson(),
        opId: mine.opId,
      ),
    );
    await server.addAccess(other, 'anna');
    await anna.store.addJoinedGroup(other);
    await anna.engine.sync(other);
    expect((await anna.store.group(other))!.cursor, 1);
    final own = (await anna.store.history(
      g,
    )).firstWhere((h) => h.id == mine.opId);
    expect((own.memberId, own.entryId), ('anna', 'e1'));
    expect((await anna.store.history(other)).single.memberId, 'eve');
  });
}
