import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../app/context.dart';
import '../../core/money/giro_code.dart';
import '../../widgets/prompt.dart';

/// The own account number. It stays in the keychain of this device and is
/// never sent to the server.
final ibanProvider = AsyncNotifierProvider<IbanNotifier, String?>(
  IbanNotifier.new,
);

class IbanNotifier extends AsyncNotifier<String?> {
  static const _key = 'own_iban';
  static const _storage = FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
  );

  @override
  Future<String?> build() => _storage.read(key: _key);

  Future<void> set(String? iban) async {
    iban == null || iban.isEmpty
        ? await _storage.delete(key: _key)
        : await _storage.write(key: _key, value: iban);
    ref.invalidateSelf();
    await future;
  }
}

Future<void> enterIban(BuildContext context, WidgetRef ref) async {
  final l = context.l10n;
  final current = ref.read(ibanProvider).valueOrNull;
  final text = await promptText(
    context,
    title: l.yourIban,
    initial: current == null ? '' : GiroCode.prettyIban(current),
    help: l.ibanHint,
    capitalization: TextCapitalization.characters,
    check:
        (t) =>
            t.isEmpty || GiroCode.normalizeIban(t) != null
                ? null
                : GiroCode.isOutside(t)
                ? l.ibanOutside
                : l.ibanInvalid,
  );
  if (text == null) return;
  await ref.read(ibanProvider.notifier).set(GiroCode.normalizeIban(text));
}
