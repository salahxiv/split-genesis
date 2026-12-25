import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:split_genesis/app/start.dart';
import 'package:split_genesis/core/money/exchange_rate.dart';
import 'package:split_genesis/core/money/split.dart';
import 'package:split_genesis/data/store.dart';
import 'package:split_genesis/domain/group_data.dart';
import 'package:split_genesis/domain/models.dart';
import 'package:split_genesis/sync/cloud.dart';
import 'package:split_genesis/sync/merge.dart';
import 'package:split_genesis/sync/sync_server.dart';

import 'phones.dart';

/// A trip, a shared flat and a quarrel between two phones, from the very first
/// start of the app. Runs on a real iPhone or Android phone, or a simulated
/// one, against a real server. One long story, because the app starts once.
void journeys() {
  testWidgets(
    'a trip, a flat, conflicts and rights',
    (tester) async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.clear();
      await prefs.setString('default_currency', 'EUR');
      await startApp();
      final anna = Phone(tester);
      await anna.until('the first screen', () {
        return find.byType(Navigator).evaluate().isNotEmpty;
      });
      final trip = await _trip(anna);
      await _conflicts(anna, trip);
      await _rights(anna, trip);
      await _flat(anna);
    },
    skip: serverUrl.isEmpty,
    timeout: const Timeout(Duration(minutes: 12)),
  );
}

void _step(String text) => debugPrint('STEP $text');

int _sum(GroupData g) => g.ledger.balances.values.fold(0, (a, b) => a + b);

String _idOf(GroupData g, String name) =>
    g.members.values.firstWhere((m) => m.name == name).id;

TimelineItem? _titled(GroupData g, String title) =>
    g.timeline.where((i) => i.entry.payload['title'] == title).firstOrNull;

