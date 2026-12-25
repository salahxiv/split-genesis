import 'dart:io';

import 'package:integration_test/integration_test_driver_extended.dart';

/// Writes every screenshot taken during `flutter drive` to
/// `$SCREENSHOT_DIR` (default: build/screenshots).
Future<void> main() async {
  final dir = Directory(
    Platform.environment['SCREENSHOT_DIR'] ?? 'build/screenshots',
  )..createSync(recursive: true);
  await integrationDriver(
    onScreenshot: (name, bytes, [args]) async {
      File('${dir.path}/$name.png').writeAsBytesSync(bytes);
      return true;
    },
  );
}
