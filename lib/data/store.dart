import 'dart:async';

import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

import '../domain/models.dart';
import '../sync/merge.dart';
import '../sync/sync_server.dart';

/// Whether a group exists only on this device or also on the server.
enum GroupSyncState {
  /// Never leaves this device.
  local,

  /// Shared or backed up.
  on,

  /// The server refuses access: this person was removed from the group. The
  /// local copy stays readable.
  removed;

  static GroupSyncState parse(String s) =>
      values.asNameMap()[s] ?? GroupSyncState.local;
}

class GroupRow {
  const GroupRow({
    required this.id,
    required this.myMemberId,
    required this.syncState,
    required this.cursor,
    required this.lastSyncedAt,
    required this.syncError,
    required this.createdAt,
  });

  final String id;
  final String? myMemberId;
  final GroupSyncState syncState;
  final int cursor;
  final DateTime? lastSyncedAt;
  final String? syncError;
  final DateTime createdAt;

  factory GroupRow._from(Map<String, Object?> r) => GroupRow(
    id: r['id'] as String,
    myMemberId: r['my_member_id'] as String?,
    syncState: GroupSyncState.parse(r['sync_state'] as String),
    cursor: r['cursor'] as int,
    lastSyncedAt: DateTime.tryParse(r['last_synced_at'] as String? ?? ''),
    syncError: r['sync_error'] as String?,
    createdAt: DateTime.parse(r['created_at'] as String),
  );
}

class Entry {
  const Entry({
    required this.type,
    required this.id,
    required this.payload,
    required this.deleted,
    required this.version,
    required this.changeId,
    required this.dirty,
    required this.rejected,
    required this.createdAt,
    required this.updatedAt,
  });

  final EntryType type;
  final String id;
  final Json payload;
  final bool deleted;
  final int version;
  final String changeId;

  /// Not yet accepted by the server (only relevant for synced groups).
  final bool dirty;

  /// Why the server refused this entry, null if it did not.
  final String? rejected;
  final DateTime createdAt;
  final DateTime updatedAt;

  static Entry? _from(Map<String, Object?> r) {
    final type = EntryType.tryParse(r['type'] as String);
    if (type == null) return null;
    return Entry(
      type: type,
      id: r['id'] as String,
      payload: decodeJson(r['payload'] as String),
      deleted: r['deleted'] == 1,
      version: r['version'] as int,
      changeId: r['change_id'] as String,
      dirty: r['dirty'] == 1,
      rejected: r['rejected'] as String?,
      createdAt: DateTime.parse(r['created_at'] as String),
      updatedAt: DateTime.parse(r['updated_at'] as String),
    );
  }
}

/// One write. [payload] null keeps the current one (delete, restore).
class Write {
  const Write(
    this.type,
    this.id,
    Json this.payload, {
    this.basedOn,
    this.createdAt,
    this.onlyIfNew = false,
    this.requires,
  }) : deleted = false;

  const Write.delete(this.type, this.id)
    : payload = null,
      basedOn = null,
      deleted = true,
      createdAt = null,
      requires = null,
      onlyIfNew = false;

  const Write.restore(this.type, this.id)
    : payload = null,
      basedOn = null,
      deleted = false,
      createdAt = null,
      requires = null,
      onlyIfNew = false;

  final EntryType type;
  final String id;
  final Json? payload;

  /// What the person saw when they started editing. If somebody else changed
  /// the entry in the meantime, both changes are merged as in a sync instead of
  /// the later one silently winning.
  final Json? basedOn;
  final bool deleted;

  /// Used by the import of old data to keep original dates.
  final DateTime? createdAt;

  /// Skip if the entry exists, even as a deleted one.
  final bool onlyIfNew;

  /// Skip if this other entry was deleted in the meantime.
  final (EntryType, String)? requires;
}

enum ChangeKind { created, updated, deleted, restored }

class Change {
  const Change({
    required this.id,
    required this.type,
    required this.entryId,
    required this.kind,
    required this.payload,
    required this.memberId,
    required this.at,
  });

  final String id;
  final EntryType type;
  final String entryId;
  final ChangeKind kind;
  final Json payload;

