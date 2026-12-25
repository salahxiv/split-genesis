import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:sqflite/sqflite.dart' show DatabaseException;

import '../core/money/money_format.dart';
import '../l10n/app_localizations.dart';
import '../sync/sync_server.dart';
import 'theme.dart';

final _money = <String, MoneyFormat>{};

/// Short ways to what almost every widget needs.
extension AppContext on BuildContext {
  AppLocalizations get l10n => AppLocalizations.of(this);
  SgColors get colors => Theme.of(this).extension<SgColors>()!;
  TextTheme get text => Theme.of(this).textTheme;

  /// Rows no longer have the space for two things side by side.
  bool get largeText => MediaQuery.textScalerOf(this).scale(10) > 15;

  /// The largest accessibility sizes: one thing at a time on a small phone.
  bool get hugeText => MediaQuery.textScalerOf(this).scale(10) > 20;
  String get _locale => Localizations.localeOf(this).toLanguageTag();
  MoneyFormat get money => _money[_locale] ??= MoneyFormat(_locale);

  /// `Thursday, 24 December`, with the year if it is not the current one.
  String day(DateTime d) => (d.year == DateTime.now().year
          ? DateFormat.MMMMEEEEd(_locale)
          : DateFormat.yMMMMEEEEd(_locale))
      .format(d);

  /// `24 Dec 2026`
  String shortDay(DateTime d) => DateFormat.yMMMd(_locale).format(d);

  /// `24 Dec, 18:05`
  String moment(DateTime d) =>
      DateFormat.MMMd(_locale).add_jm().format(d.toLocal());

  /// A note about the last step must not cover the buttons of the next one.
  Future<T?> push<T>(Widget screen, {bool fullscreen = false}) {
    ScaffoldMessenger.of(this).hideCurrentSnackBar();
    return Navigator.of(this).push<T>(
      MaterialPageRoute(builder: (_) => screen, fullscreenDialog: fullscreen),
    );
  }

  void say(String message, {String? action, VoidCallback? onAction}) =>
      ScaffoldMessenger.of(
        this,
      ).note(message, action: action, onAction: onAction);

  /// Asks before something that cannot be taken back.
  Future<bool> confirm({
    required String title,
    required String body,
    required String action,
  }) async =>
      await showDialog<bool>(
        context: this,
        builder:
            (context) => AlertDialog(
              title: Text(title),
              content: Text(body),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: Text(context.l10n.cancel),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(context, true),
                  style: TextButton.styleFrom(
                    foregroundColor: context.colors.owes,
                  ),
                  child: Text(action),
                ),
              ],
            ),
      ) ??
      false;

  /// Writes something on this phone. Says so if that did not work and returns
  /// false then.
  Future<bool> save(Future<void> Function() write) =>
      ScaffoldMessenger.of(this).save(l10n, write);

  /// Runs something that needs the server, and maybe space on this phone. Says
  /// so if it did not work and returns null then.
  Future<T?> attempt<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on SyncSignedOut {
      if (mounted) say(l10n.signedOutShort);
    } on SyncUnavailable {
      if (mounted) say(l10n.noConnection);
    } on SyncAccessDenied {
      if (mounted) say(l10n.noAccess);
    } on DatabaseException {
      if (mounted) say(l10n.notSaved);
    }
    return null;
  }
}

/// A link can open something on top at any time. So a screen that has finished
/// closes itself and not whatever is in front.
extension AppNavigator on NavigatorState {
  void close(Route<void> route) {
    if (route.isCurrent) {
      pop();
    } else if (route.isActive) {
      removeRoute(route);
    }
  }

  void replaceWith(Route<void> old, Route<void> next) {
    if (old.isCurrent) {
      unawaited(pushReplacement(next));
    } else if (old.isActive) {
      replace(oldRoute: old, newRoute: next);
    }
  }

  /// Closes everything down to the screen of this group and that one as well.
  /// What was open below stays.
  void closeGroup(String groupId) {
    var closed = false;
    popUntil((route) {
      if (closed || route.isFirst) return true;
      closed = route.settings.name == 'group/$groupId';
      return false;
    });
  }
}

/// For what goes on after a screen was closed.
extension AppMessenger on ScaffoldMessengerState {
  /// Disappears on its own. With an action, Flutter would leave it there for
  /// good, on top of whatever comes next.
  void note(String message, {String? action, VoidCallback? onAction}) {
    hideCurrentSnackBar();
    showSnackBar(
      SnackBar(
        content: Text(message),
        duration: Duration(seconds: action == null ? 4 : 8),
        persist: false,
        action:
            action == null
                ? null
                : SnackBarAction(label: action, onPressed: onAction!),
      ),
    );
  }

  /// See [AppContext.save].
  Future<bool> save(AppLocalizations l, Future<void> Function() write) async {
    try {
      await write();
      return true;
    } on DatabaseException {
      if (mounted) note(l.notSaved);
      return false;
    }
  }
}
