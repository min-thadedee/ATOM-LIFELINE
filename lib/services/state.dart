import 'dart:async';

import 'access.dart';
import '../communication/mesh/platform_link.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/local_store.dart';
import '../domain/repositories.dart';
import '../domain/models.dart';
import '../communication/adapter.dart';
import '../communication/local_network_adapter.dart';
import '../communication/lan_host.dart';
import '../communication/simulation_adapter.dart';
import 'communication_service.dart';
import 'message_orchestrator.dart';

final accessProvider = Provider((ref) => OperatorAccess());
final lanProvider = Provider<LocalNetworkAdapter>((ref) {
  ref.watch(repositoryProvider);
  final lan = LocalNetworkAdapter(loadKey: deviceKey);
  ref.listen(preferencesProvider, (old, next) {
    if (old?.asData?.value.role == Role.operator &&
        next.asData?.value.role != Role.operator) {
      lan.disconnect();
    }
  });
  return lan;
});
final hostProvider = Provider<LanHost>((ref) {
  final host = LanHost();
  ref.onDispose(host.dispose);
  ref.listen(preferencesProvider, (old, next) {
    if (next.asData?.value.mode != Mode.lan ||
        next.asData?.value.role != Role.operator) {
      host.stop();
    }
  });
  return host;
});
final simulationProvider = Provider<SimulationAdapter>(
  (ref) => SimulationAdapter(ref.watch(repositoryProvider)),
);
final meshProvider = Provider<MeshtasticAdapter>((ref) {
  ref.watch(repositoryProvider);
  return MeshtasticAdapter(link: PlatformLink.current());
});
final engineProvider = Provider<MessageOrchestrator>((ref) {
  final engine = MessageOrchestrator(
    ref.watch(repositoryProvider),
    CommunicationService([
      ref.watch(lanProvider),
      ref.watch(simulationProvider),
      ref.watch(meshProvider),
    ]),
  );
  ref.onDispose(engine.dispose);
  return engine;
});

final engineReadyProvider = FutureProvider<void>((ref) async {
  final mode = ref.watch(
    preferencesProvider.select((s) => s.asData?.value.mode),
  );
  if (mode != null) {
    await ref.watch(engineProvider).activate(mode);
  }
}, retry: (_, _) => null);

final repositoryProvider = Provider<LocalRepository>((ref) {
  final access = ref.watch(accessProvider);
  final repository = openDeviceStore(() => access.allowed);
  ref.onDispose(repository.close);
  return repository;
});
final storeProvider = Provider<PreferencesStore>(
  (ref) => ref.watch(repositoryProvider),
);
final activityProvider = StreamProvider.autoDispose.family<Activity, Mode>(
  (ref, mode) => ref.watch(repositoryProvider).watchActivity(mode),
  retry: (_, _) => null,
);
final preferencesProvider =
    AsyncNotifierProvider<SettingsController, Preferences>(
      SettingsController.new,
      retry: (_, _) => null,
    );

class SettingsController extends AsyncNotifier<Preferences> {
  @override
  Future<Preferences> build() async {
    ref.onDispose(() => _expiry?.cancel());
    final access = ref.watch(accessProvider);
    final store = ref.watch(storeProvider);
    final value = await store.read();
    if (value.role == Role.operator && !access.allowed) {
      final locked = value.copy(role: Role.citizen);
      await store.write(locked);
      return locked;
    }
    return value;
  }

  Timer? _expiry;

  void useDefaults() => state = const AsyncData(Preferences());
  Future<void> _writes = Future.value();
  Future<bool> save(Preferences next) async {
    final access = ref.read(accessProvider);
    if (next.role == Role.operator) {
      if (!access.allowed) return false;
      _expiry ??= Timer(OperatorAccess.lifetime, () {
        access.revoke();
        save(
          (state.asData?.value ?? const Preferences()).copy(role: Role.citizen),
        );
      });
    } else {
      access.revoke();
      _expiry?.cancel();
      _expiry = null;
    }
    state = AsyncData(next);
    final store = ref.read(storeProvider);
    final write = _writes.then((_) => store.write(next));
    _writes = write.catchError((Object _) {});
    try {
      await write;
      return true;
    } catch (_) {
      return false;
    }
  }
}

final pageProvider = NotifierProvider<Navigation, PageId>(Navigation.new);

class Navigation extends Notifier<PageId> {
  @override
  PageId build() => PageId.home;
  void open(PageId page) => state = page;
}