  /// Who did it, as far as known.
  final String? memberId;
  final DateTime at;
}

class Conflict {
  const Conflict({
    required this.id,
    required this.type,
    required this.entryId,
    required this.mine,
    required this.theirs,
    required this.theirsDeleted,
    required this.memberId,
    required this.at,
  });

  final String id;
  final EntryType type;
  final String entryId;
  final Json mine;
  final Json theirs;
  final bool theirsDeleted;
  final String? memberId;
  final DateTime at;
}

/// Reads and writes the local database.
///
/// Every write updates the entry, marks it for synchronisation and records the
/// history in one transaction. Nothing here needs a network.
class Store {
  Store(this.db, {DateTime Function()? now, String Function()? newId})
    : _now = now ?? DateTime.now,
      _newId = newId ?? const Uuid().v4;

  final Database db;
  final DateTime Function() _now;
  final String Function() _newId;
  final _changes = StreamController<String>.broadcast();

  /// Ids of groups whose data changed.
  Stream<String> get changes => _changes.stream;

  void _notify(String groupId) {
    if (!_changes.isClosed) _changes.add(groupId);
  }

  Future<void> close() async {
    await _changes.close();
    await db.close();
  }

  String _timestamp() => _now().toUtc().toIso8601String();

  // ---------------------------------------------------------------- reading

  Future<List<GroupRow>> groups() async => [
    for (final r in await db.query('groups', orderBy: 'created_at DESC'))
      GroupRow._from(r),
  ];

  Future<GroupRow?> group(String id) async {
    final rows = await db.query('groups', where: 'id = ?', whereArgs: [id]);
    return rows.isEmpty ? null : GroupRow._from(rows.single);
  }

  Future<List<Entry>> entries(
    String groupId, {
    bool includeDeleted = false,
  }) async {
    final rows = await db.query(
      'entries',
      where: includeDeleted ? 'group_id = ?' : 'group_id = ? AND deleted = 0',
      whereArgs: [groupId],
      orderBy: 'created_at, id',
    );
    return [
      for (final r in rows)
        if (Entry._from(r) case final e?) e,
    ];
  }

  Future<Entry?> entry(String groupId, EntryType type, String id) async {
    final row = await _row(db, groupId, type.name, id);
    return row == null ? null : Entry._from(row);
  }

  Future<List<Change>> history(
    String groupId, {
    EntryType? type,
    String? entryId,
    int limit = 200,
  }) async {
    final rows = await db.query(
      'history',
      where: [
        'group_id = ?',
        if (type != null) 'type = ?',
        if (entryId != null) 'entry_id = ?',
      ].join(' AND '),
      whereArgs: [
        groupId,
        if (type != null) type.name,
        if (entryId != null) entryId,
      ],
      orderBy: 'at DESC, seq DESC, rowid DESC',
      limit: limit,
    );
    return [
      for (final r in rows)
        if (EntryType.tryParse(r['type'] as String) case final t?)
          Change(
            id: r['change_id'] as String,
            type: t,
            entryId: r['entry_id'] as String,
            kind: ChangeKind.values.byName(r['kind'] as String),
            payload: decodeJson(r['payload'] as String),
            memberId: r['member_id'] as String?,
            at: DateTime.parse(r['at'] as String),
          ),
    ];
  }

  Future<List<Conflict>> conflicts(String groupId) async => [
    for (final r in await db.query(
      'conflicts',
      where: 'group_id = ?',
      whereArgs: [groupId],
      orderBy: 'at',
    ))
      if (EntryType.tryParse(r['type'] as String) case final t?)
        Conflict(
          id: r['id'] as String,
          type: t,
          entryId: r['entry_id'] as String,
          mine: decodeJson(r['mine'] as String),
          theirs: decodeJson(r['theirs'] as String),
          theirsDeleted: r['theirs_deleted'] == 1,
          memberId: r['member_id'] as String?,
          at: DateTime.parse(r['at'] as String),
        ),
  ];

