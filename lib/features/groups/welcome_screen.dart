import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/context.dart';
import '../../app/providers.dart';
import '../../app/settings.dart';
import '../../widgets/common.dart';
import '../settings/settings_screen.dart';
import '../sharing/join_screen.dart';
import 'group_editor_screen.dart';

/// Shown once. One page, no account, no questions.
class WelcomeScreen extends ConsumerWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    Future<void> leave() => ref.read(settingsProvider.notifier).setWelcomed();
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.symmetric(vertical: 32),
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Text('Split Genesis', style: context.text.titleSmall),
            ),
            Lead(l.welcomeTitle),
            const SizedBox(height: 8),
            for (final text in [
              l.welcomeExact,
              l.welcomeOffline,
              l.welcomeNoAccount,
            ])
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
                child: Text(text, style: context.text.bodyLarge),
              ),
            const SizedBox(height: 16),
            if (ref.watch(cloudProvider) != null)
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: TextButton(
                    onPressed: () async {
                      if (await useRecoveryCode(context, ref)) await leave();
                    },
                    child: Text(l.useRecovery),
                  ),
                ),
              ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(20, 8, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            FilledButton(
              onPressed: () async {
                final navigator = Navigator.of(context);
                await leave();
                await navigator.push(
                  MaterialPageRoute<void>(
                    builder: (_) => const GroupEditorScreen(),
                  ),
                );
              },
              child: Text(l.createFirstGroup),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
              ),
              onPressed: () => context.push(const JoinScreen()),
              child: Text(l.haveInvite),
            ),
          ],
        ),
      ),
    );
  }
}
