import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:split_genesis/data/local_db.dart';
import 'package:split_genesis/data/rates.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  final asked = <Uri>[];
  var online = true;
  late Rates rates;

  setUp(() async {
    asked.clear();
    online = true;
    final db = await LocalDb.open(
      factory: databaseFactoryFfi,
      path: inMemoryDatabasePath,
    );
    addTearDown(db.close);
    rates = Rates(
      db,
      now: () => DateTime(2026, 12, 25, 12),
      client: MockClient((request) async {
        if (!online) throw const SocketException('offline');
        asked.add(request.url);
        return http.Response(
          '[{"date":"2026-12-24","base":"EUR","quote":"USD","rate":1.25},'
          '{"date":"2026-12-24","base":"EUR","quote":"TRY","rate":50},'
          '{"date":"2026-12-24","base":"EUR","quote":"BTC","rate":1.2e-7},'
          '{"date":"2026-12-24","base":"EUR","quote":"BAD","rate":0},'
          '{"quote":3}]',
          200,
        );
      }),
    );
  });
  final day = DateTime(2026, 12, 24);

  test('converts in every direction', () async {
    expect((await rates.find('USD', 'EUR', day))!.convert(1000), 800);
    expect((await rates.find('EUR', 'USD', day))!.convert(1000), 1250);
    expect((await rates.find('USD', 'TRY', day))!.convert(100), 4000);
    expect(await rates.find('EUR', 'EUR', day), isNull);
    expect(asked, hasLength(1), reason: 'one request per day');
  });

  test('the request says nothing about currency or amount', () async {
    await rates.find('USD', 'EUR', day);
    expect(asked.single.queryParameters, {'date': '2026-12-24', 'base': 'EUR'});
  });

  test('without a network a recent rate is used, never an old one', () async {
    await rates.find('USD', 'EUR', day);
    online = false;
    final later = await rates.find('USD', 'EUR', DateTime(2026, 12, 25));
    expect(later!.date, day, reason: 'shows which day it is from');
    expect(await rates.find('USD', 'EUR', DateTime(2026, 12, 1)), isNull);
    expect(await rates.find('XXX', 'EUR', day), isNull);
  });

  test('a day in the future uses the rate of today', () async {
    final r = await rates.find('USD', 'EUR', DateTime(2027, 3, 1));
    expect(r!.date, DateTime(2026, 12, 25));
  });

  test('odd rows are skipped, tiny rates are read exactly', () {
    final quotes = Rates.parse(
      '[{"base":"EUR","quote":"BTC","rate":1.2e-7},'
      '{"base":"EUR","quote":"BAD","rate":-1},{"x":1},7]',
    );
    expect(quotes.single.currency, 'BTC');
    expect(quotes.single.perEuro, startsWith('0.00000012'));
    expect(Rates.parse('{"message":"not found"}'), isEmpty);
  });
}
