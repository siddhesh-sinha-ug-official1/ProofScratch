import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;

import 'storage_service.dart';

class IoStorageService implements StorageService {
  IoStorageService({@visibleForTesting Directory? directoryOverride})
      : _directoryOverride = directoryOverride;

  static const MethodChannel _androidChannel =
      MethodChannel('dev.proofscratch/storage');

  final Directory? _directoryOverride;
  String? _cachedAndroidDir;
  int _tmpSeq = 0;

  Future<String?> _resolveAndroidFilesDir() async {
    if (_cachedAndroidDir != null) return _cachedAndroidDir;
    try {
      final path = await _androidChannel.invokeMethod<String>('getAppDataDir');
      if (path != null && path.trim().isNotEmpty) {
        _cachedAndroidDir = path.trim();
        return _cachedAndroidDir;
      }
    } on MissingPluginException {
      // Headless unit test without platform runner channel
    } on PlatformException catch (e) {
      debugPrint('[ProofScratch Storage] Android channel error: $e');
    } catch (e) {
      debugPrint('[ProofScratch Storage] Android dir lookup failed: $e');
    }
    return null;
  }

  Future<File> _resolveFile() async {
    if (_directoryOverride != null) {
      return File(p.join(_directoryOverride.path, 'state.json'));
    }
    final env = Platform.environment;
    if (Platform.isWindows) {
      final base =
          env['APPDATA'] ?? env['USERPROFILE'] ?? Directory.current.path;
      return File(p.join(base, 'ProofScratch', 'state.json'));
    }
    if (Platform.isIOS) {
      final home = env['HOME'] ?? Directory.systemTemp.path;
      return File(p.join(home, 'Documents', '.proofscratch', 'state.json'));
    }
    if (Platform.isAndroid) {
      final filesDir = await _resolveAndroidFilesDir();
      if (filesDir != null) {
        return File(p.join(filesDir, 'proofscratch', 'state.json'));
      }
      final fallback = env['HOME'] ?? Directory.current.path;
      return File(p.join(fallback, '.proofscratch', 'state.json'));
    }
    final home = env['HOME'] ?? Directory.current.path;
    return File(p.join(home, '.proofscratch', 'state.json'));
  }

  Future<void> _backupCorruptFile(File file) async {
    try {
      if (!await file.exists()) return;
      final stamp = DateTime.now().millisecondsSinceEpoch;
      final bak = File('${file.path}.corrupt.$stamp.bak');
      await file.rename(bak.path);
    } catch (e) {
      debugPrint('[ProofScratch Storage] Could not back up corrupt state: $e');
    }
  }

  @override
  Future<StorageLoadResult> loadState() async {
    final file = await _resolveFile();
    try {
      if (!await file.exists()) {
        return const StorageLoadResult(<String, dynamic>{});
      }
      final raw = await file.readAsString();
      if (raw.trim().isEmpty) {
        await _backupCorruptFile(file);
        return const StorageLoadResult(
          <String, dynamic>{},
          recoveredFromCorruption: true,
        );
      }
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return StorageLoadResult(decoded);
      }
      await _backupCorruptFile(file);
      return const StorageLoadResult(
        <String, dynamic>{},
        recoveredFromCorruption: true,
      );
    } on FormatException catch (e) {
      debugPrint('[ProofScratch Storage] Corrupt JSON detected: $e');
      await _backupCorruptFile(file);
      return const StorageLoadResult(
        <String, dynamic>{},
        recoveredFromCorruption: true,
      );
    } on FileSystemException catch (e) {
      debugPrint('[ProofScratch Storage] Unreadable state file detected: $e');
      await _backupCorruptFile(file);
      return const StorageLoadResult(
        <String, dynamic>{},
        recoveredFromCorruption: true,
      );
    } catch (e) {
      debugPrint('[ProofScratch Storage] Failed to read state: $e');
      return const StorageLoadResult(<String, dynamic>{});
    }
  }

  @override
  Future<void> saveState(Map<String, dynamic> state) async {
    try {
      final file = await _resolveFile();
      await file.parent.create(recursive: true);
      final seq = ++_tmpSeq;
      final tmpFile = File('${file.path}.tmp.$pid.$seq');
      final payload = jsonEncode(state);
      try {
        await tmpFile.writeAsString(payload, flush: true);
        try {
          await tmpFile.rename(file.path);
        } on FileSystemException {
          // Fallback if target is briefly locked on Windows
          await tmpFile.copy(file.path);
        }
      } finally {
        if (await tmpFile.exists()) {
          await tmpFile.delete();
        }
      }
    } catch (e) {
      debugPrint('[ProofScratch Storage] Failed to persist state: $e');
    }
  }
}

StorageService createPlatformStorageService() => IoStorageService();
