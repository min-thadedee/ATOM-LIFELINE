import 'dart:math';

import '../domain/models.dart';
import 'envelope.dart';

enum Scenario {
  flood('Flood', 'Water rising · shelter assistance requested'),
  earthquake('Earthquake', 'Road blocked · inspection requested'),
  storm('Severe storm', 'Power outage · supplies requested'),
  partition(
    'Temporary network partition',
    'Relay outage · welfare check requested',
  );

  const Scenario(this.label, this.request);
  final String label, request;
  String get conversation => 'sim5.$name';
}

enum NodeRole { citizen, relay, operations }

class VirtualNode {
  VirtualNode(
    this.id,
    this.name,
    this.role,
    this.battery, {
    this.online = true,
  });
  final String id, name;
  final NodeRole role;
  int battery;
  bool online;
  bool get available => online && battery > 0;
  final List<_Packet> _queue = [];
  int get queued => _queue.length;
}

class VirtualLink {
  VirtualLink(
    this.a,
    this.b, {
    this.enabled = true,
    this.delay = 1,
    this.loss = 0,
    this.duplicates = 0,
  });
  final String a, b;
  bool enabled;
  int delay, loss, duplicates;
  String? other(String id) => a == id
      ? b
      : b == id
      ? a
      : null;
}

enum SimEventKind {
  submitted,
  queued,
  waiting,
  forwarded,
  ackForwarded,
  loss,
  duplicate,
  received,
  acknowledged,
  expired,
  failed,
  change,
}

class SimEvent {
  const SimEvent(this.tick, this.node, this.kind, this.text, [this.message]);
  final int tick;
  final String node, text;
  final SimEventKind kind;
  final MessageEnvelope? message;
}

class _Packet {
  _Packet(this.item, this.deadline);
  final MessageEnvelope item;
  final int deadline;
  bool ack = false, waiting = false;
  int attempts = 0, elapsed = 0;
  String? next;
}

class SimulationGraph {
  SimulationGraph(this.scenario, {this.seed = 42}) : _random = Random(seed) {
    final storm = scenario == Scenario.storm;
    final quake = scenario == Scenario.earthquake;
    for (final node in [
      VirtualNode(
        'citizen',
        'Citizen terminal',
        NodeRole.citizen,
        quake ? 51 : 86,
      ),
      VirtualNode(
        'relay',
        'Community relay',
        NodeRole.relay,
        storm ? 38 : 73,
        online: scenario != Scenario.partition,
      ),
      VirtualNode(
        'eoc',
        'Emergency operations center',
        NodeRole.operations,
        96,
      ),
    ]) {
      nodes[node.id] = node;
    }
    links.addAll([
      VirtualLink(
        'citizen',
        'relay',
        delay: quake ? 2 : 1,
        loss: storm ? 35 : 0,
        duplicates: quake ? 50 : 0,
      ),
      VirtualLink('relay', 'eoc', delay: storm ? 3 : 1, loss: storm ? 25 : 0),
    ]);
    if (scenario == Scenario.partition) {
      restoreAt = 8;
    }
  }
  final Scenario scenario;
  final int seed;
  final Random _random;
  final nodes = <String, VirtualNode>{};
  final links = <VirtualLink>[];
  void forget(Set<String> ids) {
    for (final node in nodes.values) {
      node._queue.removeWhere((packet) => ids.contains(packet.item.id));
    }
    events.removeWhere((event) => ids.contains(event.message?.id));
    for (final id in ids) {
      if (outcomes.containsKey(id)) {
        outcomes[id] = 'Location cleared · see message status';
      }
    }
  }

  void allowRetry(String id) => _seen.remove(id);
  final _seen = <String>{};
  final outcomes = <String, String>{};
  final events = <SimEvent>[];
  List<SimEvent>? _batch;
  int tick = 0;
  int? restoreAt;
  int get pending => nodes.values.fold(0, (n, node) => n + node.queued);
  void _log(
    String node,
    SimEventKind kind,
    String text, [
    MessageEnvelope? message,
  ]) {
    final event = SimEvent(tick, node, kind, text, message);
    events.add(event);
    _batch?.add(event);
    if (events.length > 150) {
      events.removeAt(0);
    }
  }

  void setOnline(String id, bool online, {int? restoreAfter}) {
    final node = nodes[id]!;
    node.online = online;
    if (id == 'relay') {
      restoreAt = !online && restoreAfter != null ? tick + restoreAfter : null;
    }
    _log(
      id,
      SimEventKind.change,
      '${node.name} ${online ? 'online' : 'offline'}',
    );
  }

