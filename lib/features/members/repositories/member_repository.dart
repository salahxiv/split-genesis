import 'package:sqflite/sqflite.dart';
import '../../../core/database/api_first_repository.dart';
import '../../../core/database/database_helper.dart';
import '../../../core/database/supabase_data_source.dart';
import '../../../core/services/connectivity_service.dart';
import '../models/member.dart';

class MemberRepository with ApiFirstRepository {
  MemberRepository({
    DatabaseHelper? db,
    SupabaseDataSource? api,
    ConnectivityService? connectivity,
  }) {
    initDeps(db: db, api: api, connectivity: connectivity);
  }
  Future<List<Member>> getMembersByGroup(String groupId) async {
    return fetchAndCache(
      apiCall: () => api.select('members', filters: {'group_id': groupId}),
      cacheWriter: (database, rows) async {
        final batch = database.batch();
        for (final row in rows) {
          batch.insert('members', {
            'id': row['id'],
            'name': row['name'],
            'group_id': row['group_id'],
            'user_id': row['user_id'],
            'updated_at': row['updated_at'],
            'sync_status': 'synced',
          }, conflictAlgorithm: ConflictAlgorithm.replace);
        }
        await batch.commit(noResult: true);
      },
      sqliteCall: () async {
        final database = await db.database;
        final maps = await database.query(
          'members',
          where: 'group_id = ?',
          whereArgs: [groupId],
        );
        return maps.map((map) => Member.fromMap(map)).toList();
      },
    );
  }

  Future<Member> getMember(String id) async {
    final result = await fetchSingleAndCache(
      apiCall: () => api.selectSingle('members', filters: {'id': id}),
      cacheWriter: (database, row) async {
        await database.insert('members', {
          'id': row['id'],
          'name': row['name'],
          'group_id': row['group_id'],
          'updated_at': row['updated_at'],
          'sync_status': 'synced',
        }, conflictAlgorithm: ConflictAlgorithm.replace);
      },
      sqliteCall: () async {
        final database = await db.database;
        final maps = await database.query(
          'members',
          where: 'id = ?',
          whereArgs: [id],
        );
        if (maps.isEmpty) return null;
        return Member.fromMap(maps.first);
      },
    );
    if (result == null) throw StateError('Member not found: $id');
    return result;
  }

  Future<void> insertMember(Member member) async {
    await writeThrough(
      apiCall: () => api.upsert('members', member.toApiMap()),
      sqliteCall: (database) async {
        await database.insert('members', member.toMap());
      },
      syncTable: 'members',
      syncId: member.id,
    );
  }

  Future<void> renameMember(String id, String newName) async {
    await writeThrough(
      apiCall: () => api.upsert('members', {'id': id, 'name': newName}),
      sqliteCall: (database) async {
        await database.update(
          'members',
          {
            'name': newName,
            'updated_at': DateTime.now().toIso8601String(),
            'sync_status': 'pending',
          },
          where: 'id = ?',
          whereArgs: [id],
        );
      },
      syncTable: 'members',
      syncId: id,
    );
  }

  Future<void> linkUserToMember(String memberId, String userId) async {
    await writeThrough(
      apiCall: () => api.upsert('members', {'id': memberId, 'user_id': userId}),
      sqliteCall: (database) async {
        await database.update(
          'members',
          {
            'user_id': userId,
            'updated_at': DateTime.now().toIso8601String(),
            'sync_status': 'pending',
          },
          where: 'id = ?',
          whereArgs: [memberId],
        );
      },
      syncTable: 'members',
      syncId: memberId,
    );
  }

  Future<void> deleteMember(String id) async {
    await deleteThrough(
      apiCall: () => api.delete('members', id),
      sqliteCall: (database) async {
        await database.delete('members', where: 'id = ?', whereArgs: [id]);
      },
    );
  }
}
