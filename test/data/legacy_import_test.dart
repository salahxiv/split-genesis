import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:split_genesis/core/money/ledger.dart';
import 'package:split_genesis/core/money/split.dart';
import 'package:split_genesis/data/legacy_import.dart';
import 'package:split_genesis/data/local_db.dart';
import 'package:split_genesis/data/store.dart';
import 'package:split_genesis/domain/models.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'legacy_fixture.dart';

void main() {
  sqfliteFfiInit();
  late Directory dir;
  late String oldPath;
  late Store store;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('split-genesis-test');
    oldPath = p.join(dir.path, 'split_genesis.db');
    store = Store(
      await LocalDb.open(
        factory: databaseFactoryFfi,
        path: p.join(dir.path, 'new.db'),
      ),
    );
  });
  tearDown(() async {
    await store.close();
    await dir.delete(recursive: true);
  });

  Future<ImportReport?> import({String? myName}) => LegacyImport(
    store,
    factory: databaseFactoryFfi,
    now: () => DateTime(2026, 12, 25),
  ).run(path: oldPath, myName: myName);

  Future<Expense> expense(String id, {String group = 'EUR'}) async =>
      Expense.fromJson(
        id,
        (await store.entry('g1', EntryType.expense, id))!.payload,
        group,
      );

  Future<Ledger> ledger() async {
    final entries = await store.entries('g1');
    final info = GroupInfo.fromJson(
      'g1',
      entries.singleWhere((e) => e.type == EntryType.group).payload,
    );
    return Ledger.compute(
      currency: info.currency,
      memberIds: [
        for (final e in entries)
          if (e.type == EntryType.member) e.id,
      ],
      expenses: [
        for (final e in entries)
          if (e.type == EntryType.expense)
            Expense.fromJson(e.id, e.payload, info.currency).toLedger(),
      ],
      payments: [
        for (final e in entries)
          if (e.type == EntryType.payment)
            Payment.fromJson(e.id, e.payload, info.currency).toLedger(),
      ],
    );
  }

  test('nothing to do on a fresh installation', () async {
    expect(await import(), isNull);
  });

  for (var version = 1; version <= 15; version++) {
    test('data of schema version $version survives', () async {
      await (await createLegacyDatabase(oldPath, version)).close();
      final before = File(oldPath).readAsBytesSync();

      final report = await import(myName: ' anna ');
      expect(report!.groups, 1);
      expect(report.expenses, 1);
      expect(report.payments, version >= 2 ? 1 : 0);
      expect(report.needsReview, 0);
      expect(report.skipped, 0);

      final e = await expense('e1', group: version >= 8 ? 'EUR' : 'USD');
      expect(e.amount, 1000);
      expect(e.shares.values.fold<int>(0, (a, b) => a + b), 1000);
      expect(e.payers, {'anna': 1000});
      expect(e.mode, SplitMode.equal);
      expect(e.date, DateTime(2026, 2, 2));

      final l = await ledger();
      expect(l.missingRates, isEmpty);
      expect(l.balances.values.fold<int>(0, (a, b) => a + b), 0);
      expect(l.balances['cem'], inInclusiveRange(-334, -333));
      expect((await store.group('g1'))!.myMemberId, 'anna');
      expect((await store.group('g1'))!.syncState, GroupSyncState.local);

      expect(File(oldPath).readAsBytesSync(), before, reason: 'untouched');
      expect(await import(), isNull, reason: 'runs only once');
    });
  }

  test('an interrupted import continues where it stopped', () async {
    final old = await createLegacyDatabase(oldPath, 15);
    await old.insert('groups', {
      'id': 'g2',
      'name': 'Flat',
      'created_at': '2026-03-01T10:00:00.000',
      'currency': 'EUR',
    });
    await old.close();
    // As if the app had been closed after the first group.
    await store.createGroup(id: 'g1', writes: const []);
    expect((await import())!.groups, 2);
    expect((await store.groups()).map((g) => g.id).toSet(), {'g1', 'g2'});
  });

  test('odd old data is repaired and marked, never dropped', () async {
    final old = await createLegacyDatabase(oldPath, 15);
    await addLegacyExpense(old, 15, 'no-shares', 50, {});
    await addLegacyExpense(old, 15, 'wrong-sum', 90, {'anna': 10, 'ben': 20});
    await addLegacyExpense(old, 15, 'stranger', 20, {'ghost': 20});
    await addLegacyExpense(old, 15, 'zero', 0, {});
    await addLegacyExpense(old, 15, 'refund', -30, {'anna': -15, 'ben': -15});
    await addLegacyExpense(
      old,
      15,
      'uneven',
      100,
      {'anna': 80, 'ben': 20},
      splitType: 'percent',
      payers: {'anna': 50, 'cem': 50},
    );
    await old.close();

    final report = await import();
    expect(report!.skipped, 1);
    expect(report.needsReview, 2);

    final noShares = await expense('no-shares');
    expect(noShares.shares, noShares.payers);
    expect(noShares.needsReview, isTrue);
    expect((await expense('wrong-sum')).shares, {'anna': 3000, 'ben': 6000});
    expect((await expense('refund')).isRefund, isTrue);
    expect((await expense('refund')).amount, 3000);
    final uneven = await expense('uneven');
    expect(uneven.mode, SplitMode.exact);
    expect(uneven.inputs, {'anna': 8000, 'ben': 2000});
    expect(uneven.payers, {'anna': 5000, 'cem': 5000});
    final ghost = await store.entry('g1', EntryType.member, 'ghost');
    expect(ghost!.payload['removed'], isTrue);
    final l = await ledger();
    expect(l.balances.values.fold<int>(0, (a, b) => a + b), 0);
  });

  test(
    'yen lose the two extra zeros, foreign money waits for a rate',
    () async {
      final old = await createLegacyDatabase(oldPath, 15);
      await addLegacyExpense(old, 15, 'yen', 1000, {
        'anna': 500,
        'ben': 500,
      }, currency: 'JPY');
      await old.close();
      await import();
      expect((await expense('yen')).amount, 1000);
      expect((await ledger()).missingRates, ['yen']);
    },
  );

  test('comments become the note, repetition starts in the future', () async {
    final old = await createLegacyDatabase(oldPath, 15);
    await addLegacyExpense(
      old,
      15,
      'rent',
      600,
      {'anna': 300, 'ben': 300},
      extra: {'is_recurring': 1, 'recurrence_interval': 'monthly'},
    );
    await old.insert('expense_comments', {
      'id': 'c1',
      'expense_id': 'rent',
      'member_name': 'Ben',
      'content': 'thanks',
      'created_at': '2026-02-02T21:00:00.000',
    });
    await old.close();
    await import();
    expect((await expense('rent')).note, 'Ben: thanks');
    final rule = await store.entry('g1', EntryType.recurring, 'rent-r');
    expect(
      Recurring.fromJson('rent-r', rule!.payload, 'EUR').start,
      DateTime(2027, 1, 2),
    );
  });

  test('a damaged file does not take the app down', () async {
    File(oldPath).writeAsStringSync('this is not a database');
    await expectLater(import(), throwsA(anything));
    expect(await store.groups(), isEmpty);
    expect(await store.meta('legacy_import'), isNull);
  });
}
