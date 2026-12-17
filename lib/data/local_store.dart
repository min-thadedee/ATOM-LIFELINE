import 'dart:convert';
import 'dart:async';
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';

import '../domain/models.dart';
import '../domain/repositories.dart';
import 'schema.dart';
import 'preferences_store.dart';

part 'message_store.dart';

LocalStore openDeviceStore(bool Function() authorized) => LocalStore(
  LazyDatabase(() async {
    final root = await getApplicationSupportDirectory();
    return NativeDatabase.createInBackground(
      File(path.join(root.path, 'disasterlink.sqlite')),
    );
  }),
  canOperate: authorized,
  legacy: DeviceStore().read,
);

DateTime _date(int micros) =>
    DateTime.fromMicrosecondsSinceEpoch(micros, isUtc: true);

bool _deny() => false;

abstract class _Storage {
  bool Function() get canOperate;
  _Storage(QueryExecutor executor, this.clock) : db = LocalDatabase(executor);
  final LocalDatabase db;
  final DateTime Function() clock;
  final _changes = StreamController<void>.broadcast();
  int get now => clock().toUtc().microsecondsSinceEpoch;
  Future<void> exec(String sql, [List<Object> args = const []]) =>
      db.customStatement(sql, args);

  Selectable<QueryRow> query(String sql, [List<String> args = const []]) =>
      db.customSelect(sql, variables: args.map(Variable.withString).toList());
  Future<T> mutate<T>(Future<T> Function() action) async {
    final result = await db.transaction(action);
    if (!_changes.isClosed) _changes.add(null);
    return result;
  }
}

class LocalStore extends _Storage with _Messages implements LocalRepository {
  @override
  final bool Function() canOperate;
  LocalStore(
    QueryExecutor executor, {
    this.canOperate = _deny,
    this.legacy,
    DateTime Function()? clock,
  }) : super(executor, clock ?? DateTime.now);
  final Future<ApplicationSettings> Function()? legacy;

  @override
  Future<List<EmergencyMessage>> pendingSimulation() =>
      db.transaction(() async {
        await _expire();
        return query(
          """SELECT * FROM messages WHERE mode='simulation' AND conversation LIKE 'sim5.%'
    AND state IN ('queued','transmissionAttempted','sentToTransport') ORDER BY created,id""",
        ).map(_decode).get();
      });

  @override
  Future<void> expireSimulation(String id) => mutate(
    () => exec(
      """UPDATE messages SET state='expired' WHERE id=? AND mode='simulation'
    AND conversation LIKE 'sim5.%' AND state='sentToTransport'""",
      [id],
    ),
  );

  @override
  Future<void> resetSimulation() => mutate(() async {
    await exec(
      """DELETE FROM outbox WHERE message_id IN
      (SELECT id FROM messages WHERE mode='simulation' AND conversation LIKE 'sim5.%')""",
    );
    await exec(
      """UPDATE messages SET state='failed' WHERE mode='simulation'
      AND conversation LIKE 'sim5.%' AND state IN ('queued','transmissionAttempted','sentToTransport')""",
    );
    await exec(
      """INSERT OR IGNORE INTO incident_history SELECT id,mode,?,? FROM incidents WHERE mode='simulation' AND id IN(SELECT id FROM incident_history WHERE mode='simulation')""",
      [IncidentStage.closed.index, now],
    );
    await exec(
      """UPDATE incidents SET active=0 WHERE mode='simulation' AND (id LIKE 'sim5.%' OR id IN(SELECT id FROM incident_history WHERE mode='simulation'))""",
    );
  });

  @override
  Future<void> close() async {
    await _changes.close();
    await db.close();
  }

