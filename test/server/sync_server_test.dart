import 'package:flutter_test/flutter_test.dart';

import '../sync/sync_scenarios.dart';
import 'real_server.dart';

/// The same scenarios as test/sync, but over HTTP against the SQL functions.
void main() => group(
  'real server',
  () => syncScenarios(RealServer.new, randomRuns: 4),
  skip: skipReason,
);
