import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:split_genesis/app/providers.dart';
import 'package:split_genesis/app/settings.dart';
import 'package:split_genesis/core/money/exchange_rate.dart';
import 'package:split_genesis/core/money/split.dart';
import 'package:split_genesis/data/rates.dart';
import 'package:split_genesis/data/store.dart';
import 'package:split_genesis/domain/group_data.dart';
import 'package:split_genesis/domain/models.dart';
import 'package:split_genesis/features/expenses/expense_detail_screen.dart';
import 'package:split_genesis/features/expenses/expense_draft.dart';
import 'package:split_genesis/features/expenses/expense_editor_screen.dart';
import 'package:split_genesis/features/expenses/payers_screen.dart';
import 'package:split_genesis/features/expenses/recurring_service.dart';
import 'package:split_genesis/features/expenses/split_screen.dart';
import 'package:split_genesis/features/groups/group_editor_screen.dart';
import 'package:split_genesis/features/groups/group_screen.dart';
import 'package:split_genesis/features/groups/group_settings_screen.dart';
import 'package:split_genesis/features/groups/history_screen.dart';
import 'package:split_genesis/features/groups/overview_screen.dart';
import 'package:split_genesis/features/groups/why_screen.dart';
import 'package:split_genesis/features/settings/settings_screen.dart';
import 'package:split_genesis/features/settle/giro_code_screen.dart';
import 'package:split_genesis/features/settle/payment_editor_screen.dart';
import 'package:split_genesis/features/settle/settle_screen.dart';
import 'package:split_genesis/features/sharing/invite_screen.dart';
import 'package:split_genesis/features/sharing/join_screen.dart';
import 'package:split_genesis/features/sharing/who_are_you_screen.dart';
import 'package:split_genesis/l10n/app_localizations.dart';
import 'package:split_genesis/sync/sync_server.dart';
import 'package:split_genesis/widgets/common.dart';
import 'package:split_genesis/widgets/money_input.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../sync/fake_server.dart';
import 'fake_cloud.dart';
import 'harness.dart';

