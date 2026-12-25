import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../data/local_db.dart';
import '../data/store.dart';
import '../sync/cloud.dart';
import '../sync/sync_runner.dart';
import 'app.dart';
import 'providers.dart';
import 'session_storage.dart';
import 'settings.dart';

/// Given at build time with --dart-define. Without them the app works, but
/// groups cannot be shared.
const _serverUrl = String.fromEnvironment('SUPABASE_URL');
const _serverKey = String.fromEnvironment('SUPABASE_ANON_KEY');

Future<void> startApp() async {
  WidgetsFlutterBinding.ensureInitialized();
  final (prefs, db, client) =
      await (SharedPreferences.getInstance(), LocalDb.open(), _connect()).wait;
  final store = Store(db);
  final cloud =
      client == null
          ? null
          : Cloud(client, hasSharedGroups: store.hasSharedGroups);
  final runner = cloud == null ? null : SyncRunner(store, cloud);
  final container = ProviderContainer(
    overrides: [
      prefsProvider.overrideWithValue(prefs),
      storeProvider.overrideWithValue(store),
      cloudProvider.overrideWithValue(cloud),
      syncRunnerProvider.overrideWithValue(runner),
    ],
  );
  // Before the first frame: nobody should see an empty list first.
  final report = await container.read(importFailedProvider.notifier).retry();
  if (report != null && report.groups > 0) {
    await container.read(settingsProvider.notifier).setWelcomed();
  }
  runApp(
    UncontrolledProviderScope(container: container, child: const SplitApp()),
  );
  runner?.start(
    remoteChanges: cloud?.groupChanges(),
    online: Connectivity().onConnectivityChanged.where(
      (c) => !c.contains(ConnectivityResult.none),
    ),
  );
}

/// Reads the stored session. This does not touch the network, and nobody is
/// signed in before the first group is shared.
Future<SupabaseClient?> _connect() async {
  if (_serverUrl.isEmpty || _serverKey.isEmpty) return null;
  try {
    await Supabase.initialize(
      url: _serverUrl,
      anonKey: _serverKey,
      authOptions: const FlutterAuthClientOptions(
        localStorage: SecureSessionStorage(),
        detectSessionInUri: false,
      ),
    ).timeout(const Duration(seconds: 5));
    return Supabase.instance.client;
  } catch (error, stack) {
    FlutterError.reportError(
      FlutterErrorDetails(
        exception: error,
        stack: stack,
        library: 'connection to the server',
      ),
    );
    return null;
  }
}
