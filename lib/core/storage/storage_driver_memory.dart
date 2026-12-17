import 'dart:convert';

import '../domain/models.dart';
import 'storage_driver.dart';

class InMemoryStorageDriver implements TarazStorageDriver {
  String? _rawState;
  String? _rawSnapshot;

  @override
  Future<void> init() async {}

  @override
  Future<TarazState?> loadState() async {
    if (_rawState == null) return null;
    return TarazState.fromJson(jsonDecode(_rawState!) as Map<String, dynamic>);
  }

  @override
  Future<void> saveState(TarazState state) async {
    final withTs = state.copyWith(savedAtMs: DateTime.now().millisecondsSinceEpoch);
    _rawState = jsonEncode(withTs.toJson());
  }

  @override
  Future<TarazState?> loadRestoreSnapshot() async {
    if (_rawSnapshot == null) return null;
    return TarazState.fromJson(jsonDecode(_rawSnapshot!) as Map<String, dynamic>);
  }

  @override
  Future<void> saveRestoreSnapshot(TarazState state) async {
    _rawSnapshot = jsonEncode(state.toJson());
  }

  @override
  Future<void> clearAll() async {
    _rawState = null;
    _rawSnapshot = null;
  }
}
