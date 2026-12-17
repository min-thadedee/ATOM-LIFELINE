import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../domain/models.dart';

class DeviceStore {
  late final _storage = SharedPreferencesAsync();
  static const _key = 'disasterlink.preferences.v1';
  Future<Preferences> read() async {
    final raw = await _storage.getString(_key);
    if (raw == null) return const Preferences();
    final data = jsonDecode(raw) as Map<String, dynamic>;
    return Preferences(
      role: Role.values.asNameMap()[data['role']] ?? Role.citizen,
      mode: Mode.values.asNameMap()[data['mode']] ?? Mode.lan,
      large: data['large'] == true,
    );
  }
}