  @override
  Future<ApplicationSettings> read() => db.transaction(() async {
    final row = await query('SELECT * FROM settings WHERE id=1')
        .getSingleOrNull();
    if (row != null) {
      return ApplicationSettings(
        role: Role.values.byName(row.read('role')),
        mode: Mode.values.byName(row.read('mode')),
        large: row.read<int>('large') == 1,
        language:
            Language.values.asNameMap()[row.read<String>('language')] ??
            Language.en,
      );
    }
    final initial = await legacy?.call() ?? const ApplicationSettings();
    await write(initial);
    return initial;
  });
  @override
  Future<void> write(ApplicationSettings value) => exec(
    '''INSERT INTO settings(id,role,mode,large,language) VALUES(1,?,?,?,?)
 ON CONFLICT(id) DO UPDATE SET role=excluded.role,mode=excluded.mode,large=excluded.large,language=excluded.language''',
    [
      value.role.name,
      value.mode.name,
      value.large ? 1 : 0,
      value.language.name,
    ],
  );

  @override
  Future<void> saveIncident(EmergencyIncident i) => mutate(
    () => exec(
      '''INSERT INTO incidents VALUES(?,?,?,?,?,?)
 ON CONFLICT(id,mode) DO UPDATE SET title=excluded.title,details=excluded.details,active=excluded.active''',
      [
        i.id,
        i.mode.name,
        i.title,
        i.details,
        i.createdAt.microsecondsSinceEpoch,
        i.active ? 1 : 0,
      ],
    ),
  );
  @override
  Future<void> annotate(
    EmergencyIncident incident, {
    String note = '',
    District? district,
  }) => mutate(() async {
    final value = note.trim();
    if (!canOperate() ||
        (await read()).role != Role.operator ||
        value.length > 320 ||
        value.isEmpty == (district == null)) {
      throw StateError('Invalid operator update');
    }
    await exec('INSERT INTO desk_entries VALUES(?,?,?,?,?)', [
      incident.id,
      incident.mode.name,
      now,
      value,
      district?.name ?? '',
    ]);
  });
  @override
  Future<void> advance(EmergencyIncident incident, IncidentStage next) =>
      mutate(() async {
        if (!canOperate() || (await read()).role != Role.operator) {
          throw StateError('Operator role required');
        }
        final args = [incident.id, incident.mode.name];
        final row = await query(
          'SELECT stage FROM incident_history WHERE id=? AND mode=? ORDER BY stage DESC LIMIT 1',
          args,
        ).getSingle();
        final current = IncidentStage.values[row.read<int>('stage')];
        if (current == IncidentStage.submitted ||
            current.next != next ||
            incident.stage != current) {
          throw StateError('Invalid incident transition');
        }
        await _stage(incident.id, incident.mode, next, now);
        if (next == IncidentStage.resolved || next == IncidentStage.closed) {
          await exec(
            'UPDATE incidents SET active=0 WHERE id=? AND mode=?',
            args,
          );
        }
      });
  @override
  Future<List<EmergencyIncident>> incidents(Mode mode) async {
    final events = <String, List<StageChange>>{};
    for (final r in await query(
      'SELECT * FROM incident_history WHERE mode=? ORDER BY id,stage',
      [mode.name],
    ).get()) {
      (events[r.read<String>('id')] ??= []).add((
        stage: IncidentStage.values[r.read<int>('stage')],
        at: _date(r.read('at')),
      ));
    }
    return query(
          'SELECT * FROM incidents WHERE mode=? ORDER BY created DESC,id',
          [mode.name],
        )
        .map(
          (r) => EmergencyIncident(
            r.read('id'),
            mode,
            r.read('title'),
            r.read('details'),
            _date(r.read('created')),
            active: r.read<int>('active') == 1,
            timeline: List.unmodifiable(
              events[r.read<String>('id')] ?? const <StageChange>[],
            ),
          ),
        )
        .get();
  }

