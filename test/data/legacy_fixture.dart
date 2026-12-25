import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// The schema changes of the old app, version by version, as they were applied
/// on real devices (taken from the former `database_helper.dart`).
final _steps = <int, List<String>>{
  1: [
    'CREATE TABLE groups (id TEXT PRIMARY KEY, name TEXT NOT NULL, created_at TEXT NOT NULL)',
    'CREATE TABLE members (id TEXT PRIMARY KEY, name TEXT NOT NULL, group_id TEXT NOT NULL)',
    'CREATE TABLE expenses (id TEXT PRIMARY KEY, description TEXT NOT NULL, amount REAL NOT NULL, paid_by_id TEXT NOT NULL, group_id TEXT NOT NULL, created_at TEXT NOT NULL)',
    'CREATE TABLE expense_splits (id TEXT PRIMARY KEY, expense_id TEXT NOT NULL, member_id TEXT NOT NULL, amount REAL NOT NULL)',
  ],
  2: [
    "ALTER TABLE expenses ADD COLUMN category TEXT NOT NULL DEFAULT 'general'",
    "ALTER TABLE expenses ADD COLUMN split_type TEXT NOT NULL DEFAULT 'equal'",
    'CREATE TABLE settlements (id TEXT PRIMARY KEY, group_id TEXT NOT NULL, from_member_id TEXT NOT NULL, to_member_id TEXT NOT NULL, amount REAL NOT NULL, created_at TEXT NOT NULL)',
  ],
  3: ['ALTER TABLE groups ADD COLUMN share_code TEXT'],
  4: [
    'ALTER TABLE settlements ADD COLUMN from_member_name TEXT',
    'ALTER TABLE settlements ADD COLUMN to_member_name TEXT',
  ],
  5: [
    'ALTER TABLE groups ADD COLUMN created_by_user_id TEXT',
    for (final t in ['groups', 'members', 'expenses', 'settlements']) ...[
      'ALTER TABLE $t ADD COLUMN updated_at TEXT',
      "ALTER TABLE $t ADD COLUMN sync_status TEXT DEFAULT 'pending'",
    ],
    'CREATE TABLE activity_log (id TEXT PRIMARY KEY, group_id TEXT NOT NULL, type TEXT NOT NULL, description TEXT NOT NULL, member_name TEXT, timestamp TEXT NOT NULL, metadata TEXT, sync_status TEXT)',
  ],
  7: [
    'CREATE TABLE expense_payers (id TEXT PRIMARY KEY, expense_id TEXT NOT NULL, member_id TEXT NOT NULL, amount REAL NOT NULL)',
  ],
  8: [
    'ALTER TABLE expenses ADD COLUMN expense_date TEXT',
    "ALTER TABLE expenses ADD COLUMN currency TEXT NOT NULL DEFAULT 'USD'",
    "ALTER TABLE groups ADD COLUMN currency TEXT NOT NULL DEFAULT 'USD'",
    "ALTER TABLE groups ADD COLUMN type TEXT NOT NULL DEFAULT 'other'",
    'CREATE TABLE expense_comments (id TEXT PRIMARY KEY, expense_id TEXT NOT NULL, member_name TEXT NOT NULL, content TEXT NOT NULL, created_at TEXT NOT NULL, sync_status TEXT)',
  ],
  9: [
    for (final t in ['expenses', 'expense_splits', 'expense_payers'])
      'ALTER TABLE $t ADD COLUMN amount_cents INTEGER NOT NULL DEFAULT 0',
  ],
  10: [
    'CREATE TABLE offline_queue (id INTEGER PRIMARY KEY AUTOINCREMENT, table_name TEXT NOT NULL, entity_id TEXT NOT NULL, operation TEXT NOT NULL, payload TEXT NOT NULL, created_at TEXT NOT NULL, retry_count INTEGER NOT NULL DEFAULT 0)',
  ],
  12: ['ALTER TABLE expenses ADD COLUMN receipt_url TEXT'],
  13: [
    'ALTER TABLE expenses ADD COLUMN is_recurring INTEGER NOT NULL DEFAULT 0',
    'ALTER TABLE expenses ADD COLUMN recurrence_interval TEXT',
    'ALTER TABLE expenses ADD COLUMN next_due_date TEXT',
    'ALTER TABLE expenses ADD COLUMN recurring_parent_id TEXT',
  ],
  14: ['ALTER TABLE members ADD COLUMN user_id TEXT'],
};

/// Creates a database file as the old app of schema [version] left it, with
/// one group "Trip" (Anna, Ben, Cem), a dinner of 10.00 among three and a
/// repayment of 3.33 from Ben to Anna (from version 2 on).
Future<Database> createLegacyDatabase(String path, int version) async {
  final db = await databaseFactoryFfi.openDatabase(
    path,
    options: OpenDatabaseOptions(singleInstance: false),
  );
  for (var v = 1; v <= version; v++) {
    for (final sql in _steps[v] ?? const <String>[]) {
      await db.execute(sql);
    }
  }
  await db.execute('PRAGMA user_version = $version');

  await db.insert('groups', {
    'id': 'g1',
    'name': 'Trip',
    'created_at': '2026-02-01T10:00:00.000',
    if (version >= 8) 'currency': 'EUR',
    if (version >= 8) 'type': 'trip',
  });
  for (final name in ['Anna', 'Ben', 'Cem']) {
    await db.insert('members', {
      'id': name.toLowerCase(),
      'name': name,
      'group_id': 'g1',
    });
  }
  await addLegacyExpense(db, version, 'e1', 10.0, {
    'anna': 3.33,
    'ben': 3.33,
    'cem': 3.33,
  });
  if (version >= 2) {
    await db.insert('settlements', {
      'id': 's1',
      'group_id': 'g1',
      'from_member_id': 'ben',
      'to_member_id': 'anna',
      'amount': 3.33,
      'created_at': '2026-02-03T10:00:00.000',
    });
  }
  return db;
}

Future<void> addLegacyExpense(
  Database db,
  int version,
  String id,
  double amount,
  Map<String, double> shares, {
  String currency = 'EUR',
  String splitType = 'equal',
  Map<String, double> payers = const {},
  Map<String, Object?> extra = const {},
}) async {
  int cents(double v) => (v * 100).round();
  await db.insert('expenses', {
    'id': id,
    'description': 'Dinner',
    'amount': amount,
    'paid_by_id': 'anna',
    'group_id': 'g1',
    'created_at': '2026-02-02T20:15:00.000',
    if (version >= 2) 'split_type': splitType,
    if (version >= 8) 'currency': currency,
    if (version >= 9) 'amount_cents': cents(amount),
    ...extra,
  });
  for (final (table, parts) in [
    ('expense_splits', shares),
    if (version >= 7) ('expense_payers', payers),
  ]) {
    for (final MapEntry(:key, :value) in parts.entries) {
      await db.insert(table, {
        'id': '$id-$table-$key',
        'expense_id': id,
        'member_id': key,
        'amount': value,
        if (version >= 9) 'amount_cents': cents(value),
      });
    }
  }
}