/// Scenario A: a trip together.
Future<(OtherPhone, String)> _trip(Phone anna) async {
  final l = anna.l;
  _step('A1 the first group');
  await anna.tap(l.createFirstGroup);
  await anna.type(find.widgetWithText(TextField, l.groupName), 'Winter trip');
  await anna.type(find.widgetWithText(TextField, l.yourName), 'Anna');
  await anna.type(find.widgetWithText(TextField, l.personNumber(2)), 'Ben');
  await anna.tap(l.addPerson);
  await anna.type(find.widgetWithText(TextField, l.personNumber(3)), 'Cem');
  FocusManager.instance.primaryFocus?.unfocus();
  await anna.settle();
  await anna.confirm();
  await anna.see(l.noExpenses);

  _step('A2 an expense split equally');
  await anna.confirm();
  await anna.digits('100');
  await anna.type(find.byType(TextField).first, 'Hotel');
  FocusManager.instance.primaryFocus?.unfocus();
  await anna.settle();
  await anna.confirm();
  var group = await anna.group('Winter trip');
  final (a, b, c) = (
    _idOf(group, 'Anna'),
    _idOf(group, 'Ben'),
    _idOf(group, 'Cem'),
  );
  expect(_sum(group), 0);
  expect(group.balance(a), 10000 - group.expenses.single.shares[a]!);

  _step('A3 an invitation, Ben joins from his phone');
  await anna.tap(find.byTooltip(l.invite));
  await anna.confirm();
  final shown = find.textContaining(
    RegExp(r'^[0-9A-Z]{4}-[0-9A-Z]{4}-[0-9A-Z]{4}$'),
  );
  await anna.see(shown);
  final code = anna.tester.widget<Text>(shown.first).data!.replaceAll('-', '');
  final ben = await OtherPhone.turnOn('ben');
  final id = await ben.join(code, 'Ben');
  expect((await ben.group(id)).balance(b), isNegative);
  await anna.back();

  _step('A4 Ben adds expenses in other ways and currencies');
  Expense expense(
    String title,
    int amount, {
    String currency = 'EUR',
    ExchangeRate? rate,
    required Map<String, int> payers,
    required SplitMode mode,
    required Map<String, int> inputs,
    required Map<String, int> shares,
  }) => Expense(
    id: 'ben-$title',
    title: title,
    amount: amount,
    currency: currency,
    rate: rate,
    date: DateTime.now(),
    payers: payers,
    mode: mode,
    inputs: inputs,
    shares: shares,
  );
  await ben.store.write(id, [
    for (final e in [
      expense(
        'Boat',
        9000,
        payers: {b: 5000, c: 4000},
        mode: SplitMode.percent,
        inputs: {a: 5000, b: 2500, c: 2500},
        shares: {a: 4500, b: 2250, c: 2250},
      ),
      expense(
        'Museum',
        120000,
        currency: 'TRY',
        rate: ExchangeRate(
          from: 'TRY',
          to: 'EUR',
          value: '0.02',
          source: 'manual',
          date: DateTime.now(),
        ),
        payers: {c: 120000},
        mode: SplitMode.shares,
        inputs: {a: 1, b: 2, c: 1},
        shares: {a: 30000, b: 60000, c: 30000},
      ),
    ])
      Write(EntryType.expense, e.id, e.toJson()),
  ]);
  await ben.sync(id);
  await anna.pullDown();
  await anna.until(
    'the expenses of Ben arrive',
    () async => _titled(await anna.group('Winter trip'), 'Museum') != null,
  );
  await anna.scrollTo('Museum');

  _step('A5 Anna adds one without a network');
  Network.isUp = false;
  await anna.confirm();
  await anna.digits('45');
  await anna.confirm();
  await anna.scrollTo(l.notSentYet);
  await anna.until(
    'one entry is waiting',
    () async => await anna.store.pendingCount(id) == 1,
  );
  await ben.store.write(id, [
    Write(
      EntryType.expense,
      'ben-Taxi',
      expense(
        'Taxi',
        1000,
        payers: {b: 1000},
        mode: SplitMode.exact,
        inputs: {a: 700, c: 300},
        shares: {a: 700, c: 300},
      ).toJson(),
    ),
  ]);
  Network.isUp = true;
  await ben.sync(id);
  await _agree(anna, ben, id);
  expect((await anna.group('Winter trip')).timeline, hasLength(5));

  _step('A6 why does somebody owe something');
  await anna.scrollTo('Cem');
  await anna.tap('Cem');
  await anna.see(find.textContaining('Cem'));
  await anna.back();

  _step('A7 settling up');
  await anna.tap(l.settleUp);
  for (var i = 0; i < 2; i++) {
    if (find.text(l.markPaid).evaluate().isEmpty) break;
    await anna.tap(l.markPaid);
  }
  await anna.see(l.allSettled);
  await _agree(anna, ben, id);
  group = await ben.group(id);
  expect(group.ledger.balances.values.every((v) => v == 0), isTrue);
  await anna.back();
  return (ben, id);
}

/// Until both phones have the same entries and nothing is waiting.
Future<void> _agree(Phone anna, OtherPhone ben, String id) async {
  Future<Map<String, Object?>> all(Store store) async => {
    for (final e in await store.entries(id, includeDeleted: true))
      '${e.type.name} ${e.id}': [e.version, e.deleted, e.payload],
  };
  var last = '';
  try {
    await anna.until('both phones agree', () async {
      final waiting = await anna.store.pendingCount(id);
      if (!isLive) await anna.fetch(id);
      await ben.sync(id);
      final (x, y) = (await all(anna.store), await all(ben.store));
      final different = {...x.keys, ...y.keys}.where(
        // The server sorts the fields, so a comparison as text would fail.
        (k) => !jsonEquals(x[k], y[k]),
      );
      last = [
        '$waiting waiting',
        for (final k in different) '$k\n  Anna ${x[k]}\n  Ben  ${y[k]}',
      ].join('\n');
      return waiting == 0 && different.isEmpty;
    });
  } on TestFailure {
    debugPrint('DIFFERENT $last');
    rethrow;
  }
  expect(_sum(await ben.group(id)), 0);
}