  @override
  Future<void> saveIdentity(UserIdentity user, DeviceIdentity device) =>
      db.transaction(() async {
        if (device.userId != user.id) {
          throw ArgumentError('Device owner mismatch');
        }
        await exec(
          'INSERT INTO users VALUES(?,?) ON CONFLICT(id) DO UPDATE SET name=excluded.name',
          [user.id, user.name],
        );
        await exec(
          'INSERT INTO devices VALUES(?,?) ON CONFLICT(id) DO UPDATE SET user_id=excluded.user_id',
          [device.id, user.id],
        );
      });
  @override
  Future<UserIdentity?> user(String id) => query(
    'SELECT * FROM users WHERE id=?',
    [id],
  ).map((r) => UserIdentity(id, r.read('name'))).getSingleOrNull();
  @override
  Future<DeviceIdentity?> device(String id) => query(
    'SELECT * FROM devices WHERE id=?',
    [id],
  ).map((r) => DeviceIdentity(id, r.read('user_id'))).getSingleOrNull();
  @override
  Future<void> saveNode(CommunicationNode n) => exec(
    'INSERT INTO nodes VALUES(?,?,?) ON CONFLICT(id,mode) DO UPDATE SET name=excluded.name',
    [n.id, n.mode.name, n.name],
  );
  @override
  Future<List<CommunicationNode>> nodes(Mode mode) => query(
    'SELECT * FROM nodes WHERE mode=? ORDER BY id',
    [mode.name],
  ).map((r) => CommunicationNode(r.read('id'), mode, r.read('name'))).get();
  @override
  Future<void> logEvent(NetworkEvent e) => exec(
    'INSERT INTO events VALUES(?,?,?,?,?)',
    [e.id, e.nodeId, e.mode.name, e.description, e.at.microsecondsSinceEpoch],
  );
  @override
  Future<List<NetworkEvent>> events(Mode mode) =>
      query('SELECT * FROM events WHERE mode=? ORDER BY at DESC,id', [
            mode.name,
          ])
          .map(
            (r) => NetworkEvent(
              r.read('id'),
              r.read('node'),
              mode,
              r.read('description'),
              _date(r.read('at')),
            ),
          )
          .get();
  @override
  Future<void> saveLocation(LocationRecord l) => exec(
    'INSERT INTO locations VALUES(?,?,?,?,?)',
    [l.id, l.userId, l.latitude, l.longitude, l.at.microsecondsSinceEpoch],
  );
  @override
  Future<List<LocationRecord>> locations(String userId) =>
      query('SELECT * FROM locations WHERE user_id=? ORDER BY at DESC,id', [
            userId,
          ])
          .map(
            (r) => LocationRecord(
              r.read('id'),
              userId,
              r.read('latitude'),
              r.read('longitude'),
              _date(r.read('at')),
            ),
          )
          .get();

  @override
  Stream<Activity> watchActivity(Mode mode) {
    // Subscribe before the first read, then serialize refreshes and expiry timers.
    final refresh = StreamController<void>();
    Timer? timer;
    late StreamSubscription<void> subscription;
    refresh.onListen = () {
      subscription = _changes.stream.listen(refresh.add, onDone: refresh.close);
      refresh.add(null);
    };
    refresh.onCancel = () async {
      timer?.cancel();
      await subscription.cancel();
    };
    return refresh.stream.asyncMap((_) async {
      timer?.cancel();
      final result = await db.transaction(() async {
        await _expire();
        final messages = await query(
          'SELECT * FROM messages WHERE mode=? ORDER BY created DESC,id',
          [mode.name],
        ).map(_decode).get();
        final all = await incidents(mode);
        final entries =
            await query(
              'SELECT * FROM desk_entries WHERE mode=? ORDER BY at DESC,rowid DESC',
              [mode.name],
            ).map((r) {
              final district = r.read<String>('district');
              return (
                id: r.read<String>('id'),
                at: _date(r.read('at')),
                note: r.read<String>('note'),
                district: district.isEmpty
                    ? null
                    : District.values.byName(district),
              );
            }).get();
        return Activity(
          entries: entries,
          messages: messages,
          active: all.where((i) => i.active).toList(),
          archived: all.where((i) => !i.active).toList(),
        );
      });
      final deadlines = result.messages
          .where((m) => _expires(m.state))
          .map((m) => m.expiresAt.microsecondsSinceEpoch);
      if (deadlines.isNotEmpty && refresh.hasListener && !refresh.isClosed) {
        final earliest = deadlines.reduce((a, b) => a < b ? a : b);
        timer = Timer(Duration(microseconds: earliest - now + 1000), () {
          if (!refresh.isClosed) refresh.add(null);
        });
      }
      return result;
    });
  }
}
