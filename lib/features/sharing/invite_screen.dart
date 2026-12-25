import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';

import '../../app/context.dart';
import '../../app/providers.dart';
import '../../data/store.dart';
import '../../domain/group_data.dart';
import '../../sync/cloud.dart';
import '../../widgets/common.dart';
import '../../widgets/with_group.dart';
import 'invite_code.dart';

/// Shares a group: link, QR code and code, who has access, and how to end it.
class InviteScreen extends ConsumerStatefulWidget {
  const InviteScreen({super.key, required this.groupId});

  final String groupId;

  @override
  ConsumerState<InviteScreen> createState() => _InviteScreenState();
}

class _InviteScreenState extends ConsumerState<InviteScreen> {
  Invite? _invite;
  var _busy = false;

  void _refresh() {
    ref
      ..invalidate(invitesProvider(widget.groupId))
      ..invalidate(accessProvider(widget.groupId));
  }

  Future<void> _create() async {
    final sharing = ref.read(sharingProvider);
    if (sharing == null) return;
    setState(() => _busy = true);
    final invite = await context.attempt(() => sharing.invite(widget.groupId));
    if (!mounted) return;
    setState(() {
      _busy = false;
      _invite = invite ?? _invite;
    });
    _refresh();
  }

  Future<void> _backUp() async {
    setState(() => _busy = true);
    final done = await context.attempt(() async {
      await ref.read(sharingProvider)!.turnOn(widget.groupId);
      return true;
    });
    if (!mounted) return;
    setState(() => _busy = false);
    if (done == null) return;
    _refresh();
    context.say(context.l10n.backedUp);
  }

  Future<void> _send(GroupData g, Invite invite, BuildContext button) async {
    // iPads need to know where the share sheet belongs.
    final box = button.findRenderObject() as RenderBox?;
    await Share.share(
      context.l10n.inviteMessage(
        g.info.name,
        InviteCode.link(invite.code!),
        InviteCode.pretty(invite.code!),
      ),
      sharePositionOrigin:
          box == null ? null : box.localToGlobal(Offset.zero) & box.size,
    );
  }

  @override
  Widget build(BuildContext context) => WithGroup(
    id: widget.groupId,
    builder: (context, g) {
      final l = context.l10n;
      final available = ref.watch(sharingProvider) != null;
      final invite = _invite;
      final code = invite?.code;
      return Scaffold(
        appBar: AppBar(title: Text(l.invite)),
        body: ListView(
          padding: const EdgeInsets.only(bottom: 24),
          children: [
            if (!available)
              Lead(l.sharingUnavailable, sub: l.sharingUnavailableHint)
            else if (code == null)
              Lead(
                l.inviteTitle(g.info.name),
                sub: g.isShared ? l.inviteHint : l.inviteHintFirst,
              )
            else ...[
              Lead(l.inviteReady, sub: l.inviteScanHint),
              _Code(code: code),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Text(
                  l.inviteValid(
                    context.shortDay(invite!.expiresAt.toLocal()),
                    invite.maxUses,
                  ),
                  textAlign: TextAlign.center,
                  style: context.text.bodySmall,
                ),
              ),
            ],
            if (available && !g.isShared)
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: TextButton(
                    onPressed: _busy ? null : _backUp,
                    child: Text(l.onlyBackUp),
                  ),
                ),
              ),
            if (available && g.isShared) ...[
              _OpenInvites(
                groupId: g.id,
                onRevoked: (id) {
                  if (_invite?.id == id) setState(() => _invite = null);
                  _refresh();
                },
              ),
              _AccessList(
                group: g,
                onChanged: () {
                  // The server ends all open invitations as well.
                  setState(() => _invite = null);
                  _refresh();
                },
              ),
            ],
          ],
        ),
        bottomNavigationBar:
            !available || g.row.syncState == GroupSyncState.removed
                ? null
                : code == null
                ? BottomAction(
                  label: l.createInvite,
                  busy: _busy,
                  onPressed: _create,
                )
                : Builder(
                  builder:
                      (button) => BottomAction(
                        label: l.sendInvite,
                        onPressed: () => _send(g, invite!, button),
                      ),
                ),
      );
    },
  );
}

class _Code extends StatelessWidget {
  const _Code({required this.code});

  final String code;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Column(
      children: [
        const SizedBox(height: 16),
        // Always dark on light, or cameras cannot read it.
        Container(
          color: Colors.white,
          padding: const EdgeInsets.all(16),
          child: QrImageView(
            data: InviteCode.link(code),
            size: 220,
            padding: EdgeInsets.zero,
            semanticsLabel: l.qrCode,
          ),
        ),
        const SizedBox(height: 8),
        TextButton.icon(
          onPressed: () async {
            await Clipboard.setData(
              ClipboardData(text: InviteCode.pretty(code)),
            );
            if (context.mounted) context.say(l.copied);
          },
          icon: const Icon(Icons.copy, size: 18),
          label: Text(
            InviteCode.pretty(code),
            style: context.text.titleLarge?.copyWith(
              color: context.colors.pen,
              letterSpacing: 1,
            ),
          ),
        ),
      ],
    );
  }
}

