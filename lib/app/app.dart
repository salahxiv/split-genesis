import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/expenses/recurring_service.dart';
import '../features/groups/overview_screen.dart';
import '../features/groups/welcome_screen.dart';
import '../features/sharing/invite_code.dart';
import '../features/sharing/join_screen.dart';
import '../l10n/app_localizations.dart';
import '../sync/sync_server.dart';
import 'context.dart';
import 'providers.dart';
import 'settings.dart';
import 'theme.dart';

class SplitApp extends ConsumerStatefulWidget {
  const SplitApp({super.key, this.links});

  /// Links that open the app, also the one it was started with.
  final Stream<Uri>? links;

  @override
  ConsumerState<SplitApp> createState() => _SplitAppState();
}

class _SplitAppState extends ConsumerState<SplitApp> {
  final _navigator = GlobalKey<NavigatorState>();
  final _screens = OpenScreens();
  final _light = buildTheme(Brightness.light);
  final _dark = buildTheme(Brightness.dark);
  late final AppLifecycleListener _lifecycle;
  StreamSubscription<Uri>? _links;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: _wakeUp);
    _links = (widget.links ?? AppLinks().uriLinkStream).listen(_open);
    WidgetsBinding.instance.addPostFrameCallback((_) => _wakeUp());
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    unawaited(_links?.cancel());
    super.dispose();
  }

  void _open(Uri uri) {
    final code = InviteCode.fromUri(uri);
    if (code == null) return;
    // The first link can arrive before the first frame.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final next = MaterialPageRoute<void>(
        settings: RouteSettings(name: 'join/$code'),
        builder: (_) => JoinScreen(code: code),
      );
      final front = _screens.inFront;
      if (front?.settings.name == next.settings.name) {
        // People tap twice when nothing seems to happen.
        _navigator.currentState?.replaceWith(front!, next);
      } else {
        // On top of whatever is open: a half entered expense must not be lost.
        _navigator.currentState?.push(next);
      }
    });
    WidgetsBinding.instance.scheduleFrame();
  }

  /// Once at the start and whenever the app comes back to the front.
  Future<void> _wakeUp() async {
    final groups = await ref.read(groupsProvider.future);
    final recurring = RecurringService(
      ref.read(storeProvider),
      rates: ref.read(ratesProvider),
    );
    for (final g in groups) {
      if (g.recurring.isNotEmpty) await recurring.run(g.id);
    }
    unawaited(ref.read(syncRunnerProvider)?.syncAll());
    try {
      await ref.read(sharingProvider)?.fetchMyGroups();
    } on SyncUnavailable {
      // No network. Next time.
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    return MaterialApp(
      navigatorKey: _navigator,
      navigatorObservers: [_screens],
      title: 'Split Genesis',
      debugShowCheckedModeBanner: false,
      theme: _light,
      darkTheme: _dark,
      themeMode: settings.themeMode,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      // The first one is for phones in any other language.
      supportedLocales: const [Locale('en'), Locale('de')],
      home: settings.welcomed ? const OverviewScreen() : const WelcomeScreen(),
    );
  }
}
