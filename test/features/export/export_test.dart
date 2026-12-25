import 'dart:convert';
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

    // People can tell their program to split at other signs as well.
    await add('hidden', 'Taxi,=1+1,Ende', 100, note: 'a\t=2+2');
    final csv = (await table('de')).toCsv();
    expect(csv, contains(';"Taxi,=1+1,Ende";'));
    expect(csv, contains(';"a\t=2+2"'));
    await add('hidden', 'Taxi;=1+1', 100);
    expect((await table('en')).toCsv(), contains(',"Taxi;=1+1",'));
  });

  test(
    'the title of a payment is a sentence, whoever is named in it',
    () async {
      final names = {
        for (final m in (await group()).members.values) m.id: m.name,
      };
      await store.write('rome', [
        for (final id in names.keys)
          Write(EntryType.member, id, {'name': 'علي ${names[id]}'}),
      ]);
      final rows = (await table('de')).shortRows;
      final payment = rows.singleWhere((r) => r.titleIsSentence);
      final line = PdfLine.of(
        payment.cells[1],
        sentence: payment.titleIsSentence,
      );
      expect(line.rightToLeft, isFalse);
      expect(rows.where((r) => !r.titleIsSentence), isNotEmpty);
    },
  );

  test('the PDF holds long groups and an Arabic name', () async {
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
    final content = latin1.decode(bytes);
    expect(content, startsWith('%PDF-'));
    // 304 rows do not fit on fewer pages. Were they cut off, it would be one.
    final pages = RegExp(r'/Type\s*/Page\b').allMatches(content).length;
    expect(pages, inInclusiveRange(7, 20));
    // Letters are joined: the one in the middle of the first word has another
    // form there (FEA3) than alone (FEA1).
    final unpacked =
        [
          for (final m in RegExp(r'stream\r?\n').allMatches(content))
            if (content.startsWith('\x78', m.end)) _unpack(bytes, m.end),
        ].join().toLowerCase();
    expect(unpacked, contains('fea3'));
    expect(unpacked, isNot(contains('fea1')));
    const folder = String.fromEnvironment('PICTURES');
    if (folder.isNotEmpty) File('$folder/export.pdf').writeAsBytesSync(bytes);
  });

  test('an Arabic name does not turn a sentence around', () {
    String shown(String text, {bool sentence = false}) {
      final line = PdfLine.of(text, sentence: sentence);
      return '${line.rightToLeft ? 'rtl' : 'ltr'} '
          '${[for (final (part, isArabic) in line.parts) isArabic ? '[$part]' : part].join()}';
    }

    // Letters in the order and form in which they are drawn, left to right.
    const ali = '\ufef2\ufee0\ufecb';
    expect(
      shown('Anna zahlt علي 10,00 €', sentence: true),
      'ltr Anna zahlt [$ali] 10,00 €',
    );
    expect(
      shown('علي zahlt Anna 10,00 €', sentence: true),
      'ltr [$ali] zahlt Anna 10,00 €',
    );
    expect(shown('Hotel علي'), 'ltr Hotel [$ali]');
    // A title is read the way it begins.
    expect(shown('علي Hotel'), 'rtl [علي] Hotel');
    expect(shown('Hotel'), 'ltr Hotel');
  });

  test('file names', () {
    expect(fileName('Rom 2026'), 'Rom 2026');
    expect(fileName('../a/b:c'), 'a b c');
    expect(fileName('...'), 'split-genesis');
    expect(fileName('x' * 200), hasLength(60));
  });
}

/// What starts at [from], as far as it can be read. Fonts are not text.
String _unpack(Uint8List bytes, int from) {
  final out = BytesBuilder();
  final sink = ZLibDecoder().startChunkedConversion(
    ByteConversionSink.withCallback(out.add),
  );
  try {
    sink.add(Uint8List.sublistView(bytes, from));
    sink.close();
  } on FormatException {
    // The next object follows right after it.
  }
  return latin1.decode(out.toBytes());
}
