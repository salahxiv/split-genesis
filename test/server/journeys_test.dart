import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../../integration_test/journeys.dart';
import '../../integration_test/phones.dart';
import '../app/harness.dart';

/// The journeys of `integration_test`, without a phone: real app, real server,
/// real time, only the plugins are replaced. Needs SUPABASE_URL and
/// SUPABASE_ANON_KEY as --dart-define.
void main() {
  final binding = LiveTestWidgetsFlutterBinding();
  // The binding would answer every request with an error.
  HttpOverrides.global = Network();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  setUpAll(() async {
    await AppHarness.loadFonts();
    FlutterSecureStorageFake.install();
    SharedPreferences.setMockInitialValues({});
    final folder = Directory.systemTemp.createTempSync('journeys');
    addTearDown(() => folder.deleteSync(recursive: true));
    await databaseFactory.setDatabasesPath(folder.path);
    final messenger = binding.defaultBinaryMessenger;
    for (final MapEntry(:key, :value)
        in {
          'dev.fluttercommunity.plus/connectivity': ['wifi'],
          'dev.fluttercommunity.plus/connectivity_status': null,
          'com.llfbandit.app_links/messages': null,
          'com.llfbandit.app_links/events': null,
        }.entries) {
      messenger.setMockMethodCallHandler(
        MethodChannel(key),
        (_) async => value,
      );
    }
  });

  journeys();
}
