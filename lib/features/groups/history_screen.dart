import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/context.dart';
import '../../app/providers.dart';
import '../../data/store.dart';
import '../../domain/group_data.dart';
import '../../domain/models.dart';
import '../../widgets/common.dart';
import '../../widgets/one_at_a_time.dart';
import '../../widgets/with_group.dart';
import 'notices.dart';

/// Who changed what and when, for a group or for a single entry.
class HistoryList extends ConsumerWidget {
  const HistoryList({super.key, required this.group, this.type, this.entryId});

  final GroupData group;
  final EntryType? type;
  final String? entryId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    return FutureBuilder(
      // [group] is a new object after every change, so this stays current.
      key: ObjectKey(group),
      future: ref
          .watch(storeProvider)
          .history(group.id, type: type, entryId: entryId),
      builder:
          (context, snapshot) => Column(
            children: [
              for (final c in snapshot.data ?? const <Change>[])
                ListTile(
                  title: Text(
                    _sentence(context, c),
                    style: context.text.bodyMedium,
                  ),
                  subtitle: Text(context.moment(c.at)),
                ),
              if (snapshot.data?.isEmpty ?? false)
                ListTile(title: Text(l.historyEmpty)),
            ],
          ),
    );
  }

  String _sentence(BuildContext context, Change c) {
    final l = context.l10n;
    final who =
        c.memberId == null || !group.members.containsKey(c.memberId)
            ? l.somebody
            : group.name(c.memberId);
    final what = entryName(context, group, c.type, c.payload);
    return switch (c.kind) {
      ChangeKind.created => l.historyCreated(who, what),
      ChangeKind.updated => l.historyUpdated(who, what),
      ChangeKind.deleted => l.historyDeleted(who, what),
      ChangeKind.restored => l.historyRestored(who, what),
    };
  }
}

class HistoryScreen extends StatelessWidget {
  const HistoryScreen({super.key, required this.groupId});

  final String groupId;

  @override
  Widget build(BuildContext context) => WithGroup(
    id: groupId,
    builder:
        (context, g) => Scaffold(
          appBar: AppBar(title: Text(context.l10n.history)),
          body: ListView(children: [HistoryList(group: g)]),
        ),
  );
}

/// Deleted expenses and payments. They can be brought back at any time.
class TrashScreen extends ConsumerWidget {
  const TrashScreen({super.key, required this.groupId});

  final String groupId;

  @override
  Widget build(BuildContext context, WidgetRef ref) => WithGroup(
    id: groupId,
    builder: (context, g) {
      final l = context.l10n;
      final store = ref.watch(storeProvider);
      return Scaffold(
        appBar: AppBar(title: Text(l.trash)),
        body: OneAtATime(
          builder:
              (context, run) => FutureBuilder(
                key: ObjectKey(g),
                future: store.entries(g.id, includeDeleted: true),
                builder: (context, snapshot) {
                  final data = snapshot.data;
                  if (data == null) return const SizedBox.shrink();
                  final deleted = [
                    for (final e in data)
                      if (e.deleted &&
                          (e.type == EntryType.expense ||
                              e.type == EntryType.payment))
                        e,
                  ]..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
                  if (deleted.isEmpty) return Lead(l.trashEmpty);
                  return ListView(
                    children: [
                      for (final e in deleted)
                        ActionRow(
                          title: entryName(context, g, e.type, e.payload),
                          subtitle: context.money.format(
                            (e.payload['amount'] as num? ?? 0).toInt(),
                            e.payload['currency'] as String? ?? g.currency,
                          ),
                          action: l.restore,
                          onAction:
                              g.row.syncState == GroupSyncState.removed
                                  ? null
                                  : () => run(() async {
                                    final done = await context.save(
                                      () => store.write(g.id, [
                                        Write.restore(e.type, e.id),
                                      ]),
                                    );
                                    if (done && context.mounted) {
                                      context.say(l.restored);
                                    }
                                  }),
                        ),
                    ],
                  );
                },
              ),
        ),
      );
    },
  );
}
