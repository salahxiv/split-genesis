import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/context.dart';
import '../../app/providers.dart';
import '../../app/settings.dart';
import '../../core/money/giro_code.dart';
import '../../sync/cloud.dart';
import '../../widgets/common.dart';
import '../../widgets/money_input.dart';
import '../../widgets/prompt.dart';
import '../sharing/invite_code.dart';
import '../sharing/join_screen.dart';
import '../settle/bank_details.dart';
import 'privacy_screen.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final settings = ref.watch(settingsProvider);
    final notifier = ref.watch(settingsProvider.notifier);
    final iban = ref.watch(ibanProvider).valueOrNull;
    final hasCloud = ref.watch(cloudProvider) != null;
    return Scaffold(
      appBar: AppBar(title: Text(l.settings)),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 32),
        children: [
          ListTile(
            title: Text(l.yourName),
            subtitle: Text(settings.name.isEmpty ? l.nameHint : settings.name),
            trailing: const Icon(Icons.edit_outlined),
            onTap: () async {
              final name = await promptText(
                context,
                title: l.yourName,
                initial: settings.name,
                help: l.nameHint,
                capitalization: TextCapitalization.words,
              );
              if (name != null) await notifier.setName(name);
            },
          ),
          ListTile(
            title: Text(l.defaultCurrency),
            subtitle: Text(settings.currency),
            trailing: const Icon(Icons.expand_more),
            onTap: () async {
              final code = await pickCurrency(
                context,
                selected: settings.currency,
              );
              if (code != null) await notifier.setCurrency(code);
            },
          ),
          ListTile(
            title: Text(l.yourIban),
            subtitle: Text(
              iban == null ? l.ibanHint : GiroCode.prettyIban(iban),
            ),
            trailing: const Icon(Icons.edit_outlined),
            onTap: () => enterIban(context, ref),
          ),
          SectionTitle(l.appearance),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
            child: SegmentedButton(
              showSelectedIcon: false,
              segments: [
                ButtonSegment(
                  value: ThemeMode.system,
                  label: Text(l.themeSystem),
                ),
                ButtonSegment(
                  value: ThemeMode.light,
                  label: Text(l.themeLight),
                ),
                ButtonSegment(value: ThemeMode.dark, label: Text(l.themeDark)),
              ],
              selected: {settings.themeMode},
              onSelectionChanged: (v) => notifier.setThemeMode(v.single),
            ),
          ),
          if (hasCloud) ...[
            SectionTitle(l.newDevice),
            ListTile(
              title: Text(l.createRecovery),
              subtitle: Text(l.createRecoveryHint),
              onTap: () => _createCode(context, ref),
            ),
            ListTile(
              title: Text(l.useRecovery),
              subtitle: Text(l.useRecoveryHint),
              onTap: () => useRecoveryCode(context, ref),
            ),
          ],
          SectionTitle(l.about),
          ListTile(
            title: Text(l.privacy),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push(const PrivacyScreen()),
          ),
          ListTile(
            title: Text(l.licenses),
            trailing: const Icon(Icons.chevron_right),
            onTap:
                () => showLicensePage(
                  context: context,
                  applicationName: 'Split Genesis',
                ),
          ),
          if (hasCloud)
            ListTile(
              title: Text(
                l.deleteAccount,
                style: context.text.titleMedium?.copyWith(
                  color: context.colors.owes,
                ),
              ),
              subtitle: Text(l.deleteAccountHint),
              onTap: () => _deleteAccount(context, ref),
            ),
        ],
      ),
    );
  }

  Future<void> _createCode(BuildContext context, WidgetRef ref) async {
    final l = context.l10n;
    final cloud = ref.read(cloudProvider)!;
    // Without a shared group there is nothing on the server to get back.
    final groups = await ref.read(groupsProvider.future);
    if (!context.mounted) return;
    if (!groups.any((g) => g.isShared)) {
      context.say(l.recoveryNothing);
      return;
    }
    final code = await context.attempt(cloud.createRecoveryCode);
    if (code == null || !context.mounted) return;
    await showDialog<void>(
      context: context,
      builder:
          (context) => AlertDialog(
            title: Text(l.recoveryCode),
            scrollable: true,
            content: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SelectableText(
                  InviteCode.pretty(code),
                  style: context.text.titleLarge,
                ),
                const SizedBox(height: 12),
                Text(l.recoveryKeep),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () async {
                  await Clipboard.setData(
                    ClipboardData(text: InviteCode.pretty(code)),
                  );
                  if (context.mounted) context.say(l.copied);
                },
                child: Text(l.copy),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text(l.done),
              ),
            ],
          ),
    );
  }

  Future<void> _deleteAccount(BuildContext context, WidgetRef ref) async {
    final l = context.l10n;
    final yes = await context.confirm(
      title: l.deleteAccount,
      body: l.deleteAccountBody,
      action: l.delete,
    );
    if (!yes || !context.mounted) return;
    final done = await context.attempt(() async {
      await ref.read(sharingProvider)!.deleteAccount();
      return true;
    });
    if (done != null && context.mounted) context.say(l.accountDeleted);
  }
}

/// Brings back the shared groups on a new device.
Future<bool> useRecoveryCode(BuildContext context, WidgetRef ref) async {
  final l = context.l10n;
  final text = await promptText(
    context,
    title: l.useRecovery,
    hint: 'ABCD-EFGH-JKMN-PQRS-TVWX',
    capitalization: TextCapitalization.characters,
    action: l.next,
    check:
        (t) =>
            InviteCode.normalize(t, InviteCode.recoveryLength) == null
                ? l.codeInvalid
                : null,
  );
  if (text == null || !context.mounted) return false;
  final code = InviteCode.normalize(text, InviteCode.recoveryLength)!;
  final result = await context.attempt(
    () => ref.read(sharingProvider)!.recover(code),
  );
  if (result == null || !context.mounted) return false;
  final (status, count) = result;
  context.say(
    status == CodeStatus.ok ? l.recovered(count) : codeProblem(context, status),
  );
  return status == CodeStatus.ok;
}