  void enqueue(MessageEnvelope m, int ttl) {
    if (m.mode != Mode.simulation ||
        !nodes.containsKey(m.sender) ||
        !nodes.containsKey(m.destination) ||
        m.sender == m.destination) {
      throw ArgumentError('Invalid simulated route');
    }
    if (!_seen.add(m.id)) {
      _log(
        m.sender,
        SimEventKind.duplicate,
        'Duplicate submission suppressed',
        m,
      );
      return;
    }
    final start = m.sender;
    _log(
      start,
      SimEventKind.submitted,
      m.type == MessageType.text ? 'Message submitted' : 'Emergency submitted',
      m,
    );
    nodes[start]!._queue.add(_Packet(m, tick + ttl));
    outcomes[m.id] = 'Queued';
    _log(start, SimEventKind.queued, 'Queued at ${nodes[start]!.name}', m);
  }

  // Breadth-first search returns the first edge of the shortest available path.
  VirtualLink? route(String from, String to) {
    if (nodes[from]?.available != true) {
      return null;
    }
    final visited = {from};
    final frontier = <(String, VirtualLink?)>[(from, null)];
    for (var i = 0; i < frontier.length; i++) {
      final (id, first) = frontier[i];
      for (final link in links) {
        final next = link.other(id);
        if (!link.enabled ||
            next == null ||
            nodes[next]?.available != true ||
            !visited.add(next)) {
          continue;
        }
        if (next == to) {
          return first ?? link;
        }
        frontier.add((next, first ?? link));
      }
    }
    return null;
  }

  List<SimEvent> advance({DateTime? now}) {
    final batch = <SimEvent>[];
    _batch = batch;
    tick++;
    if (restoreAt == tick) {
      setOnline('relay', true);
    }
    // Snapshot the queues so a packet cannot cross multiple edges in one tick.
    final work = [
      for (final node in nodes.values)
        for (final p in node._queue) (node, p),
    ];
    for (final (node, p) in work) {
      final m = p.item;
      void finish(SimEventKind kind, String detail) {
        node._queue.remove(p);
        outcomes[m.id] = detail;
        _log(node.id, kind, detail, m);
      }

      if (tick >= p.deadline || (now != null && !m.expires.isAfter(now))) {
        finish(
          SimEventKind.expired,
          p.ack ? 'Received · ACK expired' : 'Expired',
        );
        continue;
      }
      final goal = p.ack ? m.sender : m.destination;
      final link = route(node.id, goal);
      if (link == null) {
        if (!p.waiting) {
          _log(
            node.id,
            SimEventKind.waiting,
            'No path · retained at ${node.name}',
            m,
          );
        }
        p.waiting = true;
        p.elapsed = 0;
        outcomes[m.id] = p.ack ? 'Received · ACK waiting' : 'Queued · no path';
        continue;
      }
      p.waiting = false;
      final next = link.other(node.id)!;
      if (next != p.next) {
        p.next = next;
        p.elapsed = 0;
      }
      if (++p.elapsed < link.delay) {
        continue;
      }
      p.elapsed = 0;
      final target = nodes[next]!;
      final label = p.ack ? 'ACK' : 'Message';
      if (_random.nextInt(100) < link.loss) {
        _log(
          node.id,
          SimEventKind.loss,
          '$label lost · attempt ${++p.attempts}/3',
          m,
        );
        if (p.attempts >= 3) {
          finish(
            SimEventKind.failed,
            p.ack ? 'Received · ACK lost' : 'Failed · packet loss',
          );
        }
        continue;
      }
      p.attempts = 0;
      node._queue.remove(p);
      _log(
        node.id,
        p.ack ? SimEventKind.ackForwarded : SimEventKind.forwarded,
        '$label forwarded · ${node.id} → $next',
        m,
      );
      // Both copies carry the same hop identity. Only the first copy advances.
      final copies = _random.nextInt(100) < link.duplicates ? 2 : 1;
      final accepted = <String>{};
      for (var i = 0; i < copies; i++) {
        if (!accepted.add(m.id)) {
          _log(
            next,
            SimEventKind.duplicate,
            'Duplicate $label suppressed at $next',
            m,
          );
          continue;
        }
        if (next != goal) {
          target._queue.add(p);
          outcomes[m.id] = p.ack
              ? 'Received · ACK in transit'
              : 'Forwarded to ${target.name}';
        } else if (!p.ack) {
          p.ack = true;
          target._queue.add(p);
          outcomes[m.id] = 'Received · ACK queued';
          _log(next, SimEventKind.received, 'Received at ${target.name}', m);
        } else {
          outcomes[m.id] = 'Acknowledged';
          _log(
            next,
            SimEventKind.acknowledged,
            'Recipient acknowledgement returned',
            m,
          );
        }
      }
    }
    _batch = null;
    return batch;
  }
}