  /// Entries that can be sent. Refused ones wait until they are corrected.
  Future<int> pendingCount(String groupId) async =>
      Sqflite.firstIntValue(
        await db.rawQuery(
          'SELECT COUNT(*) FROM entries '
          'WHERE group_id = ? AND dirty = 1 AND rejected IS NULL',
          [groupId],
        ),
      ) ??
      0;

  /// Own changes that only this phone has: waiting, refused, or displaced by
  /// a change of somebody else.
  Future<int> unsentCount(String groupId) => _unsent(db, groupId);

  Future<int> _unsent(DatabaseExecutor on, String groupId) async =>
      Sqflite.firstIntValue(
        await on.rawQuery(
          'SELECT (SELECT COUNT(*) FROM entries WHERE group_id = ? AND dirty = 1)'
          ' + (SELECT COUNT(*) FROM conflicts WHERE group_id = ?)',
          [groupId, groupId],
        ),
      ) ??
      0;

  // ---------------------------------------------------------------- writing

  Future<void> createGroup({
    required String id,
    required List<Write> writes,
    String? myMemberId,
    DateTime? createdAt,
  }) async {
    await db.transaction((txn) async {
      await txn.insert('groups', {
        'id': id,
        'my_member_id': myMemberId,
        'created_at': (createdAt ?? _now()).toUtc().toIso8601String(),
      });
      await _writeAll(txn, id, writes, myMemberId);
    });
    _notify(id);
  }

  /// Returns how many entries were really changed.
  Future<int> write(String groupId, List<Write> writes) async {
    if (writes.isEmpty) return 0;
    final changed = await db.transaction((txn) async {
      final group = await txn.query(
        'groups',
        columns: ['my_member_id'],
        where: 'id = ?',
        whereArgs: [groupId],
      );
      if (group.isEmpty) throw StateError('group $groupId does not exist');
      return _writeAll(
        txn,
        groupId,
        writes,
        group.single['my_member_id'] as String?,
      );
    });
    if (changed > 0) _notify(groupId);
    return changed;
  }

  Future<int> _writeAll(
    Transaction txn,
    String groupId,
    List<Write> writes,
    String? memberId,
  ) async {
    var changed = 0;
    for (final w in writes) {
      if (await _write(txn, groupId, w, memberId)) changed++;
    }
    return changed;
  }

  Future<bool> _write(
    Transaction txn,
    String groupId,
    Write w,
    String? memberId,
  ) async {
    final row = await _row(txn, groupId, w.type.name, w.id);
    if (row != null && w.onlyIfNew) return false;
    if (row == null && w.payload == null) return false;
    if (w.requires case (final type, final id)) {
      final other = await _row(txn, groupId, type.name, id);
      if (other == null || other['deleted'] == 1) return false;
    }

    final changeId = _newId();
    final at = w.createdAt?.toUtc().toIso8601String() ?? _timestamp();
    final Json payload;
    final ChangeKind kind;
    if (row == null) {
      payload = w.payload!;
      kind = ChangeKind.created;
      await txn.insert('entries', {
        'group_id': groupId,
        'type': w.type.name,
        'id': w.id,
        'payload': encodeJson(payload),
        'change_id': changeId,
        'created_at': at,
        'updated_at': at,
      });
    } else {
      final old = decodeJson(row['payload'] as String);
      final wasDeleted = row['deleted'] == 1;
      var deleted = w.deleted;
      // Keep fields written by a newer version of the app.
      final seen = w.basedOn;
      if (seen == null || (!wasDeleted && jsonEquals({...old, ...seen}, old))) {
        payload = {...old, ...?w.payload};
      } else {
        final mine = {...seen, ...?w.payload};
        final merged = mergeEntry(
          type: w.type,
          base: seen,
          mine: mine,
          mineDeleted: false,
          theirs: old,
          theirsDeleted: wasDeleted,
        );
        if (merged.mineLost) {
          await _insertConflict(
            txn,
            groupId,
            type: w.type.name,
            entryId: w.id,
            mine: mine,
            theirs: old,
            theirsDeleted: wasDeleted,
            memberId: await _lastAuthor(txn, groupId, w.type.name, w.id),
          );
        }
        payload = merged.payload;
        deleted = merged.deleted;
      }
      if (jsonEquals(payload, old) && wasDeleted == deleted) return false;
      kind = switch ((wasDeleted, deleted)) {
        (_, true) => ChangeKind.deleted,
        (true, false) => ChangeKind.restored,
        (false, false) => ChangeKind.updated,
      };
      final firstChange = row['dirty'] == 0;
      await _update(txn, row, {
        'payload': encodeJson(payload),
        'deleted': deleted ? 1 : 0,
        'change_id': changeId,
        'dirty': 1,
        'rejected': null,
        'updated_at': at,
        if (firstChange) 'base': row['payload'],
        if (firstChange) 'base_deleted': row['deleted'],
      });
    }
    await txn.insert('history', {
      'change_id': changeId,
      'group_id': groupId,
      'type': w.type.name,
      'entry_id': w.id,
      'kind': kind.name,
      'payload': encodeJson(payload),
      'member_id': memberId,
      'at': at,
    });
    return true;
  }