/// Scenario C: both change things while Anna has no network.
Future<void> _conflicts(Phone anna, (OtherPhone, String) trip) async {
  final (ben, id) = trip;
  final l = anna.l;
  final trash = find.byIcon(Icons.backspace_outlined);
  final hotel = _titled(await anna.group('Winter trip'), 'Hotel')!.id;

  Future<void> hotelCosts(Store store, int amount) async {
    final g = await ben.group(id);
    final split = computeSplit(
      mode: SplitMode.equal,
      total: amount,
      inputs: {for (final m in g.active) m.id: 1},
      seed: hotel,
    );
    await store.write(id, [
      Write(EntryType.expense, hotel, {
        'amount': amount,
        'payers': {_idOf(g, 'Anna'): amount},
        'shares': (split as SplitOk).amounts,
      }),
    ]);
  }

  _step('C1 the same amount, Anna edits it on the screen');
  Network.isUp = false;
  await anna.scrollTo('Hotel');
  await anna.tap('Hotel');
  await anna.confirm();
  await anna.see(trash);
  await anna.tester.longPress(trash);
  await anna.settle();
  await anna.digits('120');
  await anna.confirm();
  await anna.see(l.notSentYet);
  await anna.back();
  await hotelCosts(ben.store, 13000);
  await ben.sync(id);
  Network.isUp = true;
  await anna.until(
    'the version that was sent first applies',
    () async =>
        _titled(
          await anna.group('Winter trip'),
          'Hotel',
        )!.entry.payload['amount'] ==
        13000,
  );
  await anna.pullDown();
  await anna.tap(l.useMine);
  await _agree(anna, ben, id);
  final after = await ben.group(id);
  expect(_titled(after, 'Hotel')!.entry.payload['amount'], 12000);
  expect((await anna.group('Winter trip')).conflicts, isEmpty);

  _step('C2 different fields, both are kept');
  Network.isUp = false;
  await anna.store.write(id, [
    Write(EntryType.expense, 'ben-Taxi', {'title': 'Taxi home'}),
  ]);
  await ben.store.write(id, [
    Write(EntryType.expense, 'ben-Taxi', {'note': 'paid in cash'}),
  ]);
  await ben.sync(id);
  Network.isUp = true;
  await _agree(anna, ben, id);
  final taxi = _titled(await anna.group('Winter trip'), 'Taxi home')!;
  expect(taxi.entry.payload['note'], 'paid in cash');

  _step('C3 Ben deletes what Anna edits');
  Network.isUp = false;
  await anna.store.write(id, [
    Write(EntryType.expense, 'ben-Boat', {'title': 'Boat to the island'}),
  ]);
  await ben.store.write(id, [
    const Write.delete(EntryType.expense, 'ben-Boat'),
  ]);
  await ben.sync(id);
  Network.isUp = true;
  await anna.tap(l.keepDeleted);
  await _agree(anna, ben, id);
  expect((await ben.group(id)).item('ben-Boat'), isNull);
}