class _OpenInvites extends ConsumerWidget {
  const _OpenInvites({required this.groupId, required this.onRevoked});

  final String groupId;
  final ValueChanged<String> onRevoked;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final invites = ref.watch(invitesProvider(groupId)).valueOrNull;
    if (invites == null || invites.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionTitle(l.openInvites),
        for (final i in invites)
          ActionRow(
            title: l.validUntil(context.shortDay(i.expiresAt.toLocal())),
            subtitle: l.usedTimes(i.uses, i.maxUses),
            action: l.revoke,
            onAction: () async {
              final done = await context.attempt(() async {
                await ref.read(cloudProvider)!.revokeInvite(groupId, i.id);
                return true;
              });
              if (done != null) onRevoked(i.id);
            },
          ),
      ],
    );
  }
}

class _AccessList extends ConsumerWidget {
  const _AccessList({required this.group, required this.onChanged});

  final GroupData group;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final access = ref.watch(accessProvider(group.id));
    final list = access.valueOrNull;
    if (list == null) {
      return access.hasError
          ? Padding(
            padding: const EdgeInsets.all(20),
            child: Text(l.noConnection, style: context.text.bodySmall),
          )
          : const SizedBox.shrink();
    }
    final amOwner = list.any((a) => a.isMe && a.isOwner);
    final byPerson = {for (final a in list) a.person: a};
    String? inviter(Access a) {
      final by = byPerson[a.invitedBy];
      return by == null ? null : _name(context, by);
    }

    // Everybody picks their own name. Two people with the same one stand out.
    bool doubled(Access a) =>
        a.memberId != null &&
        list.any((b) => b.memberId == a.memberId && b.person != a.person);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionTitle(l.whoHasAccess),
        for (final a in list)
          ActionRow(
            title: _name(context, a),
            subtitle: [
              if (a.isMe) l.thisDevice,
              if (a.isOwner) l.owner,
              l.since(context.shortDay(a.joinedAt.toLocal())),
              if (inviter(a) case final name?) l.invitedBy(name),
              if (doubled(a)) l.sameNameTwice,
            ].join(', '),
            action: l.remove,
            onAction:
                amOwner && !a.isMe
                    ? () => _remove(context, ref, list, a)
                    : null,
          ),
      ],
    );
  }

  String _name(BuildContext context, Access a) =>
      a.memberId == null ? context.l10n.notChosenYet : group.name(a.memberId);

  Future<void> _remove(
    BuildContext context,
    WidgetRef ref,
    List<Access> list,
    Access a,
  ) async {
    final l = context.l10n;
    final me = list.firstWhere((x) => x.isMe);
    final own = a.person == me.person;
    final invited = own ? const <Access>[] : _invitedBy(list, a, me);
    var withInvited = false;
    final yes = await showDialog<bool>(
      context: context,
      builder:
          (context) => StatefulBuilder(
            builder:
                (context, setState) => AlertDialog(
                  title: Text(l.endAccess),
                  scrollable: true,
                  content: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(own ? l.endAccessOwn : l.endAccessHint),
                      if (invited.isNotEmpty)
                        CheckboxListTile(
                          contentPadding: EdgeInsets.zero,
                          controlAffinity: ListTileControlAffinity.leading,
                          title: Text(l.endAccessInvited),
                          subtitle: Text(
                            invited.map((x) => _name(context, x)).join(', '),
                          ),
                          value: withInvited,
                          onChanged: (v) => setState(() => withInvited = v!),
                        ),
                    ],
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(context, false),
                      child: Text(l.cancel),
                    ),
                    TextButton(
                      onPressed: () => Navigator.pop(context, true),
                      style: TextButton.styleFrom(
                        foregroundColor: context.colors.owes,
                      ),
                      child: Text(l.remove),
                    ),
                  ],
                ),
          ),
    );
    if (yes != true || !context.mounted) return;
    final done = await context.attempt(() async {
      await ref
          .read(cloudProvider)!
          .removeAccess(group.id, a.id, withInvited: withInvited);
      return true;
    });
    if (done != null) onChanged();
  }

  /// One entry for every person who came by an invitation of [a], directly or
  /// through others.
  static List<Access> _invitedBy(List<Access> list, Access a, Access me) {
    final found = {a.person: a};
    for (var before = 0; before != found.length;) {
      before = found.length;
      for (final x in list) {
        if (x.person != me.person && found.containsKey(x.invitedBy)) {
          found.putIfAbsent(x.person, () => x);
        }
      }
    }
    return [...found.values.skip(1)];
  }
}