  Future<void> setMyMember(String groupId, String? memberId) async {
    await db.update(
      'groups',
      {'my_member_id': memberId},
      where: 'id = ?',
      whereArgs: [groupId],
    );
    _notify(groupId);
  }

  /// Removes the group from this device only. With [lose], nothing is removed
  /// if more changes than that never got to the others; returns their number.
  Future<int> forgetGroup(String groupId, {int? lose}) async {
    final unsent = await db.transaction((txn) async {
      final unsent = lose == null ? 0 : await _unsent(txn, groupId);
      if (unsent > (lose ?? 0)) return unsent;
      await txn.delete('groups', where: 'id = ?', whereArgs: [groupId]);
      return 0;
    });
    if (unsent == 0) _notify(groupId);
    return unsent;
  }

  /// Turns a group that can no longer be shared into an own one that can be
  /// edited again. Everything comes along: deleted entries, the history, and
  /// decisions that are still open. Returns the new id.
  Future<String> continueAsCopy(String groupId) async {
    final id = _newId();
    await db.transaction((txn) async {
      final group = await txn.query(
        'groups',
        where: 'id = ?',
        whereArgs: [groupId],
      );
      await txn.insert('groups', {
        'id': id,
        'my_member_id': group.single['my_member_id'],
        'created_at': group.single['created_at'],
      });
      for (final (table, column) in [
        ('entries', 'id'),
        ('history', 'entry_id'),
        ('conflicts', 'entry_id'),
      ]) {
        // Name and currency are an entry with the id of the group.
        await txn.update(
          table,
          {column: id},
          where: "group_id = ? AND type = 'group'",
          whereArgs: [groupId],
        );
        await txn.update(
          table,
          {'group_id': id},
          where: 'group_id = ?',
          whereArgs: [groupId],
        );
      }
      // Should the copy be shared one day, all of it is new to the server. It
      // would take changes with known numbers for repeated ones.
      await txn.update(
        'entries',
        {
          'version': 0,
          'dirty': 1,
          'base': null,
          'base_deleted': 0,
          'rejected': null,
        },
        where: 'group_id = ?',
        whereArgs: [id],
      );
      // Who did what and when stays as it was, before everything that a new
      // server will count.
      await txn.update(
        'history',
        {'seq': 0},
        where: 'group_id = ?',
        whereArgs: [id],
      );
      await txn.delete('groups', where: 'id = ?', whereArgs: [groupId]);
    });
    _notify(groupId);
    _notify(id);
    return id;
  }

  /// Closes a conflict. With [useMine] the own version is written again as a
  /// normal new change on top of the current state.
  Future<void> resolveConflict(
    String groupId,
    String conflictId, {
    required bool useMine,
  }) async {
    await db.transaction((txn) async {
      final rows = await txn.query(
        'conflicts',
        where: 'id = ? AND group_id = ?',
        whereArgs: [conflictId, groupId],
      );
      if (rows.isEmpty) return;
      final c = rows.single;
      final type = EntryType.tryParse(c['type'] as String);
      if (useMine && type != null) {
        final me = await txn.query(
          'groups',
          columns: ['my_member_id'],
          where: 'id = ?',
          whereArgs: [groupId],
        );
        await _write(
          txn,
          groupId,
          Write(type, c['entry_id'] as String, decodeJson(c['mine'] as String)),
          me.single['my_member_id'] as String?,
        );
      }
      await txn.delete('conflicts', where: 'id = ?', whereArgs: [conflictId]);
    });
    _notify(groupId);
  }

