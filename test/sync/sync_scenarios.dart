import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:split_genesis/core/money/split.dart';
import 'package:split_genesis/data/local_db.dart';
import 'package:split_genesis/data/store.dart';
import 'package:split_genesis/domain/models.dart';
import 'package:split_genesis/sync/merge.dart';
import 'package:split_genesis/sync/sync_engine.dart';
import 'package:split_genesis/sync/sync_server.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:uuid/uuid.dart';

import 'fake_server.dart';

/// The shared group; every test gets its own.
late String g;

/// A phone with its own database.
class Device {
  Device(this.name, this.store, this.net) : engine = SyncEngine(store, net);

  final String name;
  final Store store;
  final FlakyServer net;
  SyncEngine engine;

  static Future<Device> create(String name, TestServer server) async {
    final db = await LocalDb.open(
      factory: databaseFactoryFfi,
      path: inMemoryDatabasePath,
    );
    addTearDown(db.close);
    return Device(name, Store(db), FlakyServer(await server.connect(name)));
  }

  Future<void> sync() => engine.sync(g);

  Future<void> trySync() async {
    try {
      await sync();
    } on SyncUnavailable {
      // Stays pending and is repeated later.
    }
  }

  /// The app was closed: a new engine on the same database.
  void restart() => engine = SyncEngine(store, net);

  Future<void> save(Expense e) =>
      store.write(g, [Write(EntryType.expense, e.id, e.toJson())]);

  Future<void> delete(String id) =>
      store.write(g, [Write.delete(EntryType.expense, id)]);

  Future<Expense?> expense(String id) async {
    final e = await store.entry(g, EntryType.expense, id);
    return e == null || e.deleted
        ? null
        : Expense.fromJson(id, e.payload, 'EUR');
  }

  Future<List<String>> titles() async => [
    for (final e in await store.entries(g))
      if (e.type == EntryType.expense) e.payload['title']! as String,
  ]..sort();
}

Expense dinner({
  String id = 'e1',
  String title = 'Dinner',
  int amount = 3000,
  String note = '',
}) => Expense(
  id: id,
  title: title,
  note: note,
  amount: amount,
  currency: 'EUR',
  date: DateTime(2026, 12, 24),
  payers: {'anna': amount},
  mode: SplitMode.equal,
  inputs: const {'anna': 0, 'ben': 0},
  shares: {'anna': amount - amount ~/ 2, 'ben': amount ~/ 2},
);