/// Scenario D: rights, tried directly at the server.
Future<void> _rights(Phone anna, (OtherPhone, String) trip) async {
  final (ben, id) = trip;
  final l = anna.l;
  final denied = throwsA(isA<SyncAccessDenied>());

  _step('D1 a stranger who knows the id of the group');
  final stranger = await OtherPhone.turnOn('stranger');
  expect((await stranger.sharing.join('ABCDEFGHJKMN')).$1, CodeStatus.invalid);
  await expectLater(stranger.cloud.pull(id, 0), denied);
  await expectLater(
    stranger.cloud.push(id, [
      const PushOp(
        opId: '00000000-0000-4000-8000-000000000001',
        type: 'expense',
        id: 'ben-Taxi',
        baseVersion: 1,
        deleted: true,
        payload: {},
      ),
    ]),
    denied,
  );
  await expectLater(stranger.cloud.createInvite(id), denied);

  _step('D2 a member who is not the owner');
  await expectLater(ben.cloud.deleteGroup(id), denied);

  _step('D3 Anna removes Ben');
  final invite = await anna.newInvite(id);
  await anna.tap(find.byTooltip(l.groupSettings));
  await anna.scrollTo('Ben');
  await anna.tap('Ben');
  await anna.tap(l.removeFromGroup);
  await anna.see(l.removed('Ben'));
  await expectLater(ben.cloud.pull(id, 0), denied);
  await ben.store.write(id, [
    Write(EntryType.expense, 'ben-Taxi', {'title': 'Changed afterwards'}),
  ]);
  await ben.sync(id);
  expect((await ben.store.group(id))!.syncState, GroupSyncState.removed);
  final group = await anna.group('Winter trip');
  expect(_titled(group, 'Taxi home'), isNotNull);
  expect(_sum(group), 0);

  _step('D4 an invitation that was revoked');
  await anna.cloud.revokeInvite(id, invite.id);
  expect((await stranger.sharing.join(invite.code!)).$1, CodeStatus.revoked);
  await anna.backToStart();
}

/// Scenario B: a shared flat, only on this phone.
Future<void> _flat(Phone anna) async {
  final l = anna.l;
  _step('B1 a second group');
  await anna.confirm();
  await anna.type(find.widgetWithText(TextField, l.groupName), 'Flat');
  await anna.type(find.widgetWithText(TextField, l.personNumber(2)), 'Jo');
  FocusManager.instance.primaryFocus?.unfocus();
  await anna.settle();
  await anna.confirm();
  await anna.see(l.noExpenses);

  _step('B2 the rent, every month');
  await anna.confirm();
  await anna.digits('900');
  await anna.tap(l.repeat);
  await anna.tap(l.everyMonths(1));
  await anna.confirm();
  var flat = await anna.group('Flat');
  expect(flat.recurring, hasLength(1));
  expect(flat.expenses, hasLength(1));
  final (me, jo) = (_idOf(flat, 'Anna'), _idOf(flat, 'Jo'));
  expect(flat.balance(me), 45000);

  _step('B3 somebody moves in');
  await anna.tap(find.byTooltip(l.groupSettings));
  await anna.tap(l.addPerson);
  await anna.type(find.byType(TextField).last, 'Mia');
  await anna.tap(find.widgetWithText(TextButton, l.save));
  await anna.see('Mia');
  await anna.back();
  expect((await anna.group('Flat')).balance(me), 45000);

  _step('B4 an expense is corrected');
  await anna.confirm();
  await anna.digits('30');
  await anna.type(find.byType(TextField).first, 'Cleaning');
  FocusManager.instance.primaryFocus?.unfocus();
  await anna.settle();
  await anna.confirm();
  await anna.scrollTo('Cleaning');
  await anna.tap('Cleaning');
  await anna.confirm();
  await anna.tester.longPress(find.byIcon(Icons.backspace_outlined));
  await anna.settle();
  await anna.digits('36');
  await anna.confirm();
  await anna.back();
  flat = await anna.group('Flat');
  expect(flat.balance(jo), -46200);

  _step('B5 a part is paid back, then the rest');
  await anna.tap(l.settleUp);
  await anna.tap(l.partOfIt);
  await anna.tester.longPress(find.byIcon(Icons.backspace_outlined));
  await anna.settle();
  await anna.digits('100');
  await anna.confirm();
  flat = await anna.group('Flat');
  expect(flat.balance(me), 47400 - 10000);
  for (var i = 0; i < 2; i++) {
    await anna.tap(l.markPaid);
  }
  await anna.see(l.allSettled);
  await anna.back();

  _step('B6 the history');
  await anna.tap(find.byTooltip(l.groupSettings));
  await anna.scrollTo(l.history);
  await anna.tap(l.history);
  await anna.see(l.historyUpdated('Anna', l.quoted('Cleaning')));
  flat = await anna.group('Flat');
  expect(flat.ledger.balances.values.every((v) => v == 0), isTrue);
  await anna.backToStart();
}