  // ------------------------------------------------------------------- sync

  /// With [onlyFrom] nothing happens if the state is a different one by now.
  Future<void> setSyncState(
    String groupId,
    GroupSyncState state, {
    GroupSyncState? onlyFrom,
    String? error,
    bool synced = false,
  }) async {
    await db.update(
      'groups',
      {
        'sync_state': state.name,
        'sync_error': error,
        if (synced) 'last_synced_at': _timestamp(),
      },
      where: onlyFrom == null ? 'id = ?' : 'id = ? AND sync_state = ?',
      whereArgs: [groupId, if (onlyFrom != null) onlyFrom.name],
    );
    _notify(groupId);
  }

  /// Creates an empty local copy of a group that was joined.
  Future<void> addJoinedGroup(String groupId, {String? myMemberId}) async {
    await db.transaction((txn) async {
      await txn.insert('groups', {
        'id': groupId,
        'my_member_id': myMemberId,
        'created_at': _timestamp(),
      }, conflictAlgorithm: ConflictAlgorithm.ignore);
      await txn.update(
        'groups',
        {
          'sync_state': GroupSyncState.on.name,
          'sync_error': null,
          if (myMemberId != null) 'my_member_id': myMemberId,
        },
        where: 'id = ?',
        whereArgs: [groupId],
      );
    });
    _notify(groupId);
  }

  /// Whether the server has something from this device or for it. Operations
  /// wait in the outbox only after the server has accepted the group, and an
  /// answer to them can be lost. A group without any entry was joined and not
  /// fetched yet.
  Future<bool> hasSharedGroups() async {
    final rows = await db.rawQuery(
      '''
      SELECT 1 FROM groups g WHERE sync_state = ? AND (
        cursor > 0 OR EXISTS (
          SELECT 1 FROM entries e WHERE e.group_id = g.id AND e.version > 0
        ) OR EXISTS (SELECT 1 FROM outbox o WHERE o.group_id = g.id)
        OR NOT EXISTS (SELECT 1 FROM entries e WHERE e.group_id = g.id)
      ) LIMIT 1
      ''',
      [GroupSyncState.on.name],
    );
    return rows.isNotEmpty;
  }

  /// Operations to send now: first what is still unanswered, otherwise a new
  /// snapshot of changed entries. They are stored before they are returned.
  Future<List<PushOp>> takeOutbox(String groupId, {int limit = 100}) =>
      db.transaction((txn) async {
        Future<List<PushOp>> read() async => [
          for (final r in await txn.query(
            'outbox',
            where: 'group_id = ?',
            whereArgs: [groupId],
            orderBy: 'position',
          ))
            PushOp(
              opId: r['op_id'] as String,
              type: r['type'] as String,
              id: r['entry_id'] as String,
              baseVersion: r['base_version'] as int,
              payload: decodeJson(r['payload'] as String),
              deleted: r['deleted'] == 1,
            ),
        ];

        final unanswered = await read();
        if (unanswered.isNotEmpty) return unanswered;
        // Members first: the server checks that they exist.
        final rows = await txn.rawQuery(
          '''
          SELECT * FROM entries
          WHERE group_id = ? AND dirty = 1 AND rejected IS NULL
          ORDER BY CASE type WHEN 'group' THEN 0 WHEN 'member' THEN 1 ELSE 2 END,
                   created_at, id
          LIMIT ?
          ''',
          [groupId, limit],
        );
        for (final (i, r) in rows.indexed) {
          await txn.insert('outbox', {
            'op_id': r['change_id'],
            'group_id': groupId,
            'type': r['type'],
            'entry_id': r['id'],
            'base_version': r['version'],
            'payload': r['payload'],
            'deleted': r['deleted'],
            'position': i,
          });
        }
        return read();
      });

