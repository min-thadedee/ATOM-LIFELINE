import 'dart:convert';
import 'dart:typed_data';

/// Narrow protobuf wire subset. Field references in docs/MESHTASTIC.md.
Never _invalid() => throw const FormatException('Invalid radio frame');
List<int> _uint(int n) {
  if (n < 0 || n > 0xffffffff) _invalid();
  final result = <int>[];
  while (n >= 128) {
    result.add((n & 127) | 128);
    n >>= 7;
  }
  return [...result, n];
}

List<int> _bytes(int field, List<int> body) => [
  field * 8 + 2,
  ..._uint(body.length),
  ...body,
];
List<int> _fixed(int field, int n) => [
  field * 8 + 5,
  for (int s = 0; s < 32; s += 8) (n >> s) & 255,
];

class _Fields {
  _Fields(List<int> bytes) {
    if (bytes.length > 512) _invalid();
    int p = 0;
    int read(int length) {
      final old = p;
      p += length;
      if (length < 0 || p > bytes.length) _invalid();
      return old;
    }

    int number() {
      int value = 0;
      for (int shift = 0; shift < 64; shift += 7) {
        final b = bytes[read(1)];
        if (shift == 63 && b > 1) _invalid();
        value |= (b & 127) << shift;
        if (b < 128) return value;
      }
      _invalid();
    }

    while (p < bytes.length) {
      final key = number();
      if (key < 8 || key > 0xffffffff) _invalid();
      final field = key >> 3;
      final wire = key & 7;
      if (fields.containsKey(field)) _invalid();
      switch (wire) {
        case 0:
          fields[field] = number();
        case 1:
          read(8);
        case 2:
          final length = number();
          if (length < 0 || length > 512) _invalid();
          final start = read(length);
          fields[field] = bytes.sublist(start, p);
        case 5:
          final start = read(4);
          fields[field] =
              bytes[start] |
              bytes[start + 1] << 8 |
              bytes[start + 2] << 16 |
              bytes[start + 3] << 24;
        default:
          _invalid();
      }
      types[field] = wire;
    }
  }
  final fields = <int, Object>{}, types = <int, int>{};
  int integer(int key, {bool fixed = false}) {
    if (types[key] != (fixed ? 5 : 0)) _invalid();
    final n = fields[key] as int;
    if (n < 0 || n > 0xffffffff) _invalid();
    return n;
  }

  List<int> bytes(int key) {
    if (types[key] != 2) _invalid();
    return fields[key] as List<int>;
  }
}

sealed class RadioEvent {}

class LocalNode extends RadioEvent {
  LocalNode(this.id);
  final int id;
}

class ConfigEnd extends RadioEvent {
  ConfigEnd(this.token);
  final int token;
}

class RadioText extends RadioEvent {
  RadioText(this.from, this.to, this.id, this.text);
  final int from, to, id;
  final String text;
}

enum RouteOutcome { radioAck, radioNak }

class RouteReport extends RadioEvent {
  RouteOutcome get outcome =>
      reason == 0 ? RouteOutcome.radioAck : RouteOutcome.radioNak;
  RouteReport(this.from, this.to, this.request, this.reason);
  final int from, to, request, reason;
}

class MeshWire {
  static const maxPayload = 233;
  static Uint8List config(int token) =>
      Uint8List.fromList([0x18, ..._uint(token)]);
  static Uint8List text(int destination, int packet, List<int> utf8Text) {
    if (destination <= 0 ||
        destination >= 0xffffffff ||
        packet <= 0 ||
        packet > 0xffffffff ||
        utf8Text.isEmpty ||
        utf8Text.length > maxPayload) {
      _invalid();
    }
    final data = [8, 1, ..._bytes(2, utf8Text)];
    return Uint8List.fromList(
      _bytes(1, [
        ..._fixed(2, destination),
        ..._bytes(4, data),
        ..._fixed(6, packet),
        80,
        1,
      ]),
    );
  }

  static RadioEvent? parse(List<int> bytes) {
    if (bytes.isEmpty) _invalid();
    final frame = _Fields(bytes);
    final variants = frame.types.keys.where((key) => key != 1);
    if (variants.length > 1) _invalid();
    if (variants.isEmpty) return null;
    switch (variants.single) {
      case 3:
        return LocalNode(_Fields(frame.bytes(3)).integer(1));
      case 7:
        return ConfigEnd(frame.integer(7));
      case 2:
        break;
      default:
        return null;
    }
    final mesh = _Fields(frame.bytes(2));
    if (!mesh.types.containsKey(4) || mesh.types.containsKey(5)) return null;
    if (mesh.types.containsKey(3) && mesh.integer(3) != 0) return null;
    final data = _Fields(mesh.bytes(4));
    final port = data.integer(1);
    if (port != 1 && port != 5) return null;
    final payload = data.bytes(2);
    if (payload.length > maxPayload) _invalid();
    final from = mesh.integer(1, fixed: true),
        to = mesh.integer(2, fixed: true);
    if (port == 1) {
      return RadioText(
        from,
        to,
        mesh.integer(6, fixed: true),
        utf8.decode(payload),
      );
    }
    final route = _Fields(payload);
    if (!route.types.containsKey(3) ||
        route.types.containsKey(1) ||
        route.types.containsKey(2)) {
      return null;
    }
    return RouteReport(
      from,
      to,
      data.integer(6, fixed: true),
      route.integer(3),
    );
  }
}

/// USB stream framing only. BLE values are unframed datagrams.
class SerialFrames {
  final _pending = <int>[];
  static Uint8List wrap(Uint8List value) {
    if (value.isEmpty || value.length > 512) _invalid();
    return Uint8List.fromList([
      0x94,
      0xc3,
      value.length >> 8,
      value.length & 255,
      ...value,
    ]);
  }

  Iterable<Uint8List> add(Uint8List chunk) sync* {
    for (final b in chunk) {
      if (_pending.isEmpty && b != 0x94) continue;
      if (_pending.length == 1 && b != 0xc3) {
        _pending.clear();
        if (b != 0x94) continue;
      }
      _pending.add(b);
      if (_pending.length < 4) continue;
      final size = _pending[2] * 256 + _pending[3];
      if (size == 0 || size > 512) {
        _pending.clear();
        continue;
      }
      if (_pending.length == size + 4) {
        final value = Uint8List.fromList(_pending.sublist(4));
        _pending.clear();
        yield value;
      }
    }
  }
}
