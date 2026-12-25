import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../app/context.dart';
import '../../app/settings.dart';
import '../../core/money/giro_code.dart';
import '../../widgets/common.dart';
import '../../widgets/prompt.dart';
import 'bank_details.dart';

/// Shown by the person who gets money. The other one scans it with a banking
/// app, and receiver, amount and purpose are filled in.
class GiroCodeScreen extends ConsumerWidget {
  const GiroCodeScreen({
    super.key,
    required this.cents,
    required this.groupName,
    required this.from,
  });

  final int cents;
  final String groupName;
  final String from;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final iban = ref.watch(ibanProvider).valueOrNull;
    final name = ref.watch(settingsProvider).name;
    final content =
        iban == null
            ? null
            : GiroCode.build(
              iban: iban,
              name: name,
              cents: cents,
              purpose: groupName,
            );
    Future<void> copy(String text) async {
      await Clipboard.setData(ClipboardData(text: text));
      if (context.mounted) context.say(l.copied);
    }

    return Scaffold(
      appBar: AppBar(title: Text(l.showGiroCode)),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          Lead(
            context.money.format(cents, 'EUR'),
            sub: content == null ? l.giroNeedsIban : l.giroHint(from),
          ),
          if (content == null) ...[
            ListTile(
              title: Text(l.yourName),
              subtitle: Text(name.isEmpty ? l.missing : name),
              trailing: const Icon(Icons.edit_outlined),
              onTap: () async {
                final text = await promptText(
                  context,
                  title: l.yourName,
                  initial: name,
                  capitalization: TextCapitalization.words,
                );
                if (text != null) {
                  await ref.read(settingsProvider.notifier).setName(text);
                }
              },
            ),
            ListTile(
              title: Text(l.yourIban),
              subtitle: Text(
                iban == null ? l.missing : GiroCode.prettyIban(iban),
              ),
              trailing: const Icon(Icons.edit_outlined),
              onTap: () => enterIban(context, ref),
            ),
          ] else ...[
            const SizedBox(height: 16),
            Center(
              child: Container(
                color: Colors.white,
                padding: const EdgeInsets.all(16),
                child: QrImageView(
                  data: content,
                  size: 240,
                  padding: EdgeInsets.zero,
                  // Required by the standard.
                  errorCorrectionLevel: QrErrorCorrectLevel.M,
                  semanticsLabel: l.showGiroCode,
                ),
              ),
            ),
            const SizedBox(height: 16),
            ListTile(
              title: Text(GiroCode.prettyIban(iban!)),
              subtitle: Text(name),
              trailing: IconButton(
                tooltip: l.copyIban,
                icon: const Icon(Icons.copy),
                onPressed: () => copy(iban),
              ),
              onTap: () => enterIban(context, ref),
            ),
          ],
        ],
      ),
    );
  }
}
