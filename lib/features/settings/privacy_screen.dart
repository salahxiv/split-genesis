import 'package:flutter/material.dart';

import '../../app/context.dart';
import '../../widgets/common.dart';

/// What happens with the data, in a few sentences that match what the app
/// does. The long version is PRIVACY_POLICY.md.
class PrivacyScreen extends StatelessWidget {
  const PrivacyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Scaffold(
      appBar: AppBar(title: Text(l.privacy)),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 32),
        children: [
          Lead(l.privacyLead),
          for (final (title, text) in [
            (l.privacyLocalTitle, l.privacyLocal),
            (l.privacySharedTitle, l.privacyShared),
            (l.privacyRatesTitle, l.privacyRates),
            (l.privacyNoneTitle, l.privacyNone),
            (l.privacyDeleteTitle, l.privacyDelete),
          ]) ...[
            SectionTitle(title),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Text(text, style: context.text.bodyLarge),
            ),
          ],
        ],
      ),
    );
  }
}
