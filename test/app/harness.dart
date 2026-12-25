import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:split_genesis/app/app.dart';
import 'package:split_genesis/app/providers.dart';
import 'package:split_genesis/app/settings.dart';
import 'package:split_genesis/core/money/split.dart';
import 'package:split_genesis/data/local_db.dart';
import 'package:split_genesis/data/store.dart';
import 'package:split_genesis/domain/group_data.dart';
import 'package:split_genesis/domain/models.dart';
import 'package:split_genesis/sync/cloud.dart';
import 'package:split_genesis/sync/sync_runner.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// The whole app on a phone-sized screen with a database in memory.
class AppHarness {
  AppHarness._(this.tester, this.store, this.links, this.cloud, this.runner);

  final WidgetTester tester;
  final Store store;
  final StreamController<Uri> links;

  /// Only with a server.
  final Cloud? cloud;
  final SyncRunner? runner;
  static final _boundary = GlobalKey();

  static Future<AppHarness> start(
    WidgetTester tester, {
    String language = 'de',
    Brightness brightness = Brightness.light,
    double textScale = 1,
    Size size = const Size(390, 844),
    Map<String, Object> settings = const {
      'onboarding_complete': true,
      'display_name': 'Anna',
      'default_currency': 'EUR',
    },
    Future<void> Function(Store store)? prepare,
    List<Override> overrides = const [],
    Cloud? cloud,
    Store Function(Database db) open = Store.new,
  }) async {
    await loadFonts();
    FlutterSecureStorageFake.install();
    SharedPreferences.setMockInitialValues(settings);
    final dispatcher = tester.binding.platformDispatcher;
    dispatcher
      ..localesTestValue = [Locale(language)]
      ..localeTestValue = Locale(language, {'de': 'DE', 'en': 'US'}[language])
      ..platformBrightnessTestValue = brightness
      ..textScaleFactorTestValue = textScale;
    tester.view
      ..physicalSize = size * 2
      ..devicePixelRatio = 2
      ..padding = const FakeViewPadding(top: 94, bottom: 68);
    addTearDown(() {
      dispatcher.clearAllTestValues();
      tester.view.reset();
    });

    final prefs = await SharedPreferences.getInstance();
    final db = await LocalDb.open(
      factory: databaseFactoryFfiNoIsolate,
      path: inMemoryDatabasePath,
    );
    final store = open(db);
    await prepare?.call(store);
    final links = StreamController<Uri>();
    final runner = cloud == null ? null : SyncRunner(store, cloud);
    await tester.pumpWidget(
      RepaintBoundary(
        key: _boundary,
        child: ProviderScope(
          overrides: [
            prefsProvider.overrideWithValue(prefs),
            storeProvider.overrideWithValue(store),
            cloudProvider.overrideWithValue(cloud),
            syncRunnerProvider.overrideWithValue(runner),
            ...overrides,
          ],
          child: _StopAtEnd(runner, child: SplitApp(links: links.stream)),
        ),
      ),
    );
    runner?.start();
    await tester.pumpAndSettle();
    return AppHarness._(tester, store, links, cloud, runner);
  }

  ProviderContainer get container =>
      ProviderScope.containerOf(tester.element(find.byType(SplitApp)));

  NavigatorState get _navigator =>
      tester.state<NavigatorState>(find.byType(Navigator).first);

  /// Goes straight to a screen.
  Future<void> open(Widget screen) async {
    unawaited(_navigator.push(MaterialPageRoute<void>(builder: (_) => screen)));
    await tester.pumpAndSettle();
  }

  Future<void> back() async {
    _navigator.pop();
    await tester.pumpAndSettle();
  }

  /// Long enough for changes to be sent and answered.
  Future<void> sync() async {
    for (var i = 0; i < 5; i++) {
      await tester.pumpAndSettle(const Duration(seconds: 1));
    }
  }

  Future<void> resize(Size size) async {
    tester.view.physicalSize = size * 2;
    await tester.pumpAndSettle();
  }

  Future<GroupData> group(String id) async => GroupData.build(
    (await store.group(id))!,
    await store.entries(id, includeDeleted: true),
    await store.conflicts(id),
  );

  Future<void> tap(Object what) async {
    final finder = what is Finder ? what : find.text(what as String);
    await tester.ensureVisible(finder.first);
    await tester.pumpAndSettle();
    await tester.tap(finder.first);
    await tester.pumpAndSettle();
  }

  Future<void> type(Finder field, String text) async {
    await tester.enterText(field, text);
    await tester.pumpAndSettle();
  }

