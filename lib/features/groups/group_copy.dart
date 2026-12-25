import 'package:uuid/uuid.dart';

import '../../data/store.dart';
import '../../domain/models.dart';

/// Turns a group that can no longer be shared into an own one that can be
/// edited again. Returns the id of the copy.
///
/// Deleted expenses of a repetition come along as deleted, otherwise the
/// repetition would create them again.
Future<String> continueAsCopy(Store store, String groupId) async {
  final row = await store.group(groupId);
  final id = const Uuid().v4();
  await store.createGroup(
    id: id,
    myMemberId: row!.myMemberId,
    createdAt: row.createdAt,
    writes: [
      for (final e in await store.entries(groupId, includeDeleted: true))
        if (!e.deleted || e.payload['recurring'] != null) ...[
          Write(
            e.type,
            e.type == EntryType.group ? id : e.id,
            e.payload,
            createdAt: e.createdAt,
          ),
          if (e.deleted) Write.delete(e.type, e.id),
        ],
    ],
  );
  await store.forgetGroup(groupId);
  return id;
}
