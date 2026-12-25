import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

/// Opens the local database, which is the source of truth for the whole app.
///
/// It is a separate file from the one older versions used
/// (`split_genesis.db`). That file is only ever read, see `legacy_import.dart`,
/// so it doubles as a backup of the data before the update.
class LocalDb {
  static const fileName = 'split_genesis_2.db';
  static const _version = 1;

  static Future<Database> open({DatabaseFactory? factory, String? path}) async {
    final f = factory ?? databaseFactory;
    return f.openDatabase(
      path ?? p.join(await f.getDatabasesPath(), fileName),
      options: OpenDatabaseOptions(
        version: _version,
        // Tests open several databases, the app exactly one.
        singleInstance: path == null,
        onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
        onCreate: (db, _) async {
          final batch = db.batch();
          for (final statement in _schema) {
            batch.execute(statement);
          }
          await batch.commit(noResult: true);
        },
      ),
    );
  }

  static const _schema = [
    // What only this device knows about a group. The shared part (name,
    // currency) is an entry like everything else.
    '''
    CREATE TABLE groups (
      id TEXT PRIMARY KEY,
      my_member_id TEXT,
      sync_state TEXT NOT NULL DEFAULT 'local',
      cursor INTEGER NOT NULL DEFAULT 0,
      last_synced_at TEXT,
      sync_error TEXT,
      created_at TEXT NOT NULL
    )
    ''',
    // The current state. dirty = 1 means: not yet accepted by the server.
    // base is the payload the server had at `version` while the entry is dirty.
    '''
    CREATE TABLE entries (
      group_id TEXT NOT NULL REFERENCES groups(id) ON DELETE CASCADE,
      type TEXT NOT NULL,
      id TEXT NOT NULL,
      payload TEXT NOT NULL,
      deleted INTEGER NOT NULL DEFAULT 0,
      version INTEGER NOT NULL DEFAULT 0,
      change_id TEXT NOT NULL,
      dirty INTEGER NOT NULL DEFAULT 1,
      base TEXT,
      base_deleted INTEGER NOT NULL DEFAULT 0,
      rejected TEXT,
      created_at TEXT NOT NULL,
      updated_at TEXT NOT NULL,
      PRIMARY KEY (group_id, type, id)
    )
    ''',
    'CREATE INDEX entries_dirty ON entries(group_id, dirty)',
    // Operations on their way to the server. A row stays until the server has
    // answered, so an operation is repeated unchanged after a crash.
    '''
    CREATE TABLE outbox (
      op_id TEXT PRIMARY KEY,
      group_id TEXT NOT NULL REFERENCES groups(id) ON DELETE CASCADE,
      type TEXT NOT NULL,
      entry_id TEXT NOT NULL,
      base_version INTEGER NOT NULL,
      payload TEXT NOT NULL,
      deleted INTEGER NOT NULL,
      position INTEGER NOT NULL,
      UNIQUE (group_id, type, entry_id)
    )
    ''',
    // Every change, own and foreign. Feeds the activity list and "restore".
    '''
    CREATE TABLE history (
      change_id TEXT NOT NULL,
      group_id TEXT NOT NULL REFERENCES groups(id) ON DELETE CASCADE,
      type TEXT NOT NULL,
      entry_id TEXT NOT NULL,
      kind TEXT NOT NULL,
      payload TEXT NOT NULL,
      member_id TEXT,
      at TEXT NOT NULL,
      seq INTEGER,
      PRIMARY KEY (group_id, change_id)
    )
    ''',
    'CREATE INDEX history_group ON history(group_id, at)',
    'CREATE INDEX history_entry ON history(group_id, type, entry_id)',
    // Own versions that lost against a change of somebody else.
    '''
    CREATE TABLE conflicts (
      id TEXT PRIMARY KEY,
      group_id TEXT NOT NULL REFERENCES groups(id) ON DELETE CASCADE,
      type TEXT NOT NULL,
      entry_id TEXT NOT NULL,
      mine TEXT NOT NULL,
      theirs TEXT NOT NULL,
      theirs_deleted INTEGER NOT NULL,
      member_id TEXT,
      at TEXT NOT NULL
    )
    ''',
    '''
    CREATE TABLE rates (
      day TEXT NOT NULL,
      currency TEXT NOT NULL,
      per_euro TEXT NOT NULL,
      quoted_on TEXT NOT NULL,
      PRIMARY KEY (day, currency)
    )
    ''',
    'CREATE TABLE meta (key TEXT PRIMARY KEY, value TEXT NOT NULL)',
  ];
}
