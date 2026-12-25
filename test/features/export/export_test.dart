import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:split_genesis/core/money/exchange_rate.dart';
import 'package:split_genesis/core/money/money_format.dart';
import 'package:split_genesis/core/money/split.dart';
import 'package:split_genesis/data/local_db.dart';
import 'package:split_genesis/data/store.dart';
import 'package:split_genesis/domain/group_data.dart';
import 'package:split_genesis/domain/models.dart';
import 'package:split_genesis/features/export/export_service.dart';
import 'package:split_genesis/features/export/export_table.dart';
import 'package:split_genesis/features/export/pdf_report.dart';
import 'package:split_genesis/l10n/app_localizations.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../../app/harness.dart';

void main() {
  sqfliteFfiInit();
  late Store store;

  setUp(() async {
    final db = await LocalDb.open(
      factory: databaseFactoryFfi,
      path: inMemoryDatabasePath,
    );
    addTearDown(db.close);
    store = Store(db);
    await romeTrip(store);
  });

  Future<void> add(
    String id,
    String title,
    int amount, {
    String currency = 'EUR',
    ExchangeRate? rate,
    String note = '',
    bool refund = false,
  }) => store.write('rome', [
    Write(
      EntryType.expense,
      id,
      Expense(
        id: id,
        title: title,
        note: note,
        amount: amount,
        currency: currency,
        rate: rate,
        date: DateTime(2026, 12, 23),
        payers: {'anna': amount},
        mode: SplitMode.exact,
        inputs: {'ben': amount},
        shares: {'ben': amount},
        isRefund: refund,
      ).toJson(),
    ),
  ]);

  Future<GroupData> group() async => GroupData.build(
    (await store.group('rome'))!,
    await store.entries('rome'),
    const [],
  );

  Future<ExportTable> table(String language) async => ExportTable.of(
    await group(),
    lookupAppLocalizations(Locale(language)),
    MoneyFormat(language),
  );

  int cents(String text) =>
      text.isEmpty
          ? 0
          : (double.parse(text.replaceAll(',', '.')) * 100).round();

  test('every column of a person adds up to the balance', () async {
    await add('refund', 'Back', 1234, refund: true);
    await add(
      'usd',
      'Museum',
      2000,
      currency: 'USD',
      rate: ExchangeRate(
        from: 'USD',
        to: 'EUR',
        value: '0.8571',
        source: ExchangeRate.manual,
        date: DateTime(2026, 12, 23),
      ),
    );
    final g = await group();
    for (final language in ['de', 'en']) {
      final t = await table(language);
      expect(t.rows, hasLength(g.timeline.length));
      for (final m in g.members.values) {
        final column = t.header.indexOf('${m.name} (EUR)');
        final sum = t.rows.fold(0, (a, r) => a + cents(r[column]));
        expect(sum, g.balance(m.id), reason: '${m.name} in $language');
      }
      expect(t.rows.every((r) => r.length == t.header.length), isTrue);
    }
  });

  test('a spreadsheet reads it without running anything', () async {
    await add('evil', '=HYPERLINK("http://x")', 100, note: 'a;b\n"c"');
    final german = (await table('de')).toCsv();
    expect(german.codeUnitAt(0), 0xfeff);
    expect(german, contains(';"\'=HYPERLINK(""http://x"")";'));
    expect(german, contains('"a;b\n""c"""'));
    expect(german, contains(';1,00;EUR;'));
    expect((await table('en')).toCsv(), contains(',1.00,EUR,'));
  });

  test('the PDF holds long groups and every script', () async {
    await store.write('rome', [
      Write(EntryType.group, 'rome', {'name': 'رحلة روما \u{1F355}'}),
    ]);
    for (var i = 0; i < 300; i++) {
      await add('x$i', 'Ausgabe Nummer $i mit ß und é', 100 + i);
    }
    ByteData font(String name) =>
        File('assets/fonts/$name.ttf').readAsBytesSync().buffer.asByteData();
    final bytes = await buildPdf(await table('de'), (
      regular: font('Roboto-Regular'),
      bold: font('Roboto-Bold'),
      arabic: font('NotoSansArabic-Regular'),
    ));
    expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
    const folder = String.fromEnvironment('PICTURES');
    if (folder.isNotEmpty) File('$folder/export.pdf').writeAsBytesSync(bytes);
  });

  test('file names', () {
    expect(fileName('Rom 2026'), 'Rom 2026');
    expect(fileName('../a/b:c'), 'a b c');
    expect(fileName('...'), 'split-genesis');
    expect(fileName('x' * 200), hasLength(60));
  });
}
