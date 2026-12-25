import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../app/context.dart';
import '../../app/providers.dart';
import '../../data/store.dart';
import '../../domain/group_data.dart';
import '../../domain/models.dart';
import '../../widgets/common.dart';
import '../../widgets/money_input.dart';
import '../../widgets/prompt.dart';
import '../../widgets/with_group.dart';
import '../expenses/expense_text.dart';
import '../export/export_service.dart';
import '../sharing/invite_screen.dart';
import '../sharing/who_are_you_screen.dart';
import 'group_editor_screen.dart';
import 'history_screen.dart';

class GroupSettingsScreen extends ConsumerWidget {
  const GroupSettingsScreen({super.key, required this.groupId});

  final String groupId;

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      WithGroup(id: groupId, builder: (context, g) => _build(context, ref, g));

  Widget _build(BuildContext context, WidgetRef ref, GroupData g) {
    final l = context.l10n;
    final store = ref.watch(storeProvider);
    final sharing = ref.watch(sharingProvider);
    final state = g.row.syncState;
    final canEdit = state != GroupSyncState.removed;
    // Only what was changed: somebody else may have edited the rest.
    Future<void> saveGroup(Json change) => context.save(
      () => store.write(g.id, [Write(EntryType.group, g.id, change)]),
    );

    return Scaffold(
      appBar: AppBar(title: Text(l.groupSettings)),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 32),
        children: [
          if (canEdit) ...[
            ListTile(
              title: Text(l.groupName),
              subtitle: Text(g.info.name),
              trailing: const Icon(Icons.edit_outlined),
              onTap: () async {
                final name = await promptText(
                  context,
                  title: l.groupName,
                  initial: g.info.name,
                  maxLength: maxNameLength,
                  check: (t) => t.isEmpty ? l.nameNeeded : null,
                );
                if (name != null) await saveGroup({'name': name});
              },
            ),
            IconChoice(
              selected: g.info.icon,
              onSelected: (key) => saveGroup({'icon': key}),
            ),
            ListTile(
              title: Text(l.currency),
              subtitle: Text(
                g.hasBookings ? l.currencyFixed(g.currency) : g.currency,
              ),
              trailing: g.hasBookings ? null : const Icon(Icons.expand_more),
              onTap:
                  g.hasBookings
                      ? null
                      : () async {
                        final code = await pickCurrency(
                          context,
                          selected: g.currency,
                        );
                        if (code == null) return;
                        // An expense may have arrived in the meantime.
                        final now = await ref.read(groupProvider(g.id).future);
                        if (now == null || !context.mounted) return;
                        if (now.hasBookings) {
                          context.say(l.currencyFixed(now.currency));
                        } else {
                          await saveGroup({'currency': code});
                        }
                      },
            ),
          ],
          SectionTitle(l.membersTitle),
          for (final m in [
            ...g.active,
            ...g.members.values.where((m) => m.removed),
          ])
            ListTile(
              title: Text(m.id == g.me ? l.nameAndYou(m.name) : m.name),
              subtitle:
                  m.removed
                      ? Text(
                        g.balance(m.id) == 0 ? l.formerSettled : l.formerMember,
                      )
                      : null,
              trailing: canEdit ? const Icon(Icons.edit_outlined) : null,
              onTap: canEdit ? () => _member(context, ref, g, m) : null,
            ),
          if (canEdit)
            ListTile(
              leading: const Icon(Icons.add),
              title: Text(l.addPerson),
              onTap: () => addMember(context, ref, g),
            ),
          if (g.recurring.isNotEmpty) ...[
            SectionTitle(l.repetitions),
            for (final r in g.recurring)
              _repetition(context, store, g, r, canEdit: canEdit),
          ],
          SectionTitle(l.storage),
          ListTile(
            title: Text(switch (state) {
              GroupSyncState.local => l.onlyOnThisDevice,
              GroupSyncState.on => l.isShared,
              GroupSyncState.removed => l.noAccess,
            }),
            subtitle: switch (state) {
              GroupSyncState.local => Text(l.onlyOnThisDeviceHint),
              GroupSyncState.on when g.row.lastSyncedAt != null => Text(
                l.lastSynced(context.moment(g.row.lastSyncedAt!)),
              ),
              _ => null,
            },
            trailing: canEdit ? const Icon(Icons.chevron_right) : null,
            onTap:
                canEdit
                    ? () => context.push(InviteScreen(groupId: g.id))
                    : null,
          ),
          if (state == GroupSyncState.on && g.me != null)
            ListTile(
              title: Text(l.whoAreYou),
              subtitle: Text(g.name(g.me)),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.push(WhoAreYouScreen(groupId: g.id)),
            ),
          ListTile(
            title: Text(l.exportTitle),
            subtitle: Text(l.exportHint),
            trailing: const Icon(Icons.ios_share),
            onTap: () => showExport(context, g),
          ),
          ListTile(
            title: Text(l.history),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push(HistoryScreen(groupId: g.id)),
          ),
          ListTile(
            title: Text(l.trash),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push(TrashScreen(groupId: g.id)),
          ),
          const SizedBox(height: 16),
          ListTile(
            title: Text(
              switch (state) {
                GroupSyncState.on => l.leaveGroup,
                _ => l.deleteGroup,
              },
              style: context.text.titleMedium?.copyWith(
                color: context.colors.owes,
              ),
            ),
            onTap: () => _leave(context, ref, g),
          ),
          if (state == GroupSyncState.on && sharing != null)
            _DeleteForAll(group: g),
        ],
      ),
    );
  }

  Future<void> _leave(BuildContext context, WidgetRef ref, GroupData g) async {
    final l = context.l10n;
    final navigator = Navigator.of(context);
    final shared = g.row.syncState == GroupSyncState.on;
    final open = g.me != null && g.balance(g.me!) != 0;
    // Without access they can never be sent any more.
    final unsent =
        g.row.syncState == GroupSyncState.removed
            ? await ref.read(storeProvider).unsentCount(g.id)
            : 0;
    if (!context.mounted) return;
    final yes = await context.confirm(
      title: shared ? l.leaveGroup : l.deleteGroup,
      body: [
        shared ? l.leaveHint : l.deleteHint,
        if (shared && open) l.leaveOpenBalance,
        if (unsent > 0) l.leaveUnsent(unsent),
      ].join('\n\n'),
      action: shared ? l.leave : l.delete,
    );
    if (!yes || !context.mounted) return;
    if (shared) {
      final sharing = ref.read(sharingProvider);
      if (sharing == null) return;
      final lost = await context.attempt(() => sharing.leave(g.id));
      if (lost == null || !context.mounted) return;
      if (lost > 0) {
        final anyway = await context.confirm(
          title: l.leaveGroup,
          body: l.leaveUnsent(lost),
          action: l.leave,
        );
        if (!anyway || !context.mounted) return;
        final done = await context.attempt(
          () => sharing.leave(g.id, evenIfUnsent: true),
        );
        if (done == null) return;
      }
    } else {
      final store = ref.read(storeProvider);
      if (!await context.save(() => store.forgetGroup(g.id))) return;
    }
    navigator.popUntil((r) => r.isFirst);
  }

  Widget _repetition(
    BuildContext context,
    Store store,
    GroupData g,
    Recurring r, {
    required bool canEdit,
  }) {
    final l = context.l10n;
    final e = r.template;
    final title =
        '${expenseTitle(context, e)}, '
        '${context.money.format(e.amount, e.currency)}';
    Future<void> save(Write write) =>
        context.save(() => store.write(g.id, [write]));
    Future<void> delete() async {
      final yes = await context.confirm(
        title: l.stopRepetition,
        body: l.stopRepetitionHint,
        action: l.delete,
      );
      if (yes && context.mounted) {
        await save(Write.delete(EntryType.recurring, r.id));
      }
    }

    // Two separate controls: a SwitchListTile would hide the second one from
    // screen readers.
    return ListTile(
      title: Text(title),
      subtitle: Text(
        r.paused ? l.paused : repeatText(context, r.unit, r.every),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          MergeSemantics(
            child: Semantics(
              label: title,
              child: Switch(
                value: !r.paused,
                onChanged:
                    canEdit
                        ? (on) => save(
                          Write(EntryType.recurring, r.id, {'paused': !on}),
                        )
                        : null,
              ),
            ),
          ),
          IconButton(
            tooltip: l.delete,
            icon: const Icon(Icons.delete_outline),
            onPressed: canEdit ? delete : null,
          ),
        ],
      ),
    );
  }

  Future<void> _member(
    BuildContext context,
    WidgetRef ref,
    GroupData g,
    Member m,
  ) async {
    final l = context.l10n;
    final store = ref.read(storeProvider);
    Future<bool> save(Json change) => context.save(
      () => store.write(g.id, [Write(EntryType.member, m.id, change)]),
    );
    final action = await showModalBottomSheet<String>(
      context: context,
      useSafeArea: true,
      builder:
          (context) => ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.only(bottom: 24),
            children: [
              ListTile(
                title: Text(l.rename),
                onTap: () => Navigator.pop(context, 'rename'),
              ),
              ListTile(
                title: Text(m.removed ? l.bringBack : l.removeFromGroup),
                subtitle: m.removed ? null : Text(l.removeHint),
                onTap: () => Navigator.pop(context, 'toggle'),
              ),
            ],
          ),
    );
    if (action == null || !context.mounted) return;
    if (action == 'rename') {
      final name = await promptText(
        context,
        title: l.rename,
        initial: m.name,
        maxLength: maxNameLength,
        capitalization: TextCapitalization.words,
        check: (t) => _nameProblem(context, g, t, except: m.id),
      );
      if (name != null && context.mounted) await save({'name': name});
    } else {
      if (!await save({'removed': !m.removed}) || m.removed) return;
      final ended =
          !g.isShared ||
          await (ref.read(sharingProvider)?.endAccessOf(g.id, m.id) ?? false);
      if (context.mounted) {
        context.say(ended ? l.removed(m.name) : l.removedStillAccess(m.name));
      }
    }
  }
}

