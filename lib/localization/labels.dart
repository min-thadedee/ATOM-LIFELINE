import '../domain/models.dart';
import '../communication/availability.dart';
import 'strings.dart';

extension PageLabel on PageId {
  String get label => const [
    'Home',
    'Messages',
    'Emergency SOS',
    'Incidents',
    'Offline map',
    'Network',
    'Settings',
  ][index].tr;
}

extension ModeLabel on Mode {
  String get label =>
      const ['Local Network', 'Simulation', 'Hardware'][index].tr;
  String get connection => switch (availability(this)) {
    Availability.disconnected => 'Disconnected',
    Availability.simulatorInactive => 'Simulation inactive',
    Availability.hardwareUnavailable => 'Hardware Not Connected',
  }.tr;
}

extension RoleLabel on Role {
  String get label =>
      (this == Role.citizen ? 'Citizen' : 'Emergency operator').tr;
}

const warning =
    'Development only. TLS to host only. Synthetic data only. Test SOS only. No verified emergency dispatch service.';
