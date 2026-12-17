import '../domain/models.dart';
import 'storage_driver_web.dart' if (dart.library.io) 'storage_driver_native.dart' as impl;

abstract class TarazStorageDriver {
  Future<void> init();
  Future<TarazState?> loadState();
  Future<void> saveState(TarazState state);
  Future<TarazState?> loadRestoreSnapshot();
  Future<void> saveRestoreSnapshot(TarazState state);
  Future<void> clearAll();
}

TarazStorageDriver createPlatformStorageDriver() => impl.createDriver();