String? _nameProblem(
  BuildContext context,
  GroupData g,
  String name, {
  String? except,
}) {
  if (name.isEmpty) return context.l10n.nameNeeded;
  final taken = g.active.any(
    (m) => m.id != except && m.name.toLowerCase() == name.toLowerCase(),
  );
  return taken ? context.l10n.nameTaken : null;
}

/// Asks for a name and adds the person. Returns the new id.
Future<String?> addMember(
  BuildContext context,
  WidgetRef ref,
  GroupData g, {
  String initial = '',
}) async {
  final name = await promptText(
    context,
    title: context.l10n.addPerson,
    initial: initial,
    hint: context.l10n.name,
    maxLength: maxNameLength,
    capitalization: TextCapitalization.words,
    check: (t) => _nameProblem(context, g, t),
  );
  if (name == null || !context.mounted) return null;
  final id = const Uuid().v4();
  final saved = await context.save(
    () => ref.read(storeProvider).write(g.id, [
      Write(EntryType.member, id, Member(id: id, name: name).toJson()),
    ]),
  );
  return saved ? id : null;
}

/// Only shown to the owner. Asks the server who that is.
class _DeleteForAll extends ConsumerWidget {
  const _DeleteForAll({required this.group});

  final GroupData group;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final access = ref.watch(accessProvider(group.id)).valueOrNull;
    if (access == null || !access.any((a) => a.isMe && a.isOwner)) {
      return const SizedBox.shrink();
    }
    return ListTile(
      title: Text(
        l.deleteForAll,
        style: context.text.titleMedium?.copyWith(color: context.colors.owes),
      ),
      onTap: () async {
        final navigator = Navigator.of(context);
        final yes = await context.confirm(
          title: l.deleteForAll,
          body: l.deleteForAllHint,
          action: l.delete,
        );
        if (!yes || !context.mounted) return;
        final done = await context.attempt(() async {
          await ref.read(sharingProvider)!.deleteForEverybody(group.id);
          return true;
        });
        if (done != null) navigator.popUntil((r) => r.isFirst);
      },
    );
  }
}
