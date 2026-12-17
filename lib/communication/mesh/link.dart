import 'dart:typed_data';

enum LinkKind { androidBle, windowsSerial }

enum LinkFault { permission, disabled, unsupported, unavailable, disconnected }

class RadioDevice {
  const RadioDevice(this.id, this.label);
  final String id, label;
}

abstract interface class RadioLink {
  LinkKind get kind;
  Future<List<RadioDevice>> discover();
  Future<void> open(RadioDevice device);
  Future<void> write(Uint8List bytes);
  Future<Uint8List> read();
  Future<void> close();
}