  Future<void> applyPushResults(
    String groupId,
    List<PushOp> ops,
    List<PushResult> results,
  ) async {
    final byOp = {for (final o in ops) o.opId: o};
    await db.transaction((txn) async {
      for (final result in results) {
        final op = byOp[result.opId];
        if (op == null) continue;
        await txn.delete('outbox', where: 'op_id = ?', whereArgs: [op.opId]);
        final row = await _row(txn, groupId, op.type, op.id);
        if (row == null) continue;
        final unchangedSince = row['change_id'] == op.opId;
        switch (result) {
          case PushAccepted(:final version):
            if (version <= (row['version'] as int)) continue;
            await _update(txn, row, {
              'version': version,
              'dirty': unchangedSince ? 0 : 1,
              'base': unchangedSince ? null : encodeJson(op.payload),
              'base_deleted': !unchangedSince && op.deleted ? 1 : 0,
            });
          case PushConflict(:final current):
            if (current.version < (row['version'] as int)) {
              // The server knows less than this device, for example after a
              // backup was restored. Asking again would never end.
              await _update(txn, row, {'rejected': 'server_behind'});
            } else {
              await _applyRemote(txn, groupId, current);
            }
          case PushRejected(:final reason):
            if (unchangedSince) await _update(txn, row, {'rejected': reason});
        }
      }
    });
    _notify(groupId);
  }

  /// An answer for a group that was left in the meantime is dropped.
  Future<void> applyPull(String groupId, PullPage page) async {
    await db.transaction((txn) async {
      final group = await txn.query(
        'groups',
        columns: ['id'],
        where: 'id = ? AND sync_state = ?',
        whereArgs: [groupId, GroupSyncState.on.name],
      );
      if (group.isEmpty) return;
      for (final change in page.changes) {
        await _recordRemoteHistory(txn, groupId, change);
        await _applyRemote(txn, groupId, change);
      }
      await txn.update(
        'groups',
        {'cursor': page.cursor},
        where: 'id = ? AND cursor < ?',
        whereArgs: [groupId, page.cursor],
      );
    });
    if (page.changes.isNotEmpty) _notify(groupId);
  }

  Future<void> _applyRemote(
    Transaction txn,
    String groupId,
    RemoteChange change,
  ) async {
    final row = await _row(txn, groupId, change.type, change.id);
    final at = change.at.toUtc().toIso8601String();
    if (row == null) {
      await txn.insert('entries', {
        'group_id': groupId,
        'type': change.type,
        'id': change.id,
        'payload': encodeJson(change.payload),
        'deleted': change.deleted ? 1 : 0,
        'version': change.version,
        'change_id': change.opId,
        'dirty': 0,
        'created_at': at,
        'updated_at': at,
      });
      return;
    }
    if (change.version <= (row['version'] as int)) return;

    final clean = {
      'payload': encodeJson(change.payload),
      'deleted': change.deleted ? 1 : 0,
      'version': change.version,
      'change_id': change.opId,
      'dirty': 0,
      'base': null,
      'base_deleted': 0,
      'rejected': null,
      'updated_at': at,
    };
    if (row['dirty'] == 0) {
      await _update(txn, row, clean);
      return;
    }

    final mine = decodeJson(row['payload'] as String);
    final base = row['base'] as String?;
    final merged = mergeEntry(
      type: EntryType.tryParse(change.type) ?? EntryType.group,
      base: base == null ? null : decodeJson(base),
      mine: mine,
      mineDeleted: row['deleted'] == 1,
      theirs: change.payload,
      theirsDeleted: change.deleted,
    );
    if (merged.mineLost) {
      await _insertConflict(
        txn,
        groupId,
        type: change.type,
        entryId: change.id,
        mine: mine,
        theirs: change.payload,
        theirsDeleted: change.deleted,
        memberId: change.memberId,
      );
    }
    if (!merged.needsPush) {
      await _update(txn, row, clean);
      return;
    }
    await _update(txn, row, {
      'payload': encodeJson(merged.payload),
      'deleted': merged.deleted ? 1 : 0,
      'version': change.version,
      'change_id': _newId(),
      'dirty': 1,
      'base': encodeJson(change.payload),
      'base_deleted': change.deleted ? 1 : 0,
      'rejected': null,
      'updated_at': at,
    });
  }

