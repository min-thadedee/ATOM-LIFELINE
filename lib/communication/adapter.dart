import '../domain/models.dart';
import 'envelope.dart';

export 'mesh/meshtastic_adapter.dart';

enum ConnectionStatus { unavailable, disconnected, connecting, connected }

enum SendResult { accepted, temporaryFailure, rejected }

enum TransportError {
  unavailable,
  connectionFailed,
  sendFailed,
  timeout,
  invalidEvent,
  storageFailure,
}

class TransportCapabilities {
  const TransportCapabilities({
    this.supported = false,
    this.receipts = false,
    this.manualConnection = false,
    this.maxContentBytes = 0,
  });
  final bool supported, receipts, manualConnection;
  final int maxContentBytes;
}

abstract interface class CommunicationAdapter {
  Mode get mode;
  TransportCapabilities get capabilities;
  ConnectionStatus get status;
  Stream<ConnectionStatus> get statusChanges;
  Stream<MessageEnvelope> get incoming;
  Stream<DeliveryReceipt> get receipts;
  Stream<TransportError> get errors;
  Future<void> initialize();
  Future<void> connect();
  Future<void> disconnect();

  /// Accepted means adapter handoff only. Never implies recipient delivery.
  Future<SendResult> send(MessageEnvelope message);
  Future<void> dispose();
}

abstract interface class RoutedAdapter implements CommunicationAdapter {
  bool eligible(EmergencyMessage message);
  void stored(MessageEnvelope message);
}
