import 'package:drift/drift.dart';

// Frozen migrations. Append new versions instead of editing deployed SQL.
const versionOne = [
  'CREATE TABLE users(id TEXT PRIMARY KEY NOT NULL,name TEXT NOT NULL)',
  'CREATE TABLE devices(id TEXT PRIMARY KEY NOT NULL,user_id TEXT NOT NULL REFERENCES users(id))',
  'CREATE TABLE conversations(id TEXT NOT NULL,mode TEXT NOT NULL,PRIMARY KEY(id,mode))',
  '''CREATE TABLE messages(
 id TEXT PRIMARY KEY NOT NULL COLLATE NOCASE CHECK(length(id)=36),
 version INTEGER NOT NULL CHECK(version>0),sender TEXT NOT NULL,destination TEXT NOT NULL,
 conversation TEXT NOT NULL,kind TEXT NOT NULL,priority INTEGER NOT NULL CHECK(priority BETWEEN 0 AND 3),
 content TEXT NOT NULL,created INTEGER NOT NULL,expires INTEGER NOT NULL CHECK(expires>created),
 mode TEXT NOT NULL,state TEXT NOT NULL CHECK(state IN ('savedLocally','queued','transmissionAttempted','sentToTransport','recipientReceived','recipientAcknowledged','failed','expired')),
 FOREIGN KEY(conversation,mode) REFERENCES conversations(id,mode))''',
  '''CREATE TABLE outbox(message_id TEXT PRIMARY KEY NOT NULL COLLATE NOCASE REFERENCES messages(id),
 queued INTEGER NOT NULL,attempts INTEGER NOT NULL DEFAULT 0)''',
  '''CREATE TABLE incidents(id TEXT NOT NULL,mode TEXT NOT NULL,title TEXT NOT NULL,details TEXT NOT NULL,
 created INTEGER NOT NULL,active INTEGER NOT NULL CHECK(active IN (0,1)),PRIMARY KEY(id,mode))''',
  '''CREATE TABLE settings(id INTEGER PRIMARY KEY CHECK(id=1),role TEXT NOT NULL,mode TEXT NOT NULL,large INTEGER NOT NULL)''',
  'CREATE INDEX history_order ON messages(mode,conversation,created DESC,id)',
  'CREATE INDEX recent ON messages(mode,created DESC,id)',
  'CREATE INDEX expiry ON messages(expires,state)',
  'CREATE INDEX incident_order ON incidents(mode,active,created DESC)',
];
const versionTwo = [
  '''CREATE TABLE receipts(message_id TEXT NOT NULL COLLATE NOCASE REFERENCES messages(id),
 node TEXT NOT NULL,kind TEXT NOT NULL,at INTEGER NOT NULL,PRIMARY KEY(message_id,node,kind))''',
  'CREATE TABLE nodes(id TEXT NOT NULL,mode TEXT NOT NULL,name TEXT NOT NULL,PRIMARY KEY(id,mode))',
  '''CREATE TABLE events(id TEXT PRIMARY KEY NOT NULL,node TEXT NOT NULL,mode TEXT NOT NULL,description TEXT NOT NULL,
 at INTEGER NOT NULL,FOREIGN KEY(node,mode) REFERENCES nodes(id,mode))''',
  'CREATE TABLE locations(id TEXT PRIMARY KEY NOT NULL,user_id TEXT NOT NULL REFERENCES users(id),latitude REAL NOT NULL,longitude REAL NOT NULL,at INTEGER NOT NULL)',
  'CREATE INDEX event_order ON events(mode,at DESC)',
  'CREATE INDEX location_order ON locations(user_id,at DESC)',
  "CREATE INDEX dispatch_order ON messages(mode,priority DESC,created,id) WHERE state='queued'",
];

const versionThree = [
  "ALTER TABLE messages ADD COLUMN chat TEXT NOT NULL DEFAULT ''",
  "ALTER TABLE messages ADD COLUMN incoming INTEGER NOT NULL DEFAULT 0",
  "ALTER TABLE messages ADD COLUMN unread INTEGER NOT NULL DEFAULT 0",
];

const versionFour = [
  "ALTER TABLE messages ADD COLUMN sos TEXT NOT NULL DEFAULT ''",
  """CREATE TABLE incident_history(id TEXT NOT NULL,mode TEXT NOT NULL,stage INTEGER NOT NULL,at INTEGER NOT NULL,
 PRIMARY KEY(id,mode,stage),FOREIGN KEY(id,mode) REFERENCES incidents(id,mode))""",
];

const versionFive = [
  """CREATE TABLE desk_entries(id TEXT NOT NULL,mode TEXT NOT NULL,at INTEGER NOT NULL,note TEXT NOT NULL,district TEXT NOT NULL,
 FOREIGN KEY(id,mode) REFERENCES incidents(id,mode))""",
  "CREATE INDEX desk_order ON desk_entries(mode,at DESC)",
  "CREATE UNIQUE INDEX one_operator_reply ON messages(mode,content) WHERE kind='operatorAck'",
];

const versionSix = [
  "ALTER TABLE messages ADD COLUMN redacted INTEGER NOT NULL DEFAULT 0",
];

const versionSeven = [
  "ALTER TABLE settings ADD COLUMN language TEXT NOT NULL DEFAULT 'en'",
];

class LocalDatabase extends GeneratedDatabase {
  LocalDatabase(super.executor);
  @override
  int get schemaVersion => 7;
  @override
  Iterable<TableInfo> get allTables => const [];
  Future<void> _install(List<String> statements) => transaction(() async {
    for (final sql in statements) {
      await customStatement(sql);
    }
    // Commit the schema and its version in the same SQLite transaction.
    await customStatement('PRAGMA user_version=$schemaVersion');
  });
  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (_) => _install([
      ...versionOne,
      ...versionTwo,
      ...versionThree,
      ...versionFour,
      ...versionFive,
      ...versionSix,
      ...versionSeven,
    ]),
    onUpgrade: (_, from, to) async {
      if (from < 1 || from > 6 || to != 7) {
        throw StateError('Unsupported database version');
      }
      await _install([
        if (from == 1) ...versionTwo,
        if (from < 3) ...versionThree,
        if (from < 4) ...versionFour,
        if (from < 5) ...versionFive,
        if (from < 6) ...versionSix,
        ...versionSeven,
      ]);
    },
    beforeOpen: (_) async {
      await customStatement('PRAGMA foreign_keys=ON');
    },
  );
}
