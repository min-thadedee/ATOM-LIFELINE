import '../domain/models.dart';
import '../domain/repositories.dart';

class PriorityService {
  int _burst = 0;
  TransmissionQueueItem choose(List<TransmissionQueueItem> ready) {
    // Reserve every fourth dispatch for the longest waiting eligible item.
    final fair = ++_burst % 4 == 0;
    ready.sort((a, b) {
      if (!fair) {
        final priority = b.message.priority.index.compareTo(
          a.message.priority.index,
        );
        if (priority != 0) {
          return priority;
        }
      }
      final age = a.queuedAt.compareTo(b.queuedAt);
      if (age != 0) {
        return age;
      }
      final created = a.message.createdAt.compareTo(b.message.createdAt);
      return created != 0 ? created : a.message.id.compareTo(b.message.id);
    });
    return ready.first;
  }
}

class MessageQueueService {
  MessageQueueService(this.store);
  final MessageRepository store;
  static const maximum = 3;
  final _schedulers = {for (final mode in Mode.values) mode: PriorityService()};
  Future<void> recover(Mode mode) => store.recoverAttempts(mode, maximum);
  DateTime due(TransmissionQueueItem item) {
    if (item.attempts == 0 || item.attempts >= maximum) {
      return item.queuedAt;
    }
    return item.queuedAt.add(Duration(seconds: 1 << item.attempts));
  }

  TransmissionQueueItem? next(List<TransmissionQueueItem> items, DateTime now) {
    final ready = items.where((i) => !due(i).isAfter(now)).toList();
    return ready.isEmpty
        ? null
        : _schedulers[ready.first.message.mode]!.choose(ready);
  }

  Future<void> failure(TransmissionQueueItem item, {bool permanent = false}) =>
      store.transition(
        item.message.id,
        permanent || item.attempts + 1 >= maximum
            ? Delivery.failed
            : Delivery.queued,
      );
}

class DeliveryReceiptService {
  DeliveryReceiptService(this.store);
  final MessageRepository store;
  Future<void> record(
    Mode source,
    DeliveryReceipt receipt,
    DateTime now,
  ) async {
    final m = await store.message(receipt.messageId);
    if (m == null ||
        m.mode != source ||
        receipt.at.isAfter(now) ||
        receipt.nodeId.trim().isEmpty) {
      throw StateError('Receipt outside current transport or time window');
    }
    await store.receipt(receipt);
  }
}
