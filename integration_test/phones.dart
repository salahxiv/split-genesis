import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:split_genesis/app/app.dart';
import 'package:split_genesis/app/providers.dart';
import 'package:split_genesis/data/local_db.dart';
import 'package:split_genesis/data/store.dart';
import 'package:split_genesis/domain/group_data.dart';
import 'package:split_genesis/features/sharing/sharing.dart';
import 'package:split_genesis/l10n/app_localizations.dart';
import 'package:split_genesis/sync/cloud.dart';
import 'package:split_genesis/sync/sync_runner.dart';
import 'package:split_genesis/widgets/common.dart';
import 'package:sqflite/sqflite.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const serverUrl = String.fromEnvironment('SUPABASE_URL');
const serverKey = String.fromEnvironment('SUPABASE_ANON_KEY');

/// Whether the server announces changes on its own. The one made of single
/// parts for quick tests does not.
const isLive = bool.fromEnvironment('LIVE', defaultValue: true);

Future<GroupData> _load(Store store, String id) async => GroupData.build(
  (await store.group(id))!,
  await store.entries(id, includeDeleted: true),
  await store.conflicts(id),
);

/// The phone in front of us: the real app, operated by touch.
class Phone {
  Phone(this.tester);

  final WidgetTester tester;

  BuildContext get _context => tester.element(find.byType(Navigator).first);
  AppLocalizations get l => AppLocalizations.of(_context);
  ProviderContainer get _container => ProviderScope.containerOf(
    tester.element(find.byType(SplitApp)),
    listen: false,
  );
  Store get store => _container.read(storeProvider);
  Cloud get cloud => _container.read(cloudProvider)!;

  /// What pulling down does, without the touch.
  Future<void> fetch(String groupId) =>
      _container.read(syncRunnerProvider)!.sync(groupId);

  Future<Invite> newInvite(String groupId) =>
      _container.read(sharingProvider)!.invite(groupId);

  Future<GroupData> group(String name) async {
    for (final g in await store.groups()) {
      final data = await _load(store, g.id);
      if (data.info.name == name) return data;
    }
    throw StateError('no group $name');
  }

  /// Real time passes here, so an animation that never ends must not block.
  Future<void> settle() async {
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 50));
      if (i > 3 && !tester.binding.hasScheduledFrame) return;
    }
  }

  Future<void> until(
    String what,
    FutureOr<bool> Function() done, {
    Duration limit = const Duration(seconds: 40),
  }) async {
    final end = DateTime.now().add(limit);
    while (!await done()) {
      if (DateTime.now().isAfter(end)) fail('waited in vain: $what');
      await tester.pump(const Duration(milliseconds: 200));
    }
    await settle();
  }

  Future<void> see(Object what) async {
    final finder = what is Finder ? what : find.text(what as String);
    await until('$what', () => finder.evaluate().isNotEmpty);
  }

  Future<void> tap(Object what) async {
    final finder = what is Finder ? what : find.text(what as String);
    await see(finder);
    await tester.ensureVisible(finder.first);
    await settle();
    await tester.tap(finder.first);
    await settle();
  }

  /// Fetches the changes of others, as people do when something is missing.
  Future<void> pullDown() async {
    final list = find.byType(CustomScrollView).last;
    await tester.drag(list, const Offset(0, 5000));
    await settle();
    await tester.fling(list, const Offset(0, 400), 1000);
    await settle();
  }

  /// Lists only build what is on the screen. Looks from the top down.
  Future<void> scrollTo(Object what) async {
    final finder = what is Finder ? what : find.text(what as String);
    final list =
        find
            .descendant(
              of: find.byType(Scaffold).last,
              matching: find.byWidgetPredicate(
                (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
              ),
            )
            .first;
    tester.state<ScrollableState>(list).position.jumpTo(0);
    await settle();
    await tester.scrollUntilVisible(finder, 150, scrollable: list);
    await settle();
  }

  Future<void> type(Finder field, String text) async {
    await see(field);
    await tester.enterText(field, text);
    await settle();
  }

  /// The button at the bottom of the screen.
  Future<void> confirm() => tap(
    find.descendant(
      of: find.byType(BottomAction).last,
      matching: find.byType(FilledButton),
    ),
  );

  Future<void> back() async {
    tester.state<NavigatorState>(find.byType(Navigator).first).pop();
    await settle();
  }

  Future<void> backToStart() async {
    tester
        .state<NavigatorState>(find.byType(Navigator).first)
        .popUntil((r) => r.isFirst);
    await settle();
  }

  Future<void> digits(String keys) async {
    for (final k in keys.split('')) {
      await tap(find.text(k).last);
    }
  }
}

/// Another phone. It has its own database and its own identity on the server,
/// and does everything the app does except drawing.
class OtherPhone {
  OtherPhone._(this.store, this.cloud, this.runner)
    : sharing = Sharing(store, cloud, runner);

  final Store store;
  final Cloud cloud;
  final SyncRunner runner;
  final Sharing sharing;

  static Future<OtherPhone> turnOn(String name) async {
    final path = p.join(await getDatabasesPath(), 'other_$name.db');
    await deleteDatabase(path);
    final store = Store(await LocalDb.open(path: path));
    final cloud = Cloud(
      SupabaseClient(
        serverUrl,
        serverKey,
        authOptions: const AuthClientOptions(
          autoRefreshToken: false,
          authFlowType: AuthFlowType.implicit,
        ),
      ),
    );
    return OtherPhone._(store, cloud, SyncRunner(store, cloud));
  }

  /// Joins and says who is using this phone. Returns the id of the group.
  Future<String> join(String code, String name) async {
    final (status, id) = await sharing.join(code);
    if (id == null) throw StateError('could not join: $status');
    final person = (await group(id)).active.firstWhere((m) => m.name == name);
    await sharing.chooseMember(id, person.id);
    return id;
  }

  Future<GroupData> group(String id) => _load(store, id);
  Future<void> sync(String id) => Network.always(() => runner.engine.sync(id));
}

/// A network that can be switched off for the app, but not for other phones.
class Network extends HttpOverrides {
  static bool isUp = true;
  static bool get _isUpHere => isUp || Zone.current[_other] == true;
  static const _other = #otherPhone;

  static Future<T> always<T>(Future<T> Function() action) =>
      runZoned(action, zoneValues: {_other: true});

  @override
  HttpClient createHttpClient(SecurityContext? context) =>
      _Client(super.createHttpClient(context));
}

class _Client implements HttpClient {
  _Client(this._inner);

  final HttpClient _inner;

  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) =>
      Network._isUpHere
          ? _inner.openUrl(method, url)
          : throw const SocketException('switched off by the test');

  @override
  set autoUncompress(bool value) => _inner.autoUncompress = value;
  @override
  bool get autoUncompress => _inner.autoUncompress;
  @override
  set userAgent(String? value) => _inner.userAgent = value;
  @override
  String? get userAgent => _inner.userAgent;
  @override
  void close({bool force = false}) => _inner.close(force: force);

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnsupportedError('${invocation.memberName}');
}
