import '../domain/models.dart';

enum Availability { disconnected, simulatorInactive, hardwareUnavailable }

Availability availability(Mode mode) => switch (mode) {
  Mode.lan => Availability.disconnected,
  Mode.simulation => Availability.simulatorInactive,
  Mode.hardware => Availability.hardwareUnavailable,
};