/// Two phones, one shared group, and everything that can go wrong in between.
void syncScenarios(TestServer Function() newServer, {int randomRuns = 25}) {
  sqfliteFfiInit();
  late TestServer server;
  late Device anna;
  late Device ben;

  setUp(() async {
    g = const Uuid().v4();
    server = newServer();
    anna = await Device.create('anna', server);
    ben = await Device.create('ben', server);
    await anna.store.createGroup(
      id: g,
      myMemberId: 'anna',
      writes: [
        Write(
          EntryType.group,
          g,
          GroupInfo(id: g, name: 'Trip', currency: 'EUR').toJson(),
        ),
        for (final m in ['anna', 'ben'])
          Write(EntryType.member, m, Member(id: m, name: m).toJson()),
      ],
    );
    await anna.save(dinner());
    await anna.store.setSyncState(g, GroupSyncState.on);
    await anna.sync();
    await server.addAccess(g, 'ben');
    await ben.store.addJoinedGroup(g, myMemberId: 'ben');
    await ben.sync();
  });

  Future<void> settle() async {
    for (var i = 0; i < 3; i++) {
      await anna.sync();
      await ben.sync();
    }
  }

  Future<void> expectSame() async {
    Future<Map<String, Object?>> state(Device d) async => {
      for (final e in await d.store.entries(g, includeDeleted: true))
        '${e.type.name}/${e.id}': [e.version, e.deleted, e.dirty, e.payload],
    };
    expect(jsonEquals(await state(anna), await state(ben)), isTrue);
    expect(await anna.store.pendingCount(g), 0);
    expect(await ben.store.pendingCount(g), 0);
  }

  test('the two devices really have separate databases', () async {
    await anna.save(dinner(id: 'only-anna'));
    expect(await ben.store.entry(g, EntryType.expense, 'only-anna'), isNull);
  });

  test('a local group never reaches the server', () async {
    final private = const Uuid().v4();
    await anna.store.createGroup(id: private, writes: const []);
    await anna.engine.sync(private);
    await expectLater(() => server.log(private), throwsA(anything));
  });

  test('joining brings the whole group', () async {
    expect(await ben.titles(), ['Dinner']);
    await expectSame();
  });

  test('1a: both change different fields offline', () async {
    await anna.save(dinner(title: 'Pizza'));
    await ben.save(dinner(note: 'with tip'));
    await settle();
    final e = await anna.expense('e1');
    expect((e!.title, e.note), ('Pizza', 'with tip'));
    expect(await ben.store.conflicts(g), isEmpty);
    await expectSame();
  });

  test('1b: both change the amount offline', () async {
    await anna.save(dinner(amount: 4000));
    await ben.save(dinner(amount: 5000, note: 'mine'));
    await settle();
    final e = await ben.expense('e1');
    expect(e!.amount, 4000, reason: 'the first change on the server stays');
    expect(e.shares.values.fold<int>(0, (a, b) => a + b), 4000);
    expect(e.note, 'mine', reason: 'unrelated fields are still combined');
    final conflict = (await ben.store.conflicts(g)).single;
    expect(conflict.mine['amount'], 5000);
    expect(await anna.store.conflicts(g), isEmpty);
    await expectSame();

    await ben.store.resolveConflict(g, conflict.id, useMine: true);
    await settle();
    expect((await anna.expense('e1'))!.amount, 5000);
    expect(await ben.store.conflicts(g), isEmpty);
    await expectSame();
  });

  test('2: similar expenses offline are both kept', () async {
    await anna.save(dinner(id: 'taxi-a', title: 'Taxi', amount: 1200));
    await ben.save(dinner(id: 'taxi-b', title: 'Taxi', amount: 1200));
    await settle();
    expect(await anna.titles(), ['Dinner', 'Taxi', 'Taxi']);
    await expectSame();
  });

  test('3a: delete reaches the server before the edit', () async {
    await anna.delete('e1');
    await ben.save(dinner(amount: 9900));
    await anna.sync();
    await settle();
    expect(await ben.expense('e1'), isNull);
    final lost = (await ben.store.conflicts(g)).single;
    expect(lost.theirsDeleted, isTrue);
    await ben.store.resolveConflict(g, lost.id, useMine: true);
    await settle();
    expect((await anna.expense('e1'))!.amount, 9900);
    await expectSame();
  });

  test('3b: edit reaches the server before the delete', () async {
    await ben.save(dinner(amount: 9900));
    await anna.delete('e1');
    await ben.sync();
    await settle();
    expect(await ben.expense('e1'), isNull);
    await ben.store.write(g, [const Write.restore(EntryType.expense, 'e1')]);
    await settle();
    expect(
      (await anna.expense('e1'))!.amount,
      9900,
      reason: 'the edit is what comes back',
    );
    await expectSame();
  });

  test('4: both delete', () async {
    await anna.delete('e1');
    await ben.delete('e1');
    await settle();
    expect(await anna.titles(), isEmpty);
    expect(await ben.store.conflicts(g), isEmpty);
    await expectSame();
  });

  test('5: created while the other device is offline', () async {
    ben.net.offline = true;
    await anna.save(dinner(id: 'e2', title: 'Museum'));
    await anna.sync();
    await ben.trySync();
    expect(await ben.titles(), ['Dinner']);
    expect((await ben.store.group(g))!.syncError, 'offline');
    ben.net.offline = false;
    await ben.sync();
    expect(await ben.titles(), ['Dinner', 'Museum']);
    expect((await ben.store.group(g))!.syncError, isNull);
    await expectSame();
  });

  test('6: answer lost, the change is applied once', () async {
    await anna.save(dinner(id: 'e2', title: 'Museum'));
    final before = (await server.log(g)).length;
    anna.net.loseNextPushAnswer = true;
    await anna.trySync();
    expect(await anna.store.pendingCount(g), 1);
    await settle();
    expect(await server.log(g), hasLength(before + 1));
    expect(await ben.titles(), ['Dinner', 'Museum']);
    await expectSame();
  });

  test('6b: answer lost and edited again before the retry', () async {
    await anna.save(dinner(id: 'e2', title: 'Museum'));
    anna.net.loseNextPushAnswer = true;
    await anna.trySync();
    await anna.save(dinner(id: 'e2', title: 'Museum and coffee'));
    await settle();
    expect(await ben.titles(), ['Dinner', 'Museum and coffee']);
    expect(await anna.store.conflicts(g), isEmpty);
    await expectSame();
  });

  test('7: server error while fetching', () async {
    await ben.save(dinner(id: 'e2', title: 'Museum'));
    ben.net.failNextPull = true;
    await ben.trySync();
    expect((await ben.store.group(g))!.syncError, '500');
    await settle();
    await expectSame();
  });

  test('8: the same operation sent many times', () async {
    await anna.save(dinner(title: 'Pizza'));
    final ops = await anna.store.takeOutbox(g);
    final direct = anna.net.inner;
    final results = [for (var i = 0; i < 5; i++) await direct.push(g, ops)];
    expect(results.map((r) => (r.single as PushAccepted).version).toSet(), {2});
    await settle();
    await expectSame();
  });

  test('9: changes arrive in another order than they were made', () async {
    await ben.save(dinner(title: 'first on ben'));
    await anna.save(dinner(note: 'later on anna, but earlier at the server'));
    await anna.sync();
    await ben.sync();
    await anna.save(dinner(title: 'Final', note: 'later on anna'));
    await settle();
    await expectSame();
  });

  test('10: app is closed in the middle of a sync', () async {
    await anna.save(dinner(id: 'e2', title: 'Museum'));
    anna.net.loseNextPushAnswer = true;
    await anna.trySync();
    anna.restart();
    await settle();
    expect(
      (await server.log(g)).where((c) => c.id == 'e2'),
      hasLength(1),
      reason: 'the stored operation was repeated, not a new one',
    );
    await expectSame();
  });

  test('11: weeks offline on both sides', () async {
    for (var i = 0; i < 40; i++) {
      await anna.save(dinner(id: 'a$i', title: 'A$i', amount: 100 + i));
      await ben.save(dinner(id: 'b$i', title: 'B$i', amount: 200 + i));
    }
    await anna.delete('a3');
    await settle();
    expect((await anna.titles()).length, 80);
    await expectSame();
  });

  test('edit during a running push is not lost', () async {
    await anna.save(dinner(title: 'One'));
    anna.net.duringPush = () => anna.save(dinner(title: 'Two'));
    await settle();
    expect(await ben.titles(), ['Two']);
    await expectSame();
  });

  test('switched off during a push: nothing more is sent', () async {
    await anna.save(dinner(amount: 6000));
    anna.net.duringPush = () async {
      await anna.store.setSyncState(g, GroupSyncState.local);
      await anna.save(dinner(amount: 7000));
    };
    await anna.sync();
    expect((await anna.store.group(g))!.syncState, GroupSyncState.local);
    await ben.sync();
    expect((await ben.expense('e1'))!.amount, 6000);
    expect((await anna.expense('e1'))!.amount, 7000);
  });

  test('left during a pull: the late answer is dropped', () async {
    await anna.save(dinner(id: 'e2', title: 'Taxi'));
    await anna.sync();
    ben.net.duringPull = () => ben.store.forgetGroup(g);
    await ben.sync();
    expect(await ben.store.group(g), isNull);
    expect(await ben.store.entries(g), isEmpty);
  });

  test('an answer to another question counts as no answer', () async {
    await anna.save(dinner(title: 'Pizza'));
    anna.net.mixUpNextPush = true;
    final calls = anna.net.pushCalls;
    await anna.trySync();
    expect(anna.net.pushCalls, calls + 1);
    expect(await anna.store.pendingCount(g), 1);
    await settle();
    expect(await ben.titles(), ['Pizza']);
    await expectSame();
  });

  test('a change that arrives while the editor is open is not lost', () async {
    final opened = dinner().toJson();
    await ben.save(dinner(title: 'Pizza'));
    await settle();

    Future<void> saveFrom(Expense e) => anna.store.write(g, [
      Write(EntryType.expense, 'e1', e.toJson(), basedOn: opened),
    ]);
    await saveFrom(dinner(note: 'with tip'));
    await settle();
    var e = await ben.expense('e1');
    expect((e!.title, e.note), ('Pizza', 'with tip'));
    expect(await anna.store.conflicts(g), isEmpty);

    // Both changed the amount: the newer server state stays, the own version
    // is kept for a decision.
    await ben.save(dinner(title: 'Pizza', note: 'with tip', amount: 4000));
    await settle();
    await saveFrom(dinner(amount: 5000));
    await settle();
    e = await ben.expense('e1');
    expect(e!.amount, 4000);
    final conflict = (await anna.store.conflicts(g)).single;
    expect((conflict.mine['amount'], conflict.memberId), (5000, 'ben'));

    // Deleted in the meantime: stays deleted, but can be brought back.
    await anna.store.resolveConflict(g, conflict.id, useMine: false);
    await ben.delete('e1');
    await settle();
    await saveFrom(dinner(amount: 6000));
    await settle();
    expect(await anna.expense('e1'), isNull);
    final lost = (await anna.store.conflicts(g)).single;
    expect(lost.theirsDeleted, isTrue);
    await anna.store.resolveConflict(g, lost.id, useMine: true);
    await settle();
    expect((await ben.expense('e1'))!.amount, 6000);
    await expectSame();
  });

  test('a removed person keeps a copy but gets nothing new', () async {
    await server.removeAccess(g, 'ben');
    await anna.save(dinner(id: 'e2', title: 'Secret'));
    await anna.sync();
    await ben.sync();
    expect((await ben.store.group(g))!.syncState, GroupSyncState.removed);
    expect(await ben.titles(), ['Dinner']);
  });

  test('a refused entry is marked and does not block the others', () async {
    final bad = dinner(id: 'bad').toJson()..['shares'] = {'anna': 1};
    await anna.store.write(g, [Write(EntryType.expense, 'bad', bad)]);
    await anna.save(dinner(id: 'good', title: 'Good'));
    await anna.sync();
    await ben.sync();
    expect(await ben.titles(), ['Dinner', 'Good']);
    final e = await anna.store.entry(g, EntryType.expense, 'bad');
    expect(e!.rejected, 'invalid_shares');
    expect(await anna.store.pendingCount(g), 0, reason: 'nothing to repeat');
    await anna.save(dinner(id: 'bad', title: 'Fixed'));
    await settle();
    expect(await ben.titles(), ['Dinner', 'Fixed', 'Good']);
    await expectSame();
  });

  test('the history names who did what and is the same everywhere', () async {
    await ben.save(dinner(title: 'Pizza'));
    await settle();
    await anna.delete('e1');
    await settle();
    for (final d in [anna, ben]) {
      final h = await d.store.history(g, entryId: 'e1');
      expect(
        [for (final c in h) (c.kind, c.memberId)],
        [
          (ChangeKind.deleted, 'anna'),
          (ChangeKind.updated, 'ben'),
          (ChangeKind.created, 'anna'),
        ],
        reason: d.name,
      );
    }
  });

  test('random edits, losses and restarts always converge', () async {
    for (var seed = 0; seed < randomRuns; seed++) {
      final r = Random(seed);
      for (var step = 0; step < 40; step++) {
        final d = r.nextBool() ? anna : ben;
        final id = 'x${r.nextInt(5)}';
        switch (r.nextInt(8)) {
          case 0 || 1 || 2:
            await d.save(
              dinner(id: id, title: 't${r.nextInt(9)}', amount: 100 + step),
            );
          case 3:
            await d.delete(id);
          case 4:
            await d.store.write(g, [Write.restore(EntryType.expense, id)]);
          case 5:
            d.net.loseNextPushAnswer = true;
            await d.trySync();
          case 6:
            d.restart();
            d.net.failNextPull = r.nextBool();
            await d.trySync();
          default:
            await d.trySync();
        }
      }
      for (final d in [anna, ben]) {
        d.net
          ..loseNextPushAnswer = false
          ..failNextPull = false;
      }
      await settle();
      await expectSame();
      for (final e in await anna.store.entries(g)) {
        if (e.type != EntryType.expense) continue;
        final x = Expense.fromJson(e.id, e.payload, 'EUR');
        expect(x.shares.values.fold<int>(0, (a, b) => a + b), x.amount);
      }
    }
  });
}
