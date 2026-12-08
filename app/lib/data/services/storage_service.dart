import 'storage_service_io.dart'
    if (dart.library.js_interop) 'storage_service_web.dart' as impl;

typedef StorageErrorCallback = void Function(String message);

class StorageLoadResult {
  const StorageLoadResult(
    this.data, {
    this.recoveredFromCorruption = false,
  });

  final Map<String, dynamic> data;
  final bool recoveredFromCorruption;
}

abstract class StorageService {
  Future<StorageLoadResult> loadState();
  Future<void> saveState(Map<String, dynamic> state);
}

StorageService createStorageService({StorageErrorCallback? onSaveError}) =>
    impl.createPlatformStorageService(onSaveError: onSaveError);
