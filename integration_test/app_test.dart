import 'dart:io';

import 'package:integration_test/integration_test.dart';

import 'journeys.dart';
import 'phones.dart';

/// On a phone or simulator, with the server given like for the app itself:
/// `flutter test integration_test/app_test.dart -d DEVICE --dart-define=...`
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = Network();
  journeys();
}
