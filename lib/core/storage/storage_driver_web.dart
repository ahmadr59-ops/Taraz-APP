import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../domain/models.dart';
import 'storage_driver.dart';

TarazStorageDriver createDriver() => WebPrefsStorageDriver();

class WebPrefsStorageDriver implements TarazStorageDriver {
  static const String _stateKey = 'taraz_web_state_v1';
  static const String _snapshotKey = 'taraz_web_before_restore_v1';

  SharedPreferences? _prefs;

  @override
  Future<void> init() async {
    _prefs ??= await SharedPreferences.getInstance();
  }

  Future<SharedPreferences> _ensurePrefs() async {
    if (_prefs == null) await init();
    return _prefs!;
  }

  @override
  Future<TarazState?> loadState() async {
    final prefs = await _ensurePrefs();
    final raw = prefs.getString(_stateKey);
    if (raw == null || raw.isEmpty) return null;
    return TarazState.fromJson(jsonDecode(raw) as Map<String, dynamic>);
  }

  @override
  Future<void> saveState(TarazState state) async {
    final prefs = await _ensurePrefs();
    final withTs = state.copyWith(savedAtMs: DateTime.now().millisecondsSinceEpoch);
    await prefs.setString(_stateKey, jsonEncode(withTs.toJson()));
  }

  @override
  Future<TarazState?> loadRestoreSnapshot() async {
    final prefs = await _ensurePrefs();
    final raw = prefs.getString(_snapshotKey);
    if (raw == null || raw.isEmpty) return null;
    return TarazState.fromJson(jsonDecode(raw) as Map<String, dynamic>);
  }

  @override
  Future<void> saveRestoreSnapshot(TarazState state) async {
    final prefs = await _ensurePrefs();
    await prefs.setString(_snapshotKey, jsonEncode(state.toJson()));
  }

  @override
  Future<void> clearAll() async {
    final prefs = await _ensurePrefs();
    await prefs.remove(_stateKey);
    await prefs.remove(_snapshotKey);
  }
}
