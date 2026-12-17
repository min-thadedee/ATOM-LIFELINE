import 'models.dart';

abstract interface class PreferencesStore {
  Future<ApplicationSettings> read();
  Future<void> write(ApplicationSettings value);
}

abstract interface class MessageRepository {
  Future<bool> saveMessage(
    EmergencyMessage message, {
    bool enqueue = false,
    bool incoming = false,
  });
  Future<void> enqueueBatch(List<EmergencyMessage> messages);
  Future<void> markRead(Iterable<String> ids);
  Future<EmergencyMessage?> message(String id);
  Future<List<EmergencyMessage>> history(Conversation conversation);
  Future<List<TransmissionQueueItem>> queue(Mode mode);
  Future<void> recoverAttempts(Mode mode, int maximum);
  Future<void> transition(String id, Delivery next);
  Future<void> receipt(DeliveryReceipt receipt);
  Future<List<DeliveryReceipt>> receipts(String id);
  Future<void> expire();
  Future<Set<String>> forgetLocation(String id);
}

abstract interface class IncidentRepository {
  Future<void> annotate(
    EmergencyIncident incident, {
    String note,
    District? district,
  });
  Future<void> advance(EmergencyIncident incident, IncidentStage next);
  Future<void> saveIncident(EmergencyIncident incident);
  Future<List<EmergencyIncident>> incidents(Mode mode);
}

abstract interface class LocalRepository
    implements PreferencesStore, MessageRepository, IncidentRepository {
  Stream<Activity> watchActivity(Mode mode);
  Future<void> expireSimulation(String id);
  Future<List<EmergencyMessage>> pendingSimulation();
  Future<void> resetSimulation();
  Future<void> saveIdentity(UserIdentity user, DeviceIdentity device);
  Future<UserIdentity?> user(String id);
  Future<DeviceIdentity?> device(String id);
  Future<void> saveNode(CommunicationNode node);
  Future<List<CommunicationNode>> nodes(Mode mode);
  Future<void> logEvent(NetworkEvent event);
  Future<List<NetworkEvent>> events(Mode mode);
  Future<void> saveLocation(LocationRecord location);
  Future<List<LocationRecord>> locations(String userId);
  Future<void> close();
}
