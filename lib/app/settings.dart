import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/money/currency.dart';

/// Opened once at the start, see main.dart.
final prefsProvider = Provider<SharedPreferences>(
  (_) => throw UnimplementedError(),
);

class Settings {
  const Settings({
    required this.name,
    required this.currency,
    required this.themeMode,
    required this.welcomed,
  });

  /// Suggested as the own name in new groups. Never sent on its own.
  final String name;

  /// Suggested currency of new groups.
  final String currency;
  final ThemeMode themeMode;

  /// The start screen was completed.
  final bool welcomed;
}

final settingsProvider = NotifierProvider<SettingsNotifier, Settings>(
  SettingsNotifier.new,
);

/// The keys are those of older app versions, so settings survive the update.
class SettingsNotifier extends Notifier<Settings> {
  static const _name = 'display_name';
  static const _currency = 'default_currency';
  static const _theme = 'theme_mode';
  static const _welcomed = 'onboarding_complete';

  SharedPreferences get _prefs => ref.read(prefsProvider);

  @override
  Settings build() => _read();

  Settings _read() {
    final theme = _prefs.getInt(_theme) ?? 0;
    return Settings(
      name: _prefs.getString(_name) ?? '',
      currency: _prefs.getString(_currency) ?? _localCurrency(),
      themeMode: ThemeMode.values[theme.clamp(0, ThemeMode.values.length - 1)],
      welcomed: _prefs.getBool(_welcomed) ?? false,
    );
  }

  /// The currency of the region the phone is set to.
  static String _localCurrency() {
    final locale = WidgetsBinding.instance.platformDispatcher.locale;
    try {
      final code =
          NumberFormat.simpleCurrency(
            locale: '${locale.languageCode}_${locale.countryCode ?? ''}',
          ).currencyName;
      if (code != null && Currency.isKnown(code)) return code;
    } catch (_) {
      // Unknown region.
    }
    return 'EUR';
  }

  Future<void> setName(String v) => _set(() => _prefs.setString(_name, v));
  Future<void> setCurrency(String v) =>
      _set(() => _prefs.setString(_currency, v));
  Future<void> setThemeMode(ThemeMode v) =>
      _set(() => _prefs.setInt(_theme, v.index));
  Future<void> setWelcomed() => _set(() => _prefs.setBool(_welcomed, true));

  Future<void> _set(Future<void> Function() write) async {
    await write();
    state = _read();
  }
}
