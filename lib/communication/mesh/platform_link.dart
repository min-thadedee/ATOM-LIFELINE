import 'dart:io';

import 'package:flutter/services.dart';

import 'link.dart';

class PlatformLink implements RadioLink {
  PlatformLink(this.kind);
  static PlatformLink? current() => Platform.isWindows
      ? PlatformLink(LinkKind.windowsSerial)
      : Platform.isAndroid
      ? PlatformLink(LinkKind.androidBle)
      : null;
  @override
  final LinkKind kind;
  static const _channel = MethodChannel('disasterlink/mesh');
  Future<T?> _call<T>(String method, [Object? value]) async {
    try {
      return await _channel.invokeMethod<T>(method, value);
    } on PlatformException catch (e) {
      throw LinkFault.values.where((v) => v.name == e.code).firstOrNull ??
          LinkFault.unavailable;
    } on MissingPluginException {
      throw LinkFault.unsupported;
    }
  }

  @override
  Future<List<RadioDevice>> discover() async {
    final rows = await _call<List<Object?>>('discover') ?? [];
    return [
      for (final id in rows.cast<String>())
        RadioDevice(
          id,
          kind == LinkKind.windowsSerial
              ? id
              : 'BLE · ${id.substring(id.length - 5)}',
        ),
    ];
  }

  @override
  Future<void> open(RadioDevice device) => _call<void>('open', device.id);
  @override
  Future<void> write(Uint8List bytes) => _call<void>('write', bytes);
  @override
  Future<Uint8List> read() async =>
      (await _call<Uint8List>('read')) ?? Uint8List(0);
  @override
  Future<void> close() => _call<void>('close');
}
