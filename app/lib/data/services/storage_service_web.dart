import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:web/web.dart' as web;

import 'storage_service.dart';

const _storageKey = 'proofscratch.flutter.state.v1';
const _corruptBackupKey = 'proofscratch.flutter.state.v1.corrupt_bak';

class WebStorageService implements StorageService {
  @override
  Future<StorageLoadResult> loadState() async {
    try {
      final raw = web.window.localStorage.getItem(_storageKey);
      if (raw == null || raw.isEmpty) {
        return const StorageLoadResult(<String, dynamic>{});
      }
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return StorageLoadResult(decoded);
      }
      _backupCorrupt(raw);
      return const StorageLoadResult(
        <String, dynamic>{},
        recoveredFromCorruption: true,
      );
    } on FormatException catch (e) {
      debugPrint('[ProofScratch WebStorage] Corrupt JSON detected: $e');
      try {
        final raw = web.window.localStorage.getItem(_storageKey);
        if (raw != null) _backupCorrupt(raw);
      } catch (_) {}
      return const StorageLoadResult(
        <String, dynamic>{},
        recoveredFromCorruption: true,
      );
    } catch (e) {
      debugPrint('[ProofScratch WebStorage] Read failed: $e');
      return const StorageLoadResult(<String, dynamic>{});
    }
  }

  void _backupCorrupt(String raw) {
    try {
      web.window.localStorage.setItem(_corruptBackupKey, raw);
      web.window.localStorage.removeItem(_storageKey);
    } catch (_) {
      // Ignore quota errors while backing up
    }
  }

  @override
  Future<void> saveState(Map<String, dynamic> state) async {
    try {
      web.window.localStorage.setItem(_storageKey, jsonEncode(state));
    } catch (e) {
      debugPrint('[ProofScratch WebStorage] Save failed (quota/private): $e');
    }
  }
}

StorageService createPlatformStorageService() => WebStorageService();