/// Nothing gets lost, nothing is entered twice, and nothing on the screen says
/// something that is not true.
void main() {
  sqfliteFfiInit();
  final l = lookupAppLocalizations(const Locale('de'));

  Future<Json> payload(AppHarness app, String id) async =>
      (await app.group('rome')).item(id)!.entry.payload;

  Iterable<Payment> payments(GroupData g) =>
      g.timeline.whereType<PaymentItem>().map((i) => i.payment);

  final save = find.descendant(
    of: find.byType(BottomAction).last,
    matching: find.byType(FilledButton),
  );

  /// The phone holds the rates of this client and nothing else.
  dynamic rates(MockClient client) => ratesProvider.overrideWith(
    (ref) => Rates(ref.watch(storeProvider).db, client: client),
  );
  http.Response usd() => http.Response(
    '[{"date":"2026-12-24","base":"EUR","quote":"USD","rate":1.25}]',
    200,
  );

  Expense abroad(String id, {ExchangeRate? rate, bool refund = false}) =>
      Expense(
        id: id,
        title: 'Museum',
        amount: 10000,
        currency: 'USD',
        rate: rate,
        date: DateTime(2026, 12, 23),
        payers: const {'anna': 10000},
        mode: SplitMode.exact,
        inputs: const {'ben': 10000},
        shares: const {'ben': 10000},
        isRefund: refund,
      );

  Future<void> add(Store store, Expense e) =>
      store.write('rome', [Write(EntryType.expense, e.id, e.toJson())]);

  /// Every new entry fails, as on a phone without any space left.
  Future<void> fill(Store store) => store.db.execute(
    'CREATE TRIGGER full BEFORE INSERT ON history '
    "BEGIN SELECT RAISE(ABORT, 'disk full'); END",
  );

  group('one tap, one entry', () {
    testWidgets('marking a transfer as paid twice', (tester) async {
      final app = await AppHarness.start(tester, prepare: romeTrip);
      await app.open(const SettleScreen(groupId: 'rome'));
      final button = tester.getCenter(find.text(l.markPaid).first);
      await tester.tapAt(button);
      await tester.tapAt(button);
      // The next transfer has moved up under the finger by now.
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tapAt(button);
      await tester.pumpAndSettle();
      final all = payments(await app.group('rome')).toList();
      expect(all, hasLength(2));
      final added = all.firstWhere((p) => p.id != 'pay');
      expect((added.from, added.to, added.amount), ('cem', 'anna', 7017));
      await app.tap(l.markPaid);
      expect(find.text(l.allSettled), findsOneWidget);
    });

    testWidgets('a second tap while a large group is being read', (
      tester,
    ) async {
      final app = await AppHarness.start(
        tester,
        open: _LargeStore.new,
        prepare: romeTrip,
      );
      await tester.pump(const Duration(seconds: 2));
      await app.open(const SettleScreen(groupId: 'rome'));
      final button = tester.getCenter(find.text(l.markPaid).first);
      await tester.tapAt(button);
      for (var i = 0; i < 9; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      await tester.tapAt(button);
      for (var i = 0; i < 3; i++) {
        await tester.pump(const Duration(seconds: 1));
      }
      final all = await tester.runAsync(() => app.group('rome'));
      expect(payments(all!), hasLength(2));
      await app.tap(l.markPaid);
      await tester.pump(const Duration(seconds: 2));
      expect(find.text(l.allSettled), findsOneWidget);
    });

    testWidgets('a payment is not offered again if reading fails', (
      tester,
    ) async {
      late _BrokenStore store;
      final app = await AppHarness.start(
        tester,
        open: (db) => store = _BrokenStore(db),
        prepare: romeTrip,
      );
      await app.open(const SettleScreen(groupId: 'rome'));
      store.broken = true;
      await app.tap(l.markPaid);
      expect(find.text(l.markPaid), findsNothing);
      expect(find.text(l.loadError), findsOneWidget);
      store.broken = false;
      await app.tap(l.tryAgain);
      expect(find.text(l.markPaid), findsOneWidget);
      expect(payments(await app.group('rome')), hasLength(2));
    });

    testWidgets('saving a payment twice closes one screen', (tester) async {
      final app = await AppHarness.start(
        tester,
        open: _SlowStore.new,
        prepare: romeTrip,
      );
      await app.open(const SettleScreen(groupId: 'rome'));
      await app.tap(l.partOfIt);
      final button = tester.getCenter(save);
      await tester.tapAt(button);
      await tester.tapAt(button);
      await tester.pumpAndSettle();
      expect(find.byType(PaymentEditorScreen), findsNothing);
      expect(find.byType(SettleScreen), findsOneWidget);
      final added = payments(
        await app.group('rome'),
      ).firstWhere((p) => p.id != 'pay');
      expect((added.from, added.to, added.amount), ('cem', 'anna', 7017));
    });

    testWidgets('deciding a conflict twice', (tester) async {
      final app = await AppHarness.start(
        tester,
        prepare: (store) async {
          await romeTrip(store);
          for (final id in ['dinner', 'hotel']) {
            final seen =
                (await store.entry('rome', EntryType.expense, id))!.payload;
            for (final amount in [9000, 6000]) {
              await store.write('rome', [
                Write(EntryType.expense, id, {
                  'amount': amount,
                  'payers': {'ben': amount},
                  'inputs': {'ben': amount},
                  'shares': {'ben': amount},
                }, basedOn: seen),
              ]);
            }
          }
        },
      );
      expect((await app.group('rome')).conflicts, hasLength(2));
      await app.open(const GroupScreen(groupId: 'rome'));
      final button = tester.getCenter(find.text(l.useMine));
      await tester.tapAt(button);
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tapAt(button);
      await tester.pumpAndSettle();
      expect((await app.group('rome')).conflicts, hasLength(1));
      await app.tap(l.useMine);
      expect((await app.group('rome')).conflicts, isEmpty);
    });

    testWidgets('creating a group twice', (tester) async {
      final app = await AppHarness.start(tester);
      await app.open(const GroupEditorScreen());
      await app.type(find.widgetWithText(TextField, l.groupName), 'WG');
      final button = tester.getCenter(save);
      await tester.tapAt(button);
      await tester.tapAt(button);
      await tester.pumpAndSettle();
      expect(await app.store.groups(), hasLength(1));
    });

    testWidgets('bringing back a deleted entry twice', (tester) async {
      final app = await AppHarness.start(
        tester,
        prepare: (store) async {
          await romeTrip(store);
          await store.write('rome', [
            for (final id in ['hotel', 'dinner'])
              Write.delete(EntryType.expense, id),
          ]);
        },
      );
      await app.open(const TrashScreen(groupId: 'rome'));
      final button = tester.getCenter(find.text(l.restore).first);
      await tester.tapAt(button);
      for (
        var i = 0;
        i < 9 && find.text(l.restore).evaluate().length != 1;
        i++
      ) {
        await tester.pump(const Duration(milliseconds: 20));
      }
      expect(find.text(l.restore), findsOneWidget);
      await tester.tapAt(button);
      await tester.pumpAndSettle();
      expect((await app.group('rome')).timeline, hasLength(3));
      await app.tap(l.restore);
      expect(find.text(l.trashEmpty), findsOneWidget);
    });
  });

  group('what was entered stays', () {
    testWidgets('a link while an expense is being entered', (tester) async {
      final server = FakeServer();
      final ben = await server.connect('ben');
      await ben.createGroup('trip', 'ben');
      final cloud = await FakeCloud.connect(server, 'phone')
        ..invitedTo = 'trip';
      final app = await AppHarness.start(
        tester,
        cloud: cloud,
        prepare: romeTrip,
      );
      await app.open(ExpenseEditorScreen(group: await app.group('rome')));
      await app.tap('5');
      app.links.add(Uri.parse('splitgenesis://join/ABCDEFGHJKMN'));
      await tester.pumpAndSettle();
      await app.tap(find.widgetWithText(FilledButton, l.join));
      expect(find.byType(JoinScreen), findsNothing);
      expect(find.byType(WhoAreYouScreen), findsOneWidget);
      await app.back();
      expect(find.byType(GroupScreen), findsOneWidget);
      await app.back();
      expect(find.text(l.saveAmount(eur('5,00'))), findsOneWidget);
    });

    testWidgets('closing every form asks first', (tester) async {
      final app = await AppHarness.start(tester, prepare: romeTrip);
      final g = await app.group('rome');

      Future<void> close(Type screen) async {
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(find.text(l.discardTitle), findsOneWidget, reason: '$screen');
        await app.tap(l.cancel);
        expect(find.byType(screen), findsOneWidget);
        await app.tap(find.byTooltip(l.close));
        await app.tap(l.discard);
        expect(find.byType(screen), findsNothing);
      }

      // Only a note, no amount and no title.
      await app.open(ExpenseEditorScreen(group: g));
      await app.tap(find.byIcon(Icons.notes));
      await app.type(find.byType(TextField).last, 'Anzahlung');
      await app.tap(find.text(l.save).last);
      await close(ExpenseEditorScreen);

      await app.open(
        PaymentEditorScreen(group: g, existing: g.item('pay')! as PaymentItem),
      );
      await app.tap('5');
      await close(PaymentEditorScreen);

      await app.open(const GroupEditorScreen());
      await app.type(find.widgetWithText(TextField, l.groupName), 'WG');
      await close(GroupEditorScreen);

      // Nothing was entered, so nobody asks.
      for (final screen in [
        ExpenseEditorScreen(group: g),
        PaymentEditorScreen(group: g),
        const GroupEditorScreen(),
      ]) {
        await app.open(screen);
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(find.byType(screen.runtimeType), findsNothing);
      }
    });

    testWidgets('a phone without space says so and tries again', (
      tester,
    ) async {
      final app = await AppHarness.start(tester, prepare: romeTrip);
      final g = await app.group('rome');
      for (final screen in [
        ExpenseEditorScreen(group: g),
        PaymentEditorScreen(group: g),
        const GroupEditorScreen(),
      ]) {
        await app.open(screen);
        if (screen is GroupEditorScreen) {
          await app.type(find.widgetWithText(TextField, l.groupName), 'WG');
        } else {
          await app.tap('5');
        }
        await fill(app.store);
        await app.tap(save);
        expect(find.text(l.notSaved), findsOneWidget);
        expect(find.byType(screen.runtimeType), findsOneWidget);
        await app.store.db.execute('DROP TRIGGER full');
        await app.tap(save);
        expect(find.byType(screen.runtimeType), findsNothing);
        if (screen is GroupEditorScreen) await app.back();
      }
      expect((await app.group('rome')).timeline, hasLength(6));
    });

    testWidgets('leaving with something the others never got', (tester) async {
      final server = FakeServer();
      final cloud = await FakeCloud.connect(server, 'phone');
      final app = await AppHarness.start(
        tester,
        cloud: cloud,
        prepare: (store) async {
          await romeTrip(store);
          await share(store, 'rome');
        },
      );
      await app.sync();
      cloud.problem = const SyncUnavailable('no network');
      await add(
        app.store,
        Expense(
          id: 'offline',
          amount: 8000,
          currency: 'EUR',
          date: DateTime(2026, 12, 24),
          payers: const {'anna': 8000},
          mode: SplitMode.exact,
          inputs: const {'ben': 8000},
          shares: const {'ben': 8000},
        ),
      );
      await app.open(const GroupSettingsScreen(groupId: 'rome'));
      await tester.scrollUntilVisible(find.text(l.leaveGroup), 200);
      await app.tap(l.leaveGroup);
      // Back online. Meanwhile somebody has taken her access away.
      cloud.problem = null;
      await server.removeAccess('rome', 'phone');
      await app.tap(find.text(l.leave).last);
      expect(find.text(l.leaveUnsent(1)), findsOneWidget);
      await app.tap(l.cancel);
      expect((await app.group('rome')).item('offline'), isNotNull);
      // The same goes for the way that is left without access.
      await app.tap(l.deleteGroup);
      expect(find.textContaining(l.leaveUnsent(1)), findsOneWidget);
    });

    testWidgets('leaving while something is still being entered', (
      tester,
    ) async {
      final cloud = await FakeCloud.connect(FakeServer(), 'phone');
      final app = await AppHarness.start(
        tester,
        cloud: cloud,
        prepare: (store) async {
          await romeTrip(store);
          await share(store, 'rome');
        },
      );
      await app.sync();
      cloud.duringLeave = () async {
        cloud.duringLeave = null;
        await add(app.store, abroad('late'));
      };
      await app.open(const GroupSettingsScreen(groupId: 'rome'));
      await tester.scrollUntilVisible(find.text(l.leaveGroup), 200);
      await app.tap(l.leaveGroup);
      await app.tap(find.text(l.leave).last);
      expect(find.text(l.leaveUnsent(1)), findsOneWidget);
      await app.tap(l.cancel);
      final rome = await app.group('rome');
      expect(rome.item('late'), isNotNull);
      // Leaving cannot be taken back, and the group does not hide that.
      expect(rome.row.syncState, GroupSyncState.removed);
      expect(find.text(l.deleteGroup), findsOneWidget);
    });

    testWidgets('something new while the deletion is being confirmed', (
      tester,
    ) async {
      final app = await AppHarness.start(
        tester,
        prepare: (store) async {
          await romeTrip(store);
          await store.setSyncState('rome', GroupSyncState.removed);
        },
      );
      final unsent = await app.store.unsentCount('rome');
      await app.open(const GroupSettingsScreen(groupId: 'rome'));
      await tester.scrollUntilVisible(find.text(l.deleteGroup), 200);
      await app.tap(l.deleteGroup);
      await add(app.store, abroad('late'));
      await tester.pumpAndSettle();
      await app.tap(l.delete);
      expect(find.text(l.leaveUnsent(unsent + 1)), findsOneWidget);
      await app.tap(l.delete);
      expect(await app.store.group('rome'), isNull);
    });

    testWidgets('a link while a group is being left', (tester) async {
      final cloud = await FakeCloud.connect(FakeServer(), 'phone')
        ..invitedTo = 'trip';
      final app = await AppHarness.start(
        tester,
        cloud: cloud,
        prepare: (store) async {
          await romeTrip(store);
          await share(store, 'rome');
        },
      );
      await app.sync();
      final answer = Completer<void>();
      cloud.duringLeave = () => answer.future;
      await app.tap('Rom 2026');
      await app.tap(find.byTooltip(l.groupSettings));
      await tester.scrollUntilVisible(find.text(l.leaveGroup), 200);
      await app.tap(l.leaveGroup);
      await app.tap(find.text(l.leave).last);
      app.links.add(Uri.parse('splitgenesis://join/ABCDEFGHJKMN'));
      await tester.pumpAndSettle();
      answer.complete();
      await tester.pumpAndSettle();
      expect(await app.store.group('rome'), isNull);
      expect(find.byType(JoinScreen), findsOneWidget);
      await app.back();
      expect(find.byType(OverviewScreen), findsOneWidget);
    });

    testWidgets('joining again while the group is still being left', (
      tester,
    ) async {
      final cloud = await FakeCloud.connect(FakeServer(), 'phone')
        ..invitedTo = 'rome';
      final app = await AppHarness.start(
        tester,
        cloud: cloud,
        prepare: (store) async {
          await romeTrip(store);
          await share(store, 'rome');
        },
      );
      await app.sync();
      final answer = Completer<void>();
      cloud.duringLeave = () => answer.future;
      final sharing = app.container.read(sharingProvider)!;
      final left = sharing.leave('rome');
      await tester.pumpAndSettle();
      final joined = sharing.join('ABCDEFGHJKMN');
      await tester.pumpAndSettle();
      answer.complete();
      await tester.pumpAndSettle();
      expect(await left, 0);
      expect((await joined).$2, 'rome');
      expect((await app.group('rome')).row.syncState, GroupSyncState.on);
    });

    testWidgets('a link while the groups become own copies', (tester) async {
      final cloud = await FakeCloud.connect(FakeServer(), 'anna')
        ..problem = const SyncSignedOut();
      final answer = Completer<void>();
      final app = await AppHarness.start(
        tester,
        cloud: cloud,
        open: (db) => _WaitingStore(db, answer.future),
        prepare: (store) async {
          await romeTrip(Store(store.db));
          await share(store, 'rome');
        },
      );
      await app.sync();
      await app.tap('Rom 2026');
      await app.tap(l.continueAsCopy);
      await app.tap(find.text(l.continueAsCopy).last);
      app.links.add(Uri.parse('splitgenesis://join/ABCDEFGHJKMN'));
      await tester.pumpAndSettle();
      answer.complete();
      await tester.pumpAndSettle();
      expect((await app.store.groups()).single.syncState, GroupSyncState.local);
      expect(find.byType(JoinScreen), findsOneWidget);
      await app.back();
      expect(find.byType(OverviewScreen), findsOneWidget);
    });

    testWidgets('leaving a group keeps the expense that is open below', (
      tester,
    ) async {
      final app = await AppHarness.start(
        tester,
        prepare: (store) async {
          await romeTrip(store);
          await store.createGroup(
            id: 'flat',
            myMemberId: 'jo',
            writes: [
              Write(
                EntryType.group,
                'flat',
                const GroupInfo(
                  id: 'flat',
                  name: 'WG',
                  currency: 'EUR',
                ).toJson(),
              ),
              Write(
                EntryType.member,
                'jo',
                const Member(id: 'jo', name: 'Jo').toJson(),
              ),
            ],
          );
        },
      );
      await app.open(ExpenseEditorScreen(group: await app.group('rome')));
      await app.tap('5');
      unawaited(
        tester
            .state<NavigatorState>(find.byType(Navigator).first)
            .push(GroupScreen.route('flat')),
      );
      await tester.pumpAndSettle();
      await app.tap(find.byTooltip(l.groupSettings));
      await tester.scrollUntilVisible(find.text(l.deleteGroup), 200);
      await app.tap(l.deleteGroup);
      await app.tap(find.text(l.delete).last);
      expect(await app.store.group('flat'), isNull);
      expect(find.text(l.saveAmount(eur('5,00'))), findsOneWidget);
    });

    testWidgets('a link while an expense is being saved', (tester) async {
      final answer = Completer<http.Response>();
      final server = FakeServer();
      final app = await AppHarness.start(
        tester,
        cloud: await FakeCloud.connect(server, 'phone')
          ..invitedTo = 'trip',
        overrides: [rates(MockClient((_) => answer.future))],
        prepare: romeTrip,
      );
      await app.open(ExpenseEditorScreen(group: await app.group('rome')));
      await app.tap('8');
      await app.tap('EUR');
      await app.type(find.byType(TextField).last, 'USD');
      await app.tap(find.textContaining('USD').last);
      await tester.tap(save);
      await tester.pump(const Duration(milliseconds: 100));
      // Nothing can be changed any more, and nobody asks about closing.
      await tester.tap(find.byIcon(Icons.event), warnIfMissed: false);
      await tester.binding.handlePopRoute();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(DatePickerDialog), findsNothing);
      expect(find.text(l.discardTitle), findsNothing);
      app.links.add(Uri.parse('splitgenesis://join/ABCDEFGHJKMN'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      answer.complete(usd());
      await tester.pumpAndSettle();
      expect((await app.group('rome')).timeline, hasLength(5));
      expect(find.byType(JoinScreen), findsOneWidget);
      await app.back();
      expect(find.byType(ExpenseEditorScreen), findsNothing);
    });

    testWidgets('a second link while the first group arrives', (tester) async {
      final server = FakeServer();
      await (await server.connect('ben')).createGroup('trip', 'ben');
      final answer = Completer<void>();
      final cloud =
          await FakeCloud.connect(server, 'phone')
            ..invitedTo = 'trip'
            ..otherInvites['ZZZZZZZZZZZZ'] = 'WG'
            ..duringJoin = () => answer.future;
      final app = await AppHarness.start(tester, cloud: cloud);
      app.links.add(Uri.parse('splitgenesis://join/ABCDEFGHJKMN'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, l.join));
      await tester.pump();
      app.links.add(Uri.parse('splitgenesis://join/ZZZZZZZZZZZZ'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      answer.complete();
      await tester.pumpAndSettle();
      expect(find.text(l.joinQuestion('WG')), findsOneWidget);
      // The first group is below, nothing in between.
      await app.back();
      expect(find.byType(GroupScreen), findsOneWidget);
      expect(find.byType(WhoAreYouScreen), findsNothing);
      await app.back();
      expect(find.byType(OverviewScreen), findsOneWidget);
    });

    testWidgets('the same link twice', (tester) async {
      final app = await AppHarness.start(
        tester,
        cloud: await FakeCloud.connect(FakeServer(), 'phone')
          ..invitedTo = 'trip',
      );
      for (var i = 0; i < 2; i++) {
        app.links.add(Uri.parse('splitgenesis://join/ABCDEFGHJKMN'));
        await tester.pumpAndSettle();
      }
      await app.back();
      expect(find.byType(JoinScreen), findsNothing);
    });

    testWidgets('a link after another code was typed in', (tester) async {
      final cloud = await FakeCloud.connect(FakeServer(), 'phone')
        ..otherInvites['ZZZZZZZZZZZZ'] = 'WG';
      final app = await AppHarness.start(tester, cloud: cloud);
      app.links.add(Uri.parse('splitgenesis://join/ABCDEFGHJKMN'));
      await tester.pumpAndSettle();
      await app.type(find.byType(TextField), 'ZZZZZZZZZZZZ');
      await app.tap(save);
      expect(find.text(l.joinQuestion('WG')), findsOneWidget);
      cloud.invitedTo = 'trip';
      app.links.add(Uri.parse('splitgenesis://join/ABCDEFGHJKMN'));
      await tester.pumpAndSettle();
      expect(find.text(l.joinQuestion('Rom 2026')), findsOneWidget);
    });

    testWidgets('the button is never behind the keyboard', (tester) async {
      final app = await AppHarness.start(
        tester,
        cloud: await FakeCloud.connect(FakeServer(), 'phone'),
        prepare: romeTrip,
      );
      final draft = ExpenseDraft.create(await app.group('rome'));
      final several = ExpenseDraft.create(await app.group('rome'))
        ..setSeveralPayers();
      addTearDown(tester.view.resetViewInsets);
      const keyboard = 270.0;
      for (final (screen, sized) in [
        (const GroupEditorScreen(), const Size(390, 844)),
        (const GroupEditorScreen(), const Size(375, 667)),
        (const JoinScreen(), const Size(375, 667)),
        (const JoinScreen(), const Size(320, 568)),
        (SplitScreen(draft: draft..setMode(SplitMode.exact)), null),
        (PayersScreen(draft: several), null),
      ]) {
        if (sized != null) await app.resize(sized);
        await app.open(screen);
        await app.tap(find.byType(TextField).last);
        tester.view.viewInsets = FakeViewPadding(
          bottom: keyboard * tester.view.devicePixelRatio,
        );
        await tester.pumpAndSettle();
        final free =
            tester.view.physicalSize.height / tester.view.devicePixelRatio -
            keyboard;
        expect(
          tester.getBottomLeft(save).dy,
          lessThanOrEqualTo(free),
          reason: '$screen',
        );
        // What is being typed can still be seen.
        await tester.ensureVisible(find.byType(TextField).last);
        await tester.pumpAndSettle();
        expect(
          tester.getBottomLeft(find.byType(TextField).last).dy,
          lessThan(tester.getTopLeft(save).dy),
          reason: '$screen',
        );
        tester.view.resetViewInsets();
        await tester.pumpAndSettle();
        await app.back();
      }
    });

    testWidgets('scrolling closes the keyboard of a new group', (tester) async {
      final app = await AppHarness.start(tester);
      await app.resize(const Size(568, 320));
      await app.open(const GroupEditorScreen());
      await app.tap(find.byType(TextField).first);
      expect(tester.testTextInput.isVisible, isTrue);
      await tester.drag(find.byType(ListView), const Offset(0, -100));
      await tester.pumpAndSettle();
      expect(tester.testTextInput.isVisible, isFalse);
    });

    testWidgets('the title keeps its keyboard on a phone on its side', (
      tester,
    ) async {
      final app = await AppHarness.start(tester, prepare: romeTrip);
      await app.resize(const Size(844, 390));
      await app.open(ExpenseEditorScreen(group: await app.group('rome')));
      final title = find.widgetWithText(TextField, l.whatFor);
      await app.tap(title);
      await tester.enterText(find.byType(TextField), 'Tax');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      await app.tap('8');
      await app.tap(find.byType(TextField));
      expect(tester.testTextInput.isVisible, isTrue);
      expect(find.byType(NumberPad), findsNothing);
    });

    testWidgets('typing while a group is being created', (tester) async {
      final answer = Completer<void>();
      final app = await AppHarness.start(
        tester,
        open: (db) => _WaitingStore(db, answer.future),
      );
      await app.open(const GroupEditorScreen());
      await app.type(find.widgetWithText(TextField, l.groupName), 'WG');
      expect(tester.testTextInput.hasAnyClients, isTrue);
      await tester.tap(save);
      await tester.pump();
      await tester.pump();
      expect(tester.testTextInput.hasAnyClients, isFalse);
      answer.complete();
      await tester.pumpAndSettle();
      expect((await app.store.groups()), hasLength(1));
    });

    testWidgets('a wrong number stays visible in a long list', (tester) async {
      final app = await AppHarness.start(
        tester,
        prepare: (store) async {
          await romeTrip(store);
          await store.write('rome', [
            for (var i = 0; i < 40; i++)
              Write(
                EntryType.member,
                'm$i',
                Member(id: 'm$i', name: 'Person $i').toJson(),
              ),
          ]);
        },
      );
      final draft = ExpenseDraft.create(await app.group('rome'))
        ..setSeveralPayers();
      await app.open(PayersScreen(draft: draft));
      await app.type(find.byType(TextField).first, '1,2,3');
      expect(find.text(l.notANumber), findsOneWidget);
      FocusManager.instance.primaryFocus?.unfocus();
      final list = find.byType(ListView);
      await tester.drag(list, const Offset(0, -2500));
      await tester.pumpAndSettle();
      expect(find.text(l.notANumber), findsNothing);
      await tester.drag(list, const Offset(0, 2500));
      await tester.pumpAndSettle();
      expect(find.text('1,2,3'), findsOneWidget);
      expect(find.text(l.notANumber), findsOneWidget);
    });

    testWidgets('a former member who paid stays while it is corrected', (
      tester,
    ) async {
      final app = await AppHarness.start(
        tester,
        prepare: (store) async {
          await romeTrip(store);
          await store.write('rome', [
            const Write(EntryType.expense, 'dinner', {
              'amount': 6000,
              'payers': {'ben': 4000, 'cem': 2000},
              'inputs': {'anna': 6000},
              'shares': {'anna': 6000},
            }),
            const Write(EntryType.member, 'cem', {'removed': true}),
          ]);
        },
      );
      final g = await app.group('rome');
      await app.open(
        ExpenseEditorScreen(
          group: g,
          existing: g.item('dinner')! as ExpenseItem,
        ),
      );
      await app.tap(find.textContaining(l.paidMany));
      final field = find.descendant(
        of: find.byKey(const ValueKey('cem')),
        matching: find.byType(TextField),
      );
      for (final text in ['12,345', '', '20,00']) {
        await app.type(field, text);
        expect(field, findsOneWidget, reason: text);
        // Nobody writes into the field while it is being corrected.
        expect(tester.widget<TextField>(field).controller!.text, text);
      }
      await app.tap(save);
      expect(find.byType(PayersScreen), findsNothing);
      await app.tap(save);
      expect((await payload(app, 'dinner'))['payers'], {
        'ben': 4000,
        'cem': 2000,
      });
    });

    testWidgets('joining on a phone without space', (tester) async {
      final server = FakeServer();
      final ben = await server.connect('ben');
      await ben.createGroup('trip', 'ben');
      final app = await AppHarness.start(
        tester,
        cloud: await FakeCloud.connect(server, 'phone')
          ..invitedTo = 'trip',
      );
      await app.store.db.execute(
        'CREATE TRIGGER full BEFORE INSERT ON groups '
        "BEGIN SELECT RAISE(ABORT, 'disk full'); END",
      );
      await app.open(const JoinScreen(code: 'ABCDEFGHJKMN'));
      await app.tap(find.widgetWithText(FilledButton, l.join));
      expect(find.text(l.notSaved), findsOneWidget);
      await app.store.db.execute('DROP TRIGGER full');
      await app.tap(find.widgetWithText(FilledButton, l.join));
      expect(find.byType(JoinScreen), findsNothing);
    });

    testWidgets('no space, and the screen is already closed', (tester) async {
      final server = FakeServer();
      await (await server.connect('ben')).createGroup('trip', 'ben');
      final answer = Completer<void>();
      final app = await AppHarness.start(
        tester,
        cloud:
            await FakeCloud.connect(server, 'phone')
              ..invitedTo = 'trip'
              ..duringJoin = () => answer.future,
      );
      await app.store.db.execute(
        'CREATE TRIGGER full BEFORE INSERT ON groups '
        "BEGIN SELECT RAISE(ABORT, 'disk full'); END",
      );
      await app.open(const JoinScreen(code: 'ABCDEFGHJKMN'));
      await tester.tap(find.widgetWithText(FilledButton, l.join));
      await tester.pump();
      tester.state<NavigatorState>(find.byType(Navigator).first).pop();
      for (var i = 0; i < 3; i++) {
        await tester.pump(const Duration(seconds: 1));
      }
      expect(find.byType(JoinScreen, skipOffstage: false), findsNothing);
      answer.complete();
      await tester.pumpAndSettle();
      expect(find.byType(JoinScreen), findsNothing);
      expect(find.text(l.notSaved), findsOneWidget);
    });

    testWidgets('a note never covers the number pad', (tester) async {
      final app = await AppHarness.start(tester, prepare: romeTrip);
      await app.open(const GroupScreen(groupId: 'rome'));
      Future<void> pay() async {
        await app.tap(l.settleUp);
        await app.tap(l.markPaid);
        expect(find.text(l.undo), findsOneWidget);
        await app.back();
      }

      await pay();
      await app.tap(l.addExpense);
      expect(find.text(l.undo), findsNothing);
      await app.back();
      // Nobody has to put it away either.
      await pay();
      await tester.pumpAndSettle(const Duration(seconds: 10));
      expect(find.text(l.undo), findsNothing);
    });

    testWidgets('undoing the deletion of a payment', (tester) async {
      final app = await AppHarness.start(tester, prepare: romeTrip);
      final g = await app.group('rome');
      await app.open(
        PaymentEditorScreen(group: g, existing: g.item('pay')! as PaymentItem),
      );
      // Meanwhile somebody corrects it on another phone.
      await app.store.write('rome', [
        Write(EntryType.payment, 'pay', {'amount': 8000}),
      ]);
      await app.tap(find.byTooltip(l.delete));
      await app.tap(l.undo);
      expect((await payload(app, 'pay'))['amount'], 8000);
    });

    testWidgets('changes of others while a form is open', (tester) async {
      final app = await AppHarness.start(tester, prepare: romeTrip);
      final g = await app.group('rome');
      for (final (id, type, screen) in [
        (
          'hotel',
          EntryType.expense,
          ExpenseEditorScreen(
            group: g,
            existing: g.item('hotel')! as ExpenseItem,
          ),
        ),
        (
          'pay',
          EntryType.payment,
          PaymentEditorScreen(
            group: g,
            existing: g.item('pay')! as PaymentItem,
          ),
        ),
      ]) {
        await app.open(screen);
        await app.store.write('rome', [
          Write(type, id, {'note': 'von Ben'}),
        ]);
        await app.tap(find.byIcon(Icons.event));
        await app.tap('15');
        await app.tap('OK');
        await app.tap(save);
        final after = await payload(app, id);
        expect(after['date'], '2026-12-15');
        expect(after['note'], 'von Ben');
      }
    });

    testWidgets('renaming keeps the currency somebody else chose', (
      tester,
    ) async {
      final app = await AppHarness.start(tester, prepare: romeTrip);
      await app.open(const GroupSettingsScreen(groupId: 'rome'));
      await app.tap(l.groupName);
      await app.store.write('rome', [
        Write(EntryType.group, 'rome', {'currency': 'USD'}),
      ]);
      await app.type(find.byType(TextField), 'Rom');
      await app.tap(l.save);
      final info = (await app.group('rome')).info;
      expect((info.name, info.currency), ('Rom', 'USD'));
    });

    testWidgets('the currency is fixed by an expense that just arrived', (
      tester,
    ) async {
      final app = await AppHarness.start(
        tester,
        prepare: (store) async {
          await romeTrip(store);
          await store.write('rome', [
            for (final id in ['hotel', 'dinner', 'taxi'])
              Write.delete(EntryType.expense, id),
            const Write.delete(EntryType.payment, 'pay'),
          ]);
        },
      );
      await app.open(const GroupSettingsScreen(groupId: 'rome'));
      await app.tap('EUR');
      await app.store.write('rome', [
        const Write.restore(EntryType.expense, 'hotel'),
      ]);
      await app.type(find.byType(TextField).last, 'CHF');
      await app.tap(find.textContaining('CHF').last);
      expect((await app.group('rome')).currency, 'EUR');
    });
  });

  group('exchange rates', () {
    final stored = ExchangeRate(
      from: 'USD',
      to: 'EUR',
      value: '0.85',
      source: 'frankfurter',
      date: DateTime(2026, 12, 23),
    );

    testWidgets('choosing the same day keeps the rate', (tester) async {
      final app = await AppHarness.start(
        tester,
        overrides: [rates(MockClient((_) async => http.Response('', 503)))],
        prepare: (store) async {
          await romeTrip(store);
          await add(store, abroad('usd', rate: stored));
        },
      );
      final g = await app.group('rome');
      await app.open(
        ExpenseEditorScreen(group: g, existing: g.item('usd')! as ExpenseItem),
      );
      await app.tap(find.byIcon(Icons.event));
      await app.tap('OK');
      await app.tap('USD');
      await app.type(find.byType(TextField).last, 'USD');
      await app.tap(find.textContaining('USD').last);
      await app.tap(save);
      expect((await payload(app, 'usd'))['rate'], rateToJson(stored));
    });

    testWidgets('saving waits for the rate', (tester) async {
      final answer = Completer<http.Response>();
      final app = await AppHarness.start(
        tester,
        overrides: [rates(MockClient((_) => answer.future))],
        prepare: romeTrip,
      );
      await app.open(ExpenseEditorScreen(group: await app.group('rome')));
      await app.tap('8');
      await app.tap('EUR');
      await app.type(find.byType(TextField).last, 'USD');
      await app.tap(find.textContaining('USD').last);
      await tester.tap(save);
      await tester.pump(const Duration(milliseconds: 100));
      expect((await app.group('rome')).timeline, hasLength(4));
      answer.complete(usd());
      await tester.pumpAndSettle();
      final saved = (await app.group(
        'rome',
      )).expenses.firstWhere((e) => e.currency == 'USD');
      expect(saved.rate?.value, '0.8');
    });

    testWidgets('no rate for an entry is said on top of that entry', (
      tester,
    ) async {
      final app = await AppHarness.start(
        tester,
        overrides: [rates(MockClient((_) async => http.Response('', 503)))],
        prepare: (store) async {
          await romeTrip(store);
          await add(store, abroad('usd'));
        },
      );
      await app.open(const SettleScreen(groupId: 'rome'));
      await app.tap(l.fetchRates);
      expect(find.byType(ExpenseDetailScreen), findsOneWidget);
      expect(find.text(l.rateNotFound), findsOneWidget);
    });

    testWidgets('editing looks for a rate that is missing', (tester) async {
      final app = await AppHarness.start(
        tester,
        overrides: [rates(MockClient((_) async => usd()))],
        prepare: (store) async {
          await romeTrip(store);
          await add(store, abroad('usd'));
        },
      );
      final g = await app.group('rome');
      await app.open(const SettleScreen(groupId: 'rome'));
      expect(find.text(l.missingRates(1)), findsOneWidget);
      await app.open(
        ExpenseEditorScreen(group: g, existing: g.item('usd')! as ExpenseItem),
      );
      expect(find.text(l.rateNotFound), findsNothing);
      await app.tap(save);
      expect(((await payload(app, 'usd'))['rate'] as Map)['value'], '0.8');
    });

    testWidgets('a refund in another currency has one sign', (tester) async {
      final app = await AppHarness.start(
        tester,
        prepare: (store) async {
          await romeTrip(store);
          await add(store, abroad('usd', rate: stored, refund: true));
        },
      );
      await app.open(
        const ExpenseDetailScreen(groupId: 'rome', expenseId: 'usd'),
      );
      expect(find.textContaining(eur('−85,00')), findsOneWidget);
      await app.back();
      await app.open(const GroupScreen(groupId: 'rome'));
      final row = find.textContaining('−100,00');
      await tester.scrollUntilVisible(
        row,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(row, findsOneWidget);
    });
  });

  group('what the screens claim', () {
    Future<void> other(Store store, {required String payer}) async {
      const people = ['anna', 'jo'];
      final share = {people.firstWhere((p) => p != payer): 3000};
      await store.createGroup(
        id: 'flat',
        myMemberId: 'anna',
        writes: [
          Write(
            EntryType.group,
            'flat',
            const GroupInfo(id: 'flat', name: 'WG', currency: 'EUR').toJson(),
          ),
          for (final p in people)
            Write(EntryType.member, p, Member(id: p, name: p).toJson()),
          Write(
            EntryType.expense,
            'food',
            Expense(
              id: 'food',
              amount: 3000,
              currency: 'EUR',
              date: DateTime(2026, 12, 20),
              payers: {payer: 3000},
              mode: SplitMode.exact,
              inputs: share,
              shares: share,
            ).toJson(),
          ),
        ],
      );
    }

    testWidgets('money to get and money to pay are not mixed', (tester) async {
      await AppHarness.start(
        tester,
        prepare: (store) async {
          await romeTrip(store);
          await other(store, payer: 'jo');
        },
      );
      expect(find.text(l.totalGet(eur('107,83'))), findsOneWidget);
      expect(find.text(l.totalOwe(eur('30,00'))), findsOneWidget);
    });

    testWidgets('nobody is settled as long as the app does not know who', (
      tester,
    ) async {
      final app = await AppHarness.start(
        tester,
        cloud: await FakeCloud.connect(FakeServer(), 'phone'),
        prepare: (store) => romeTrip(store, me: null),
      );
      expect(find.text(l.allSettled), findsNothing);
      await app.open(const WhoAreYouScreen(groupId: 'rome'));
      final cloud = app.cloud! as FakeCloud;
      expect(
        cloud.calls.where((c) => c == 'access'),
        isEmpty,
        reason: 'a group on this phone is nobody else\'s business',
      );
    });

    testWidgets('nobody is settled as long as something does not count', (
      tester,
    ) async {
      final app = await AppHarness.start(
        tester,
        prepare: (store) async {
          await romeTrip(store);
          await store.write('rome', [
            for (final id in ['hotel', 'dinner', 'taxi'])
              Write.delete(EntryType.expense, id),
            const Write.delete(EntryType.payment, 'pay'),
          ]);
          await add(store, abroad('usd'));
        },
      );
      Future<void> nothingClaimed() async {
        for (final text in [l.youSettled, l.allSettled, l.noteSettled]) {
          expect(find.text(text), findsNothing);
        }
      }

      await nothingClaimed();
      for (final screen in [
        const GroupScreen(groupId: 'rome'),
        const SettleScreen(groupId: 'rome'),
      ]) {
        await app.open(screen);
        expect(find.text(l.missingRates(1)), findsOneWidget);
        await nothingClaimed();
        await app.back();
      }
      // Not in the explanation and not for a screen reader either.
      await app.open(const WhyScreen(groupId: 'rome', memberId: 'cem'));
      expect(find.text(l.memberUnsure('Cem')), findsOneWidget);
      await app.open(const WhyScreen(groupId: 'rome', memberId: 'anna'));
      expect(find.text(l.youUnsure), findsOneWidget);
      await app.back();
      await app.back();
      // An entry that a newer version of the app has written.
      await app.store.db.update('entries', {
        'payload': '{"amount":"x"}',
      }, where: "id = 'usd'");
      await app.store.setMyMember('rome', 'anna');
      await tester.pumpAndSettle();
      expect((await app.group('rome')).unreadable, 1);
      await nothingClaimed();
    });

    testWidgets('who pays is on the left, who gets on the right', (
      tester,
    ) async {
      final app = await AppHarness.start(tester, prepare: romeTrip);
      await app.open(const GroupScreen(groupId: 'rome'));
      final middle = tester.getSize(find.byType(GroupScreen)).width / 2;
      double at(String text) => tester.getCenter(find.text(text)).dx;
      expect(at(eur('107,83')), greaterThan(middle));
      expect(at(eur('37,66')), lessThan(middle));
      expect(at(eur('70,17')), lessThan(middle));
    });

    testWidgets('the overview says who gets and who pays', (tester) async {
      for (final (me, says, not) in [
        ('anna', l.noteGet, l.noteOwe),
        ('ben', l.noteOwe, l.noteGet),
      ]) {
        await AppHarness.start(
          tester,
          prepare: (store) => romeTrip(store, me: me),
        );
        expect(find.text(says), findsOneWidget, reason: me);
        expect(find.text(not), findsNothing, reason: me);
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('the QR code is for whoever gets the money', (tester) async {
      for (final (me, codes) in [('anna', 2), ('ben', 0)]) {
        final app = await AppHarness.start(
          tester,
          prepare: (store) => romeTrip(store, me: me),
        );
        await app.open(const SettleScreen(groupId: 'rome'));
        expect(find.text(l.showGiroCode), findsNWidgets(codes), reason: me);
        if (codes > 0) {
          await app.tap(l.showGiroCode);
          expect(find.byType(GiroCodeScreen), findsOneWidget);
        }
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('why saving is not possible yet', (tester) async {
      final app = await AppHarness.start(tester, prepare: romeTrip);
      await app.open(ExpenseEditorScreen(group: await app.group('rome')));
      await app.tap('5');
      await app.tap(find.textContaining(l.paidYou));
      await app.tap(l.severalPaid);
      await app.tap(l.done);
      await app.tap('0');
      expect(find.text(l.stillMissing(eur('45,00'))), findsOneWidget);
    });

    testWidgets('an amount that cannot be read', (tester) async {
      final app = await AppHarness.start(tester, prepare: romeTrip);
      await app.open(ExpenseEditorScreen(group: await app.group('rome')));
      for (final key in ['5', '0']) {
        await app.tap(key);
      }
      await app.tap(find.textContaining(l.paidYou));
      await app.tap(l.severalPaid);
      await app.type(find.byType(TextField).at(1), '12,345');
      expect(tester.widget<FilledButton>(save).onPressed, isNull);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text(l.notANumber), findsOneWidget);
      await app.type(find.byType(TextField).at(1), '');
      await app.tap(l.done);
      expect(find.text(l.saveAmount(eur('50,00'))), findsOneWidget);
    });

    testWidgets('somebody who left can come back', (tester) async {
      final app = await AppHarness.start(
        tester,
        prepare: (store) async {
          await romeTrip(store);
          await store.write('rome', [
            Write(
              EntryType.member,
              'dora',
              const Member(id: 'dora', name: 'Dora', removed: true).toJson(),
            ),
          ]);
        },
      );
      await app.open(const GroupSettingsScreen(groupId: 'rome'));
      await tester.scrollUntilVisible(find.text('Dora'), 200);
      await app.tap('Dora');
      await app.tap(l.bringBack);
      expect((await app.group('rome')).members['dora']!.removed, isFalse);
    });

    testWidgets('a language the app does not speak becomes English', (
      tester,
    ) async {
      final app = await AppHarness.start(tester, language: 'fr');
      await app.open(const SettingsScreen());
      expect(find.text('Settings'), findsOneWidget);
    });

    test('the currency follows the country, not the language', () {
      for (final (locale, currency) in const [
        (Locale('en', 'DE'), 'EUR'),
        (Locale('ar', 'DE'), 'EUR'),
        (Locale('de', 'CH'), 'CHF'),
        (Locale('en', 'US'), 'USD'),
        (Locale('en', 'GB'), 'GBP'),
        (Locale('tr', 'TR'), 'TRY'),
        (Locale('de'), 'EUR'),
        (Locale('en', 'XX'), 'EUR'),
      ]) {
        expect(currencyOf(locale), currency, reason: '$locale');
      }
    });
  });

  group('with a server', () {
    testWidgets('the group on the screen is the one that is joined', (
      tester,
    ) async {
      final server = FakeServer();
      await (await server.connect('ben')).createGroup('trip', 'ben');
      final waiting = <String, Completer<void>>{};
      final cloud =
          await FakeCloud.connect(server, 'phone')
            ..invitedTo = 'trip'
            ..otherInvites['ZZZZZZZZZZZZ'] = 'WG'
            ..duringPreview = (code) => (waiting[code] = Completer()).future;
      final app = await AppHarness.start(tester, cloud: cloud);
      await app.open(const JoinScreen());
      for (final code in ['ABCDEFGHJKMN', 'ZZZZZZZZZZZZ']) {
        await tester.enterText(find.byType(TextField), code);
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pump();
      }
      for (final code in ['ZZZZZZZZZZZZ', 'ABCDEFGHJKMN']) {
        waiting[code]?.complete();
        await tester.pump();
      }
      await tester.pumpAndSettle();
      expect(find.text(l.joinQuestion('Rom 2026')), findsOneWidget);
      await app.tap(find.widgetWithText(FilledButton, l.join));
      expect(cloud.calls, contains('redeemInvite ABCDEFGHJKMN'));
    });

    testWidgets('deleting on the server needs the session', (tester) async {
      final cloud = await FakeCloud.connect(FakeServer(), 'phone');
      final app = await AppHarness.start(
        tester,
        cloud: cloud,
        prepare: (store) async {
          await romeTrip(store);
          await share(store, 'rome');
        },
      );
      await app.sync();
      cloud.isSignedIn = false;
      await app.open(const SettingsScreen());
      await tester.scrollUntilVisible(find.text(l.deleteAccount), 200);
      await app.tap(l.deleteAccount);
      await app.tap(l.delete);
      expect(find.text(l.accountDeleted), findsNothing);
      expect(find.text(l.signedOutShort), findsOneWidget);
      expect((await app.group('rome')).isShared, isTrue);
    });

    testWidgets('deleting needs the session even if nothing was read yet', (
      tester,
    ) async {
      final server = FakeServer();
      final cloud = await FakeCloud.connect(server, 'phone');
      final app = await AppHarness.start(
        tester,
        cloud: cloud,
        prepare: romeTrip,
      );
      await app.store.setSyncState('rome', GroupSyncState.on);
      await cloud.createGroup('rome', 'anna');
      final ops = await app.store.takeOutbox('rome');
      await app.store.applyPushResults(
        'rome',
        ops,
        await cloud.push('rome', ops),
      );
      expect(await app.store.hasSharedGroups(), isTrue);
    });

    testWidgets('deleting needs the session if an answer was lost', (
      tester,
    ) async {
      final cloud = await FakeCloud.connect(FakeServer(), 'phone');
      final app = await AppHarness.start(
        tester,
        cloud: cloud,
        prepare: romeTrip,
      );
      await app.store.setSyncState('rome', GroupSyncState.on);
      expect(await app.store.hasSharedGroups(), isFalse);
      await cloud.createGroup('rome', 'anna');
      await cloud.push('rome', await app.store.takeOutbox('rome'));
      expect(await app.store.hasSharedGroups(), isTrue);
      // Joined, but the session ended before anything was fetched.
      await app.store.forgetGroup('rome');
      expect(await app.store.hasSharedGroups(), isFalse);
      await app.store.addJoinedGroup('trip');
      expect(await app.store.hasSharedGroups(), isTrue);
    });

    testWidgets('ending an access also ends the invitation on the screen', (
      tester,
    ) async {
      final cloud = await FakeCloud.connect(FakeServer(), 'anna');
      cloud.devices = [
        FakeCloud.device('1', 'anna', isMe: true, isOwner: true),
        FakeCloud.device('2', 'ben', invitedBy: '1'),
      ];
      final app = await AppHarness.start(
        tester,
        cloud: cloud,
        prepare: (store) async {
          await romeTrip(store);
          await share(store, 'rome');
        },
      );
      await app.open(const InviteScreen(groupId: 'rome'));
      await app.tap(l.createInvite);
      expect(find.text('ABCD-EFGH-JKMN'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text(l.remove).first,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await app.tap(find.text(l.remove).last);
      await app.tap(find.text(l.remove).last);
      expect(cloud.calls.last, 'access');
      expect(find.text(l.createInvite), findsOneWidget);
      expect(find.text(l.sendInvite), findsNothing);
    });

    testWidgets('repetitions continue at the start, but not without access', (
      tester,
    ) async {
      final now = DateTime.now();
      for (final state in [GroupSyncState.local, GroupSyncState.removed]) {
        final app = await AppHarness.start(
          tester,
          prepare: (store) async {
            await romeTrip(store);
            await store.write(
              'rome',
              RecurringService.start(
                Expense(
                  id: 'rent',
                  title: 'Miete',
                  amount: 900,
                  currency: 'EUR',
                  date: DateTime(now.year, now.month, now.day - 7),
                  payers: const {'anna': 900},
                  mode: SplitMode.exact,
                  inputs: const {'ben': 900},
                  shares: const {'ben': 900},
                ),
                RecurrenceUnit.week,
                1,
              ),
            );
            await store.setSyncState('rome', state);
          },
        );
        final rents = (await app.group(
          'rome',
        )).expenses.where((e) => e.title == 'Miete');
        expect(rents, hasLength(state == GroupSyncState.local ? 2 : 1));
        if (state == GroupSyncState.removed) {
          await app.open(const GroupSettingsScreen(groupId: 'rome'));
          expect(tester.widget<Switch>(find.byType(Switch)).onChanged, isNull);
        }
        await tester.pumpWidget(const SizedBox());
      }
    });
  });
}

/// A phone that is busy: writing takes a moment.
class _SlowStore extends Store {
  _SlowStore(super.db);

  @override
  Future<int> write(String groupId, List<Write> writes) async {
    await Future<void>.delayed(const Duration(milliseconds: 50));
    return super.write(groupId, writes);
  }
}

/// Reading takes longer than anybody waits before tapping again.
class _LargeStore extends Store {
  _LargeStore(super.db);

  @override
  Future<List<Entry>> entries(
    String groupId, {
    bool includeDeleted = false,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 1500));
    return super.entries(groupId, includeDeleted: includeDeleted);
  }
}

/// Reading fails as long as the test wants.
class _BrokenStore extends Store {
  _BrokenStore(super.db);

  var broken = false;

  @override
  Future<List<Entry>> entries(
    String groupId, {
    bool includeDeleted = false,
  }) async {
    if (broken) await db.rawQuery('SELECT * FROM nowhere');
    return super.entries(groupId, includeDeleted: includeDeleted);
  }
}

/// Some steps take as long as the test wants.
class _WaitingStore extends Store {
  _WaitingStore(super.db, this._until);

  final Future<void> _until;

  @override
  Future<void> createGroup({
    required String id,
    required List<Write> writes,
    String? myMemberId,
    DateTime? createdAt,
  }) async {
    await _until;
    await super.createGroup(id: id, writes: writes, myMemberId: myMemberId);
  }

  @override
  Future<String> continueAsCopy(String groupId) async {
    await _until;
    return super.continueAsCopy(groupId);
  }
}
