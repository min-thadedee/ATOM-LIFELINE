part of 'local_store.dart';

bool _expires(Delivery state) =>
    state != Delivery.expired &&
    state != Delivery.recipientReceived &&
    state != Delivery.recipientAcknowledged;

EmergencyMessage _decode(QueryRow r) => EmergencyMessage(
  id: r.read('id'),
  redacted: r.read<int>('redacted') == 1,
  incoming: r.read<int>('incoming') == 1,
  unread: r.read<int>('unread') == 1,
  chat: r.read<String>('chat').isEmpty
      ? null
      : Chat.decode(jsonDecode(r.read('chat'))),
  schemaVersion: r.read('version'),
  sos: r.read<String>('sos').isEmpty
      ? null
      : Sos.decode(jsonDecode(r.read('sos'))),
  senderId: r.read('sender'),
  destinationId: r.read('destination'),
  conversationId: r.read('conversation'),
  type: MessageType.values.byName(r.read('kind')),
  priority: Priority.values[r.read<int>('priority')],
  content: r.read('content'),
  createdAt: _date(r.read('created')),
  expiresAt: _date(r.read('expires')),
  mode: Mode.values.byName(r.read('mode')),
  state: Delivery.values.byName(r.read('state')),
);

mixin _Messages on _Storage implements MessageRepository {
  @override
  Future<bool> saveMessage(
    EmergencyMessage m, {
    bool enqueue = false,
    bool incoming = false,
  }) => mutate(() => _insert(m, enqueue, incoming));
  @override
  Future<Set<String>> forgetLocation(String id) => mutate(() async {
    final m = await _find(id);
    if (m == null || m.redacted) {
      throw StateError('Missing location');
    }
    final settings = await query('SELECT role,mode FROM settings WHERE id=1')
        .getSingle();
    final operator =
        canOperate() && settings.read<String>('role') == 'operator';
    if (settings.read<String>('mode') != m.mode.name ||
        m.mode == Mode.lan && m.sos != null && m.incoming != operator ||
        operator && m.chat != null && m.chat!.kind != ChatKind.announcement) {
      throw StateError('Role or mode changed');
    }
    final ids = <String>{};
    final records = m.chat == null || m.incoming
        ? [m]
        : await query(
            'SELECT * FROM messages WHERE mode=? AND conversation=? AND sender=? AND incoming=0',
            [m.mode.name, m.conversationId, m.senderId],
          ).map(_decode).get();
    for (final row in records) {
      if (row.id != id &&
          (row.chat?.batch != m.chat?.batch || row.threadKey != m.threadKey)) {
        continue;
      }
      final sos = row.sos;
      final chat = row.chat;
      if (sos != null && sos.location.isNotEmpty) {
        await exec(
          "UPDATE messages SET sos=?,version=3,redacted=1 WHERE id=?",
          [
            jsonEncode(Sos(sos.category, sos.urgency, people: sos.people).json),
            row.id,
          ],
        );
      } else if (chat?.point != null) {
        await exec('UPDATE messages SET chat=?,redacted=1 WHERE id=?', [
          jsonEncode({...chat!.json, 'lat': null, 'lon': null}),
          row.id,
        ]);
      } else {
        continue;
      }
      if (row.state.pending) {
        await _set(row.id, Delivery.savedLocally);
      }
      ids.add(row.id);
    }
    return ids;
  });
  @override
  Future<void> markRead(Iterable<String> ids) => mutate(() async {
    for (final id in ids) {
      await exec('UPDATE messages SET unread=0 WHERE id=? AND incoming=1', [
        id,
      ]);
    }
  });
  @override
  Future<void> enqueueBatch(List<EmergencyMessage> messages) =>
      mutate(() async {
        for (final m in messages) {
          if (!await _insert(m, true, false)) {
            throw StateError('Duplicate message');
          }
        }
      });
  Future<void> _capacity(String id, bool emergency) async {
    final count = await query(
      'SELECT COUNT(*) AS n FROM outbox WHERE message_id<>?',
      [id],
    ).getSingle();
    if (count.read<int>('n') >= (emergency ? 512 : 480)) {
      throw StateError('Queue capacity reached');
    }
  }

  Future<bool> _insert(EmergencyMessage m, bool enqueue, bool incoming) async {
    if (await _find(m.id) != null) return false;
    if (incoming && m.mode == Mode.lan) {
      final count = await query(
        'SELECT COUNT(*) AS n FROM messages WHERE conversation=? AND incoming=1',
        [m.conversationId],
      ).getSingle();
      if (count.read<int>('n') >= 4096) {
        throw StateError('Session storage full');
      }
    }
    if (enqueue) await _capacity(m.id, m.sos != null);
    if (m.state != Delivery.savedLocally) {
      throw StateError('New messages must start locally');
    }
    if (m.type == MessageType.operatorAck) {
      if (!incoming && !canOperate()) throw StateError('Access denied');
      final original = await _find(m.content);
      if (original == null ||
          original.sos == null ||
          original.mode != m.mode ||
          original.id != m.content ||
          original.senderId != m.destinationId ||
          original.destinationId != m.senderId ||
          original.conversationId != m.conversationId ||
          (m.mode == Mode.lan && original.incoming == incoming) ||
          (!incoming &&
              (await query(
                    'SELECT role FROM settings WHERE id=1',
                  ).getSingleOrNull())?.read<String>('role') !=
                  'operator')) {
        throw StateError('Unmatched operator reply');
      }
    }
    final instant = now;
    final state = m.expiresAt.microsecondsSinceEpoch <= instant
        ? Delivery.expired
        : enqueue
        ? Delivery.queued
        : Delivery.savedLocally;
    await exec('INSERT INTO conversations VALUES(?,?) ON CONFLICT DO NOTHING', [
      m.conversationId,
      m.mode.name,
    ]);
    await exec(
      'INSERT INTO messages VALUES(?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,0)',
      [
        m.id,
        m.schemaVersion,
        m.senderId,
        m.destinationId,
        m.conversationId,
        m.type.name,
        m.priority.index,
        m.content,
        m.createdAt.microsecondsSinceEpoch,
        m.expiresAt.microsecondsSinceEpoch,
        m.mode.name,
        state.name,
        m.chat == null ? '' : jsonEncode(m.chat!.json),
        incoming ? 1 : 0,
        incoming ? 1 : 0,
        m.sos == null ? '' : jsonEncode(m.sos!.json),
      ],
    );
    if (m.sos != null) {
      await exec('INSERT INTO incidents VALUES(?,?,?,?,?,1)', [
        m.id,
        m.mode.name,
        m.sos!.category.label,
        m.content,
        m.createdAt.microsecondsSinceEpoch,
      ]);
      await _stage(
        m.id,
        m.mode,
        IncidentStage.submitted,
        m.createdAt.microsecondsSinceEpoch,
      );
      if (incoming) {
        await _stage(m.id, m.mode, IncidentStage.received, instant);
      }
    }
    if (state == Delivery.queued) {
      await exec('INSERT INTO outbox(message_id,queued) VALUES(?,?)', [
        m.id,
        instant,
      ]);
    }
    return true;
  }

  Future<void> _stage(String id, Mode mode, IncidentStage stage, int at) =>
      exec(
        'INSERT INTO incident_history VALUES(?,?,?,?) ON CONFLICT DO NOTHING',
        [id, mode.name, stage.index, at],
      );
  Future<EmergencyMessage?> _find(String id) => query(
    'SELECT * FROM messages WHERE id=?',
    [id],
  ).map(_decode).getSingleOrNull();
  @override
  Future<EmergencyMessage?> message(String id) => db.transaction(() async {
    await _expire();
    return _find(id);
  });
  @override
  Future<List<EmergencyMessage>> history(Conversation c) =>
      db.transaction(() async {
        await _expire();
        return query(
          'SELECT * FROM messages WHERE mode=? AND conversation=? ORDER BY created,id',
          [c.mode.name, c.id],
        ).map(_decode).get();
      });
  @override
  Future<List<TransmissionQueueItem>> queue(Mode mode) =>
      db.transaction(() async {
        await _expire();
        return query(
              """SELECT m.*,o.queued,o.attempts FROM messages m JOIN outbox o ON m.id=o.message_id
 WHERE m.mode=? AND m.state='queued' ORDER BY m.priority DESC,m.created,m.id""",
              [mode.name],
            )
            .map(
              (r) => TransmissionQueueItem(
                _decode(r),
                r.read('attempts'),
                _date(r.read('queued')),
              ),
            )
            .get();
      });
  @override
  Future<void> recoverAttempts(Mode mode, int maximum) => mutate(() async {
    await _expire();
    final interrupted = await query(
      """SELECT id,attempts FROM messages JOIN outbox
    ON id=message_id WHERE mode=? AND state='transmissionAttempted'""",
      [mode.name],
    ).get();
    for (final row in interrupted) {
      await _set(
        row.read('id'),
        row.read<int>('attempts') >= maximum
            ? Delivery.failed
            : Delivery.queued,
      );
    }
  });
  @override
  Future<void> expire() => mutate(_expire);
  Future<void> _expire() async {
    await exec(
      """UPDATE messages SET state='expired' WHERE expires<=? AND state NOT IN ('expired','recipientReceived','recipientAcknowledged')""",
      [now],
    );
    await exec(
      "DELETE FROM outbox WHERE message_id IN (SELECT id FROM messages WHERE state='expired')",
    );
  }

  Future<void> _set(String id, Delivery state) async {
    await exec('UPDATE messages SET state=? WHERE id=?', [state.name, id]);
    if (state == Delivery.queued) {
      if (await query('SELECT 1 FROM outbox WHERE message_id=?', [
            id,
          ]).getSingleOrNull() ==
          null) {
        await _capacity(id, (await _find(id))?.sos != null);
      }
      await exec(
        'INSERT INTO outbox(message_id,queued) VALUES(?,?) ON CONFLICT(message_id) DO UPDATE SET queued=excluded.queued',
        [id, now],
      );
    } else if (state == Delivery.transmissionAttempted) {
      await exec('UPDATE outbox SET attempts=attempts+1 WHERE message_id=?', [
        id,
      ]);
    } else {
      await exec('DELETE FROM outbox WHERE message_id=?', [id]);
    }
  }

  @override
  Future<void> transition(String id, Delivery next) => mutate(() async {
    await _expire();
    final m = await _find(id);
    if (m == null) throw StateError('Unknown message');
    if (m.state == next) return;
    if (m.redacted && next == Delivery.queued) {
      throw StateError('Location deleted');
    }
    if (!m.state.canMoveTo(next)) {
      throw StateError('Invalid delivery transition');
    }
    await _set(id, next);
  });

  @override
  Future<void> receipt(DeliveryReceipt receipt) => mutate(() async {
    await _expire();
    final m = await _find(receipt.messageId);
    if (m == null ||
        m.state == Delivery.expired ||
        m.state == Delivery.savedLocally ||
        receipt.at.isBefore(m.createdAt) ||
        !receipt.at.isBefore(m.expiresAt)) {
      throw StateError('Receipt does not match a live transmission');
    }
    final relay = receipt.kind == ReceiptKind.relay;
    if (!relay && receipt.nodeId != m.destinationId) {
      throw StateError('Wrong recipient');
    }
    if (m.state == Delivery.queued) {
      final retry = await query(
        'SELECT attempts FROM outbox WHERE message_id=?',
        [m.id],
      ).getSingle();
      if (retry.read<int>('attempts') == 0) {
        throw StateError('Transmission not attempted');
      }
    }
    if (m.state == Delivery.failed) {
      throw StateError('Transmission failed');
    }
    await exec('INSERT INTO receipts VALUES(?,?,?,?) ON CONFLICT DO NOTHING', [
      m.id,
      receipt.nodeId,
      receipt.kind.name,
      receipt.at.microsecondsSinceEpoch,
    ]);
    if (relay || m.state == Delivery.recipientAcknowledged) return;
    if (m.sos != null) {
      await _stage(
        m.id,
        m.mode,
        IncidentStage.received,
        receipt.at.microsecondsSinceEpoch,
      );
    }
    await _set(
      m.id,
      receipt.kind == ReceiptKind.received
          ? Delivery.recipientReceived
          : Delivery.recipientAcknowledged,
    );
  });
  @override
  Future<List<DeliveryReceipt>> receipts(String id) =>
      query('SELECT * FROM receipts WHERE message_id=? ORDER BY at,node,kind', [
            id,
          ])
          .map(
            (r) => DeliveryReceipt(
              r.read('message_id'),
              r.read('node'),
              ReceiptKind.values.byName(r.read('kind')),
              _date(r.read('at')),
            ),
          )
          .get();
}
