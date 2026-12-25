import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:split_genesis/features/settle/bank_details.dart';
import 'package:split_genesis/core/money/split.dart';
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
import 'package:split_genesis/features/groups/statistics_screen.dart';
import 'package:split_genesis/features/groups/welcome_screen.dart';
import 'package:split_genesis/features/groups/why_screen.dart';
import 'package:split_genesis/features/settings/privacy_screen.dart';
import 'package:split_genesis/features/settings/settings_screen.dart';
import 'package:split_genesis/features/settle/giro_code_screen.dart';
import 'package:split_genesis/features/settle/payment_editor_screen.dart';
import 'package:split_genesis/features/settle/settle_screen.dart';
import 'package:split_genesis/features/sharing/invite_screen.dart';
import 'package:split_genesis/features/sharing/join_screen.dart';
import 'package:split_genesis/features/sharing/who_are_you_screen.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../sync/fake_server.dart';
import 'fake_cloud.dart';
import 'harness.dart';

/// A group in which everything that needs a decision is open at once.
Future<void> _difficultTrip(Store store) async {
  await romeTrip(store);
  await store.write('rome', [
    Write(
      EntryType.member,
      'long',
      const Member(
        id: 'long',
        name: 'Maximiliane-Katharina von und zu Hohenlohe-Langenburg',
      ).toJson(),
    ),
    Write(
      EntryType.expense,
      'usd',
      Expense(
        id: 'usd',
        title: 'Museum',
        amount: 123456789,
        currency: 'USD',
        date: DateTime(2026, 12, 23),
        payers: const {'long': 123456789},
        mode: SplitMode.equal,
        inputs: const {'anna': 0, 'long': 0},
        shares: const {'anna': 61728395, 'long': 61728394},
        needsReview: true,
      ).toJson(),
    ),
    ...RecurringService.start(
      Expense(
        id: 'rent',
        title: 'Miete',
        category: 'utilities',
        amount: 90000,
        currency: 'EUR',
        date: DateTime(2026, 12),
        payers: const {'anna': 90000},
        mode: SplitMode.equal,
        inputs: const {'anna': 0, 'ben': 0},
        shares: const {'anna': 45000, 'ben': 45000},
      ),
      RecurrenceUnit.month,
      1,
    ),
    Write.delete(EntryType.expense, 'taxi'),
  ]);
}

void main() {
  sqfliteFfiInit();

  /// Every screen in every language, theme and size. The test fails on its own
  /// if something does not fit; the guidelines check what a screen reader and
  /// a thumb need.
  for (final (language, brightness, scale, size) in const [
    ('de', Brightness.light, 1.0, Size(390, 844)),
    ('en', Brightness.dark, 1.0, Size(390, 844)),
    ('de', Brightness.dark, 2.0, Size(375, 667)),
    ('en', Brightness.light, 3.0, Size(320, 568)),
    ('de', Brightness.light, 1.0, Size(844, 390)),
    ('en', Brightness.dark, 2.0, Size(667, 375)),
  ]) {
    final name =
        '$language-${brightness.name}-${scale.toInt()}'
        '${size.width > size.height ? '-quer' : ''}';
    testWidgets('every screen: $name', (tester) async {
      final handle = tester.ensureSemantics();
      final cloud = await FakeCloud.connect(FakeServer(), 'anna');
      cloud.devices = [
        FakeCloud.device('1', 'anna', isMe: true, isOwner: true),
        FakeCloud.device('2', 'ben', invitedBy: '1'),
        FakeCloud.device('3', 'ben', invitedBy: '2'),
        FakeCloud.device('4', null, invitedBy: '2'),
      ];
      final app = await AppHarness.start(
        tester,
        language: language,
        brightness: brightness,
        textScale: scale,
        size: size,
        prepare: _difficultTrip,
        cloud: cloud,
      );
      final g = await app.group('rome');
      final draft = ExpenseDraft.edit(
        g,
        (g.item('hotel')! as ExpenseItem).expense,
      )..setMode(SplitMode.exact);
      final screens = <String, Widget?>{
        'uebersicht': null,
        'willkommen': const WelcomeScreen(),
        'gruppe': const GroupScreen(groupId: 'rome'),
        'editor': ExpenseEditorScreen(group: g),
        'bearbeiten': ExpenseEditorScreen(
          group: g,
          existing: g.item('usd')! as ExpenseItem,
        ),
        'aufteilung': SplitScreen(draft: draft),
        'zahler': PayersScreen(draft: draft),
        'ausgabe': const ExpenseDetailScreen(groupId: 'rome', expenseId: 'usd'),
        'warum': const WhyScreen(groupId: 'rome', memberId: 'anna'),
        'statistik': const StatisticsScreen(groupId: 'rome'),
        'ausgleich': const SettleScreen(groupId: 'rome'),
        'zahlung': PaymentEditorScreen(group: g),
        'bankdaten': const GiroCodeScreen(
          cents: 6716,
          groupName: 'Rom 2026',
          from: 'Ben',
        ),
        'einstellungen-gruppe': const GroupSettingsScreen(groupId: 'rome'),
        'verlauf': const HistoryScreen(groupId: 'rome'),
        'papierkorb': const TrashScreen(groupId: 'rome'),
        'neue-gruppe': const GroupEditorScreen(),
        'einstellungen': const SettingsScreen(),
        'datenschutz': const PrivacyScreen(),
        'beitreten': const JoinScreen(),
        'wer-bist-du': const WhoAreYouScreen(groupId: 'rome'),
      };
      final problems = <String>[];
      Future<void> check(
        String screen,
        List<AccessibilityGuideline> all,
      ) async {
        for (final guideline in all) {
          final result = await guideline.evaluate(tester);
          if (!result.passed) problems.add('$screen: ${result.reason}');
        }
      }

      for (final MapEntry(key: screen, value: widget) in screens.entries) {
        if (widget != null) await app.open(widget);
        await app.picture('$screen-$name');
        expect(tester.takeException(), isNull, reason: screen);
        await check(screen, [iOSTapTargetGuideline, labeledTapTargetGuideline]);
        // High enough for the whole screen: text that is cut off by the edge of
        // a list has no contrast that could be measured.
        await app.resize(Size(size.width, 6000));
        await check(screen, [textContrastGuideline]);
        await app.resize(size);
        if (widget != null) await app.back();
      }
      await app.container
          .read(ibanProvider.notifier)
          .set('DE89370400440532013000');
      await app.open(
        const GiroCodeScreen(cents: 6716, groupName: 'Rom 2026', from: 'Ben'),
      );
      await app.picture('girocode-$name');
      expect(tester.takeException(), isNull, reason: 'girocode');
      await check('girocode', [
        iOSTapTargetGuideline,
        labeledTapTargetGuideline,
      ]);
      await app.back();
      await share(app.store, 'rome');
      await app.open(const InviteScreen(groupId: 'rome'));
      await app.picture('einladen-$name');
      expect(tester.takeException(), isNull, reason: 'einladen');
      await check('einladen', [
        iOSTapTargetGuideline,
        labeledTapTargetGuideline,
      ]);
      expect(problems, isEmpty);
      handle.dispose();
    });
  }
}
