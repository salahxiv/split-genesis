import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:split_genesis/app/providers.dart';
import 'package:split_genesis/core/money/split.dart';
import 'package:split_genesis/data/local_db.dart';
import 'package:split_genesis/data/rates.dart';
import 'package:split_genesis/data/store.dart';
import 'package:split_genesis/domain/models.dart';
import 'package:split_genesis/features/expenses/expense_detail_screen.dart';
import 'package:split_genesis/features/expenses/expense_editor_screen.dart';
import 'package:split_genesis/features/groups/group_screen.dart';
import 'package:split_genesis/features/groups/group_settings_screen.dart';
import 'package:split_genesis/features/sharing/invite_screen.dart';
import 'package:split_genesis/l10n/app_localizations.dart';
import 'package:split_genesis/sync/sync_engine.dart';
import 'package:split_genesis/sync/sync_server.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../sync/fake_server.dart';
import 'fake_cloud.dart';
import 'harness.dart';

/// What people do most, from the first tap to what is stored.
void main() {
  sqfliteFfiInit();
  final l = lookupAppLocalizations(const Locale('de'));

  Future<Json> payload(AppHarness app, String id) async =>
      (await app.group('rome')).item(id)!.entry.payload;

  Future<Entry> newest(AppHarness app) async {
    final known = {'hotel', 'dinner', 'taxi', 'pay'};
    return (await app.store.entries(
      'rome',
    )).singleWhere((e) => e.type == EntryType.expense && !known.contains(e.id));
  }

  group('expenses', () {
    testWidgets('opening and saving changes nothing', (tester) async {
      final app = await AppHarness.start(
        tester,
        prepare: (store) async {
          await romeTrip(store);
          await store.write('rome', [
            Write(
              EntryType.expense,
              'two',
              Expense(
                id: 'two',
                title: 'Boot',
                note: 'mit Anzahlung',
                amount: 10001,
                currency: 'EUR',
                date: DateTime(2026, 12, 23),
                payers: const {'anna': 4000, 'ben': 6001},
                mode: SplitMode.shares,
                inputs: const {'anna': 2, 'cem': 1},
                shares: const {'anna': 6667, 'cem': 3334},
              ).toJson(),
            ),
          ]);
        },
      );
      final before = await payload(app, 'two');
      await app.open(
        const ExpenseDetailScreen(groupId: 'rome', expenseId: 'two'),
      );
      await app.tap(l.edit);
      await app.tap(l.saveAmount(eur('100,01')));
      expect(find.byType(ExpenseEditorScreen), findsNothing);
      expect(await payload(app, 'two'), before);
    });

    testWidgets('deleting can be undone', (tester) async {
      final app = await AppHarness.start(tester, prepare: romeTrip);
      await app.open(const GroupScreen(groupId: 'rome'));
      final before = await app.group('rome');
      await tester.scrollUntilVisible(
        find.text('Hotel'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await app.tap('Hotel');
      await app.tap(find.byTooltip(l.delete));
      expect((await app.group('rome')).item('hotel'), isNull);
      await app.tap(l.undo);
      final after = await app.group('rome');
      expect(after.ledger.balances, before.ledger.balances);
      expect(
        after.item('hotel')!.entry.payload,
        before.item('hotel')!.entry.payload,
      );
    });

    testWidgets('several people paid', (tester) async {
      final app = await AppHarness.start(tester, prepare: romeTrip);
      await app.open(ExpenseEditorScreen(group: await app.group('rome')));
      for (final key in ['5', '0']) {
        await app.tap(key);
      }
      await app.tap(find.textContaining(l.paidYou));
      await app.tap(l.severalPaid);
      await app.type(find.byType(TextField).at(0), '20');
      expect(find.text(l.stillMissing(eur('30,00'))), findsOneWidget);
      await app.tap(find.text(l.theRest).at(1));
      await app.tap(l.done);
      await app.tap(l.saveAmount(eur('50,00')));
      expect((await newest(app)).payload['payers'], {
        'anna': 2000,
        'ben': 3000,
      });
    });

    testWidgets('closing asks before anything is lost', (tester) async {
      final app = await AppHarness.start(tester, prepare: romeTrip);
      await app.open(ExpenseEditorScreen(group: await app.group('rome')));
      await app.tap('5');
      await app.tap(find.byTooltip(l.close));
      await app.tap(l.cancel);
      expect(find.byType(ExpenseEditorScreen), findsOneWidget);
      await app.tap(find.byTooltip(l.close));
      await app.tap(l.discard);
      expect(find.byType(ExpenseEditorScreen), findsNothing);
      expect((await app.group('rome')).timeline, hasLength(4));
    });

    testWidgets('a foreign currency keeps the rate of the day', (tester) async {
      var online = true;
      final app = await AppHarness.start(
        tester,
        prepare: romeTrip,
        overrides: [
          ratesProvider.overrideWith(
            (ref) => Rates(
              ref.watch(storeProvider).db,
              client: MockClient(
                (_) async =>
                    online
                        ? http.Response(
                          '[{"date":"2026-12-24","base":"EUR",'
                          '"quote":"USD","rate":1.25}]',
                          200,
                        )
                        : http.Response('', 503),
              ),
            ),
          ),
        ],
      );
      await app.open(ExpenseEditorScreen(group: await app.group('rome')));
      for (final key in ['1', '0']) {
        await app.tap(key);
      }
      await app.tap('EUR');
      await app.type(find.byType(TextField).last, 'USD');
      await app.tap(find.textContaining('USD').last);
      expect(find.textContaining(eur('8,00')), findsOneWidget);
      await app.tap(find.textContaining('speichern'));
      final saved = (await newest(app)).payload;
      expect(saved['currency'], 'USD');
      expect((saved['rate'] as Map)['value'], '0.8');

      // Without a network the app asks instead of guessing.
      online = false;
      await app.open(ExpenseEditorScreen(group: await app.group('rome')));
      await app.tap('5');
      await app.tap('EUR');
      await app.type(find.byType(TextField).last, 'CHF');
      await app.tap(find.textContaining('CHF').last);
      expect(find.text(l.rateNotFound), findsOneWidget);
      await app.tap(l.enterRate);
      await app.type(find.byType(TextField).last, '1,05');
      await app.tap(l.save);
      expect(find.textContaining(eur('5,25')), findsOneWidget);
    });

    testWidgets('a repeating expense', (tester) async {
      final app = await AppHarness.start(tester, prepare: romeTrip);
      await app.open(ExpenseEditorScreen(group: await app.group('rome')));
      await app.tap('9');
      await app.tap(l.repeat);
      await app.tap(l.everyMonths(1));
      await app.tap(l.saveAmount(eur('9,00')));
      final rule = (await app.group('rome')).recurring.single;
      expect((rule.unit, rule.every), (RecurrenceUnit.month, 1));

      await app.open(const GroupSettingsScreen(groupId: 'rome'));
      await app.tap(find.byType(Switch));
      expect((await app.group('rome')).recurring.single.paused, isTrue);
    });
  });

  group('with other devices', () {
    /// Ben shared the trip from his phone.
    Future<(FakeServer, Store, SyncEngine)> ben() async {
      final server = FakeServer();
      final db = await LocalDb.open(
        factory: databaseFactoryFfiNoIsolate,
        path: inMemoryDatabasePath,
      );
      addTearDown(db.close);
      final store = Store(db);
      await romeTrip(store, me: 'ben');
      await store.setSyncState('rome', GroupSyncState.on);
      final engine = SyncEngine(store, await server.connect('ben'));
      await engine.sync('rome');
      return (server, store, engine);
    }

    testWidgets('joining with a link', (tester) async {
      final (server, _, _) = await ben();
      final cloud = await FakeCloud.connect(server, 'phone')
        ..invitedTo = 'rome';
      final app = await AppHarness.start(tester, cloud: cloud, settings: {});
      app.links.add(Uri.parse('splitgenesis://join/ABCD-EFGH-JKMN'));
      await tester.pumpAndSettle();
      expect(find.text(l.joinQuestion('Rom 2026')), findsOneWidget);
      expect(await app.store.groups(), isEmpty, reason: 'nobody agreed yet');
      await app.tap(find.widgetWithText(FilledButton, l.join));
      expect(find.text(l.whoAreYou), findsOneWidget);
      await app.tap('Cem');
      expect(find.text(l.youOwe(eur('70,17'))), findsOneWidget);
      expect(cloud.calls, contains('setMyMember cem'));
    });

    testWidgets('an expired invitation says so', (tester) async {
      final app = await AppHarness.start(
        tester,
        cloud: await FakeCloud.connect(FakeServer(), 'phone'),
      );
      app.links.add(Uri.parse('splitgenesis://join/ABCDEFGHJKMN'));
      await tester.pumpAndSettle();
      expect(find.text(l.codeExpired), findsOneWidget);
    });

    testWidgets('pulling down fetches what others added', (tester) async {
      final (server, benStore, benEngine) = await ben();
      final cloud = await FakeCloud.connect(server, 'phone');
      await server.addAccess('rome', 'phone');
      final app = await AppHarness.start(
        tester,
        cloud: cloud,
        prepare: (store) => store.addJoinedGroup('rome', myMemberId: 'anna'),
      );
      await app.sync();
      await app.open(const GroupScreen(groupId: 'rome'));
      await benStore.write('rome', [
        Write(EntryType.expense, 'hotel', {'title': 'Pension'}),
      ]);
      await benEngine.sync('rome');
      await app.sync();
      expect((await payload(app, 'hotel'))['title'], 'Hotel');
      await tester.fling(
        find.byType(CustomScrollView),
        const Offset(0, 400),
        1000,
      );
      await app.sync();
      expect((await payload(app, 'hotel'))['title'], 'Pension');
    });

    testWidgets('two people changed the same amount', (tester) async {
      final (server, benStore, benEngine) = await ben();
      final cloud = await FakeCloud.connect(server, 'phone');
      await server.addAccess('rome', 'phone');
      final app = await AppHarness.start(
        tester,
        cloud: cloud,
        prepare: (store) => store.addJoinedGroup('rome', myMemberId: 'anna'),
      );
      await app.sync();
      Json dinner(int amount) => {
        'amount': amount,
        'payers': {'ben': amount},
        'inputs': {'ben': amount},
        'shares': {'ben': amount},
      };
      await benStore.write('rome', [
        Write(EntryType.expense, 'dinner', dinner(7000)),
      ]);
      await benEngine.sync('rome');
      await app.store.write('rome', [
        Write(EntryType.expense, 'dinner', dinner(6000)),
      ]);
      await app.sync();
      await app.open(const GroupScreen(groupId: 'rome'));
      await app.picture('konflikt');
      expect((await payload(app, 'dinner'))['amount'], 7000);
      await app.tap(l.useMine);
      expect((await payload(app, 'dinner'))['amount'], 6000);
      expect((await app.group('rome')).conflicts, isEmpty);
      await app.sync();
      await benEngine.sync('rome');
      final theirs = (await benStore.entries(
        'rome',
      )).firstWhere((e) => e.id == 'dinner');
      expect(theirs.payload['amount'], 6000);
    });

    testWidgets('a lost session is explained and has a way out', (
      tester,
    ) async {
      final cloud = await FakeCloud.connect(FakeServer(), 'anna');
      cloud.problem = const SyncSignedOut();
      final app = await AppHarness.start(
        tester,
        cloud: cloud,
        prepare: (store) async {
          await romeTrip(store);
          await share(store, 'rome');
        },
      );
      await app.sync();
      await app.picture('abgemeldet');
      expect(find.text(l.signedOut), findsOneWidget);
      await app.tap(l.continueAsCopy);
      await app.tap(find.text(l.continueAsCopy).last);
      expect(find.text(l.signedOut), findsNothing);
      final copy = (await app.store.groups()).single;
      expect(copy.syncState, GroupSyncState.local);
      expect((await app.group(copy.id)).balance('anna'), isNot(0));
    });

    testWidgets('ending the access of somebody and their guests', (
      tester,
    ) async {
      final cloud = await FakeCloud.connect(FakeServer(), 'anna');
      cloud.devices = [
        FakeCloud.device('1', 'anna', isMe: true, isOwner: true),
        FakeCloud.device('2', 'ben', invitedBy: '1'),
        FakeCloud.device('3', 'cem', invitedBy: '2'),
      ];
      final app = await AppHarness.start(
        tester,
        cloud: cloud,
        prepare: romeTrip,
      );
      await share(app.store, 'rome');
      await app.open(const InviteScreen(groupId: 'rome'));
      await app.tap(find.text(l.remove).first);
      await app.tap(find.byType(CheckboxListTile));
      await app.picture('zugriff-beenden');
      await app.tap(find.text(l.remove).last);
      expect(cloud.calls, contains('removeAccess 2 true'));
    });
  });
}
