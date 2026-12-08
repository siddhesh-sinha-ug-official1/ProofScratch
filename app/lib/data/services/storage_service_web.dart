import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:web/web.dart' as web;

import '../../core/app_config.dart';
import 'storage_service.dart';

const _storageKey = 'proofscratch.flutter.state.v1';
const _corruptBackupKey = 'proofscratch.flutter.state.v1.corrupt_bak';

class WebStorageService implements StorageService {
  WebStorageService({StorageErrorCallback? onSaveError})
      : _onSaveError = onSaveError;

  final StorageErrorCallback? _onSaveError;
  String? _lastSaveError;

  String? get lastSaveError => _lastSaveError;

  @override
  Future<StorageLoadResult> loadState() async {
    try {
      final raw = web.window.localStorage.getItem(_storageKey);
      if (raw == null || raw.trim().isEmpty) {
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
    } catch (_) {
      // Ignore quota errors while writing backup
    }
    try {
      web.window.localStorage.removeItem(_storageKey);
    } catch (_) {}
  }

  @override
  Future<void> saveState(Map<String, dynamic> state) async {
    try {
      web.window.localStorage.setItem(_storageKey, jsonEncode(state));
      _lastSaveError = null;
    } catch (e) {
      final msg = 'Could not save progress in browser storage: '
          '${formatUserError(e)}';
      _lastSaveError = msg;
      debugPrint('[ProofScratch WebStorage] $msg');
      _onSaveError?.call(msg);
    }
  }
}

StorageService createPlatformStorageService({
  StorageErrorCallback? onSaveError,
}) =>
    WebStorageService(onSaveError: onSaveError);