  /// Saves what is on the screen, if a folder for pictures was given.
  Future<void> picture(String name) async {
    const folder = String.fromEnvironment('PICTURES');
    if (folder.isEmpty) return;
    final render =
        _boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    await tester.runAsync(() async {
      final image = await render.toImage(pixelRatio: 2);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      await File('$folder/$name.png').writeAsBytes(bytes!.buffer.asUint8List());
    });
  }

  static var _fontsLoaded = false;

  /// Real letters instead of boxes, so that overflows and pictures are real.
  static Future<void> loadFonts() async {
    if (_fontsLoaded) return;
    _fontsLoaded = true;
    ByteData read(String path) =>
        File(path).readAsBytesSync().buffer.asByteData();
    final sdk = File(Platform.resolvedExecutable).parent.path;
    final fonts =
        Platform.environment['FLUTTER_ROOT'] == null
            ? '$sdk/../../artifacts/material_fonts'
            : '${Platform.environment['FLUTTER_ROOT']}'
                '/bin/cache/artifacts/material_fonts';
    for (final family in [
      'Roboto',
      '.SF UI Text',
      '.SF UI Display',
      'CupertinoSystemText',
      'CupertinoSystemDisplay',
    ]) {
      final loader = FontLoader(family);
      for (final weight in ['Regular', 'Medium', 'Bold']) {
        loader.addFont(Future.value(read('$fonts/Roboto-$weight.ttf')));
      }
      await loader.load();
    }
    await (FontLoader('MaterialIcons')
      ..addFont(Future.value(read('$fonts/MaterialIcons-Regular.otf')))).load();
  }
}

/// Stops the transfers together with the app, so that no timer outlives a test.
class _StopAtEnd extends StatefulWidget {
  const _StopAtEnd(this.runner, {required this.child});

  final SyncRunner? runner;
  final Widget child;

  @override
  State<_StopAtEnd> createState() => _StopAtEndState();
}

class _StopAtEndState extends State<_StopAtEnd> {
  @override
  void dispose() {
    unawaited(widget.runner?.stop());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// The way amounts are written in German, with a space that does not break.
String eur(String amount) => '$amount\u00a0€';

/// The keychain, in memory.
class FlutterSecureStorageFake {
  static void install() {
    final values = <String, String>{};
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'),
          (call) async {
            final args = (call.arguments as Map?) ?? const {};
            switch (call.method) {
              case 'read':
                return values[args['key']];
              case 'write':
                values[args['key'] as String] = args['value'] as String;
              case 'delete':
                values.remove(args['key']);
              case 'containsKey':
                return values.containsKey(args['key']);
            }
            return null;
          },
        );
  }
}

/// Anna, Ben and Cem in Rome, with everything a group can contain.
Future<void> romeTrip(Store store, {String? me = 'anna'}) async {
  Expense expense(
    String id,
    String title,
    String category,
    int amount,
    String payer,
    Map<String, int> shares,
    int day, {
    String note = '',
  }) => Expense(
    id: id,
    title: title,
    category: category,
    note: note,
    amount: amount,
    currency: 'EUR',
    date: DateTime(2026, 12, day),
    payers: {payer: amount},
    mode: SplitMode.exact,
    inputs: shares,
    shares: shares,
  );
  await store.createGroup(
    id: 'rome',
    myMemberId: me,
    writes: [
      Write(
        EntryType.group,
        'rome',
        const GroupInfo(
          id: 'rome',
          name: 'Rom 2026',
          currency: 'EUR',
          icon: 'trip',
        ).toJson(),
      ),
      for (final (id, name) in [
        ('anna', 'Anna'),
        ('ben', 'Ben'),
        ('cem', 'Cem'),
      ])
        Write(EntryType.member, id, Member(id: id, name: name).toJson()),
      for (final e in [
        expense('hotel', 'Hotel', 'accommodation', 24000, 'anna', {
          'anna': 8000,
          'ben': 8000,
          'cem': 8000,
        }, 20),
        expense('dinner', 'Abendessen', 'food', 6350, 'ben', {
          'anna': 2117,
          'ben': 2116,
          'cem': 2117,
        }, 21),
        expense(
          'taxi',
          'Taxi vom Flughafen',
          'transport',
          3800,
          'anna',
          {'anna': 1900, 'cem': 1900},
          20,
          note: 'mit Trinkgeld',
        ),
      ])
        Write(EntryType.expense, e.id, e.toJson()),
      Write(
        EntryType.payment,
        'pay',
        Payment(
          id: 'pay',
          from: 'cem',
          to: 'anna',
          amount: 5000,
          currency: 'EUR',
          date: DateTime(2026, 12, 22),
        ).toJson(),
      ),
    ],
  );
}