  Future<void> _recordRemoteHistory(
    Transaction txn,
    String groupId,
    RemoteChange change,
  ) async {
    final at = change.at.toUtc().toIso8601String();
    // The clock of the server puts the changes of all devices in one order.
    final known = await txn.query(
      'history',
      columns: ['seq'],
      where: 'group_id = ? AND change_id = ?',
      whereArgs: [groupId, change.opId],
    );
    if (known.isNotEmpty) {
      await txn.update(
        'history',
        {
          'seq': change.seq,
          'at': at,
          if (change.memberId != null) 'member_id': change.memberId,
        },
        where: 'group_id = ? AND change_id = ? AND seq IS NULL',
        whereArgs: [groupId, change.opId],
      );
      return;
    }
    final previous = await txn.query(
      'history',
      columns: ['kind'],
      where: 'group_id = ? AND type = ? AND entry_id = ? AND seq IS NOT NULL',
      whereArgs: [groupId, change.type, change.id],
      orderBy: 'seq DESC, at DESC, rowid DESC',
      limit: 1,
    );
    final wasDeleted =
        previous.isNotEmpty &&
        previous.single['kind'] == ChangeKind.deleted.name;
    final kind =
        change.deleted
            ? ChangeKind.deleted
            : change.version == 1
            ? ChangeKind.created
            : wasDeleted
            ? ChangeKind.restored
            : ChangeKind.updated;
    await txn.insert('history', {
      'change_id': change.opId,
      'group_id': groupId,
      'type': change.type,
      'entry_id': change.id,
      'kind': kind.name,
      'payload': encodeJson(change.payload),
      'member_id': change.memberId,
      'at': at,
      'seq': change.seq,
    });
  }

  // ---------------------------------------------------------------- helpers

  Future<void> _insertConflict(
    Transaction txn,
    String groupId, {
    required String type,
    required String entryId,
    required Json mine,
    required Json theirs,
    required bool theirsDeleted,
    required String? memberId,
  }) => txn.insert('conflicts', {
    'id': _newId(),
    'group_id': groupId,
    'type': type,
    'entry_id': entryId,
    'mine': encodeJson(mine),
    'theirs': encodeJson(theirs),
    'theirs_deleted': theirsDeleted ? 1 : 0,
    'member_id': memberId,
    'at': _timestamp(),
  });

  Future<String?> _lastAuthor(
    Transaction txn,
    String groupId,
    String type,
    String entryId,
  ) async {
    final rows = await txn.query(
      'history',
      columns: ['member_id'],
      where: 'group_id = ? AND type = ? AND entry_id = ?',
      whereArgs: [groupId, type, entryId],
      orderBy: 'at DESC, seq DESC, rowid DESC',
      limit: 1,
    );
    return rows.isEmpty ? null : rows.single['member_id'] as String?;
  }

  Future<Map<String, Object?>?> _row(
    DatabaseExecutor e,
    String groupId,
    String type,
    String id,
  ) async {
    final rows = await e.query(
      'entries',
      where: 'group_id = ? AND type = ? AND id = ?',
      whereArgs: [groupId, type, id],
    );
    return rows.isEmpty ? null : rows.single;
  }

  Future<void> _update(
    Transaction txn,
    Map<String, Object?> row,
    Map<String, Object?> values,
  ) => txn.update(
    'entries',
    values,
    where: 'group_id = ? AND type = ? AND id = ?',
    whereArgs: [row['group_id'], row['type'], row['id']],
  );

  Future<String?> meta(String key) async {
    final rows = await db.query('meta', where: 'key = ?', whereArgs: [key]);
    return rows.isEmpty ? null : rows.single['value'] as String;
  }

  Future<void> setMeta(String key, String value) => db.insert('meta', {
    'key': key,
    'value': value,
  }, conflictAlgorithm: ConflictAlgorithm.replace);
}
