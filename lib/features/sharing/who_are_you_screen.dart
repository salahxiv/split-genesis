import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/context.dart';
import '../../app/providers.dart';
import '../../app/settings.dart';
import '../../widgets/common.dart';
import '../../widgets/with_group.dart';
import '../groups/group_settings_screen.dart';

/// Connects this device with a person of the group. Asking is the only safe
/// way: the same name can belong to two people.
class WhoAreYouScreen extends ConsumerStatefulWidget {
  const WhoAreYouScreen({super.key, required this.groupId});

  final String groupId;

  @override
  ConsumerState<WhoAreYouScreen> createState() => _WhoAreYouScreenState();
}

class _WhoAreYouScreenState extends ConsumerState<WhoAreYouScreen> {
  var _busy = false;

  Future<void> _choose(String memberId) async {
    final navigator = Navigator.of(context);
    final route = ModalRoute.of(context)!;
    final sharing = ref.read(sharingProvider);
    setState(() => _busy = true);
    final done = await context.attempt(() async {
      if (sharing == null) {
        await ref.read(storeProvider).setMyMember(widget.groupId, memberId);
      } else {
        await sharing.chooseMember(widget.groupId, memberId);
      }
      return true;
    });
    if (!mounted) return;
    setState(() => _busy = false);
    if (done != null) navigator.close(route);
  }

  @override
  Widget build(BuildContext context) => WithGroup(
    id: widget.groupId,
    builder: (context, g) {
      final l = context.l10n;
      final taken = {
        for (final a in ref.watch(accessProvider(g.id)).valueOrNull ?? const [])
          if (!a.isMe) a.memberId,
      };
      return Scaffold(
        appBar: AppBar(),
        body: AbsorbPointer(
          absorbing: _busy,
          child: ListView(
            children: [
              Lead(l.whoAreYou, sub: l.whoAreYouHint),
              const SizedBox(height: 12),
              for (final m in g.active)
                ListTile(
                  title: Text(m.name),
                  subtitle:
                      taken.contains(m.id) ? Text(l.usedOnOtherDevice) : null,
                  selected: m.id == g.me,
                  trailing: m.id == g.me ? const Icon(Icons.check) : null,
                  onTap: () => _choose(m.id),
                ),
              ListTile(
                leading: const Icon(Icons.add),
                title: Text(l.notInTheList),
                onTap: () async {
                  final id = await addMember(
                    context,
                    ref,
                    g,
                    initial: ref.read(settingsProvider).name,
                  );
                  if (id != null && mounted) await _choose(id);
                },
              ),
              if (_busy) const Center(child: CircularProgressIndicator()),
            ],
          ),
        ),
      );
    },
  );
}
