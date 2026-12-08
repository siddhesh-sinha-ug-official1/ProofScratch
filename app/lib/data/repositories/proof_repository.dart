import 'package:flutter/foundation.dart';

import '../../core/app_config.dart';
import '../../domain/models/backend_config.dart';
import '../../domain/models/game_models.dart';
import '../../domain/models/step_node.dart';
import '../services/local_lean_backend.dart';
import '../services/proof_backend.dart';
import '../services/remote_http_backend.dart';
import '../services/storage_service.dart';

typedef EnvDetector = Future<DetectedLeanEnv> Function({
  String? overrideElanHome,
  String? overrideProjectDir,
});

typedef LakeBuilder = Future<bool> Function({
  required LeanSetupConfig config,
  required void Function(String line) onLog,
});

class ProofRepository {
  ProofRepository({
    StorageService? storage,
    ProofBackend? overrideBackend,
    EnvDetector? envDetector,
    LakeBuilder? lakeBuilder,
    StorageErrorCallback? onStorageError,
  })  : _overrideBackend = overrideBackend,
        _envDetector = envDetector ?? detectLocalLeanEnv,
        _lakeBuilder = lakeBuilder ?? runLocalLakeBuild,
        _onStorageError = onStorageError {
    _storage = storage ?? createStorageService(onSaveError: _reportSaveError);
  }

  late final StorageService _storage;
  final ProofBackend? _overrideBackend;
  final EnvDetector _envDetector;
  final LakeBuilder _lakeBuilder;
  StorageErrorCallback? _onStorageError;

  ProofBackend? _activeBackend;
  int _backendGen = 0;
  LeanSetupConfig? _config;
  PacksResponse? _cachedPacks;
  Set<String> _solvedKeys = <String>{};
  Map<String, List<StepNode>> _savedProofs = <String, List<StepNode>>{};
  bool _sandboxMode = false;
  bool _recoveredFromCorruption = false;
  String? _lastConfigError;
  String? _lastSaveError;
  Future<void> _writeChain = Future<void>.value();

  LeanSetupConfig? get config => _config;
  Set<String> get solvedKeys => Set<String>.unmodifiable(_solvedKeys);
  bool get sandboxMode => _sandboxMode;
  bool get recoveredFromCorruption => _recoveredFromCorruption;
  String? get lastSaveError => _lastSaveError;

  set onStorageError(StorageErrorCallback? callback) {
    _onStorageError = callback;
  }

  void _reportSaveError(String message) {
    _lastSaveError = message;
    _onStorageError?.call(message);
  }

  List<StepNode> getSavedProof(String storageKey) =>
      List<StepNode>.unmodifiable(_savedProofs[storageKey] ?? const []);

  Future<DetectedLeanEnv> detectEnvironment({
    String? overrideElanHome,
    String? overrideProjectDir,
  }) =>
      _envDetector(
        overrideElanHome: overrideElanHome,
        overrideProjectDir: overrideProjectDir,
      );

  Future<bool> buildLocalEngine({
    required LeanSetupConfig config,
    required void Function(String line) onLog,
  }) =>
      _lakeBuilder(config: config, onLog: onLog);

  void resetBackendCircuitBreaker() {
    resetLocalBackendCircuitBreaker(_activeBackend);
  }

  Future<({LeanSetupConfig config, DetectedLeanEnv detected})>
      initialize() async {
    final loaded = await _storage.loadState();
    _recoveredFromCorruption = loaded.recoveredFromCorruption;
    final saved = loaded.data;

    final solvedRaw = saved['solvedKeys'];
    if (solvedRaw is List<dynamic>) {
      _solvedKeys = solvedRaw.map((e) => e.toString()).toSet();
    }
    _sandboxMode = saved['sandboxMode'] == true;

    _savedProofs = <String, List<StepNode>>{};
    final proofsRaw = saved['proofs'];
    if (proofsRaw is Map<String, dynamic>) {
      for (final MapEntry(:key, :value) in proofsRaw.entries) {
        if (value is List<dynamic>) {
          final parsed = <StepNode>[];
          for (final item in value) {
            final node = StepNode.fromJson(item);
            if (node != null) parsed.add(node);
          }
          if (parsed.isNotEmpty) {
            _savedProofs[key] = parsed;
            TreeOps.seedUidFromNodes(parsed);
          }
        }
      }
    }

    final detected = await detectEnvironment();
    final platformDefaultUrl = defaultRemoteUrlForPlatform();
    final savedCfg = saved['config'];

    LeanSetupConfig cfg;
    if (savedCfg is Map<String, dynamic>) {
      cfg = LeanSetupConfig.fromJson(savedCfg);
      if (!detected.supportsLocal && cfg.mode == BackendMode.local) {
        cfg = cfg.copyWith(mode: BackendMode.remote);
      }
      if (kIsWeb && !cfg.manualRemoteOverride) {
        cfg = cfg.copyWith(remoteUrl: platformDefaultUrl);
      } else if (cfg.remoteUrl.trim().isEmpty &&
          platformDefaultUrl.isNotEmpty) {
        cfg = cfg.copyWith(remoteUrl: platformDefaultUrl);
      }
      if (cfg.mode == BackendMode.local) {
        if (cfg.elanHome.isEmpty && detected.detectedElanHomes.isNotEmpty) {
          cfg = cfg.copyWith(elanHome: detected.detectedElanHomes.first);
        }
        if (cfg.leanProjectDir.isEmpty &&
            detected.detectedProjectDir.isNotEmpty) {
          cfg = cfg.copyWith(leanProjectDir: detected.detectedProjectDir);
        }
      }
    } else {
      final hasLocalRuntime =
          (detected.hasBundledSysroot && detected.engineBuilt) ||
              detected.detectedElanHomes.isNotEmpty;
      final useLocal = detected.supportsLocal &&
          hasLocalRuntime &&
          detected.detectedProjectDir.isNotEmpty;
      cfg = LeanSetupConfig(
        mode: useLocal ? BackendMode.local : BackendMode.remote,
        elanHome: detected.detectedElanHomes.isNotEmpty
            ? detected.detectedElanHomes.first
            : '',
        toolchainName: detected.detectedToolchains.isNotEmpty
            ? detected.detectedToolchains.first
            : kDefaultToolchainDir,
        leanProjectDir: detected.detectedProjectDir,
        remoteUrl: platformDefaultUrl,
      );
    }

    _config = cfg;
    _lastConfigError = null;
    try {
      final nextBackend = _createBackendForConfig(cfg);
      await _swapBackend(nextBackend);
    } catch (e) {
      _lastConfigError = 'Invalid server configuration: ${formatUserError(e)}';
      _activeBackend = null;
    }
    return (config: cfg, detected: detected);
  }

  ProofBackend _createBackendForConfig(LeanSetupConfig cfg) {
    if (_overrideBackend != null) return _overrideBackend;
    if (cfg.mode == BackendMode.local) {
      return createLocalLeanBackend(cfg);
    }
    return RemoteHttpBackend(baseUrl: cfg.remoteUrl);
  }

  Future<void> updateConfig(LeanSetupConfig next) async {
    // Validate and construct the new backend BEFORE mutating _config or
    // disposing the currently working backend.
    final nextBackend = _createBackendForConfig(next);
    final committed = await _swapBackend(nextBackend, commitConfig: next);
    if (committed) {
      await _persist();
    }
  }

  Future<bool> _swapBackend(
    ProofBackend nextBackend, {
    LeanSetupConfig? commitConfig,
  }) async {
    final gen = ++_backendGen;
    final old = _activeBackend;
    if (identical(old, nextBackend)) {
      if (commitConfig != null) {
        _config = commitConfig;
        _cachedPacks = null;
        _lastConfigError = null;
      }
      return true;
    }

    _activeBackend = null;
    if (old != null && !identical(old, _overrideBackend)) {
      try {
        await old.dispose();
      } catch (e) {
        debugPrint('[ProofScratch Repo] Previous backend dispose error: $e');
      }
    }
    if (gen != _backendGen) {
      if (!identical(nextBackend, _overrideBackend)) {
        try {
          await nextBackend.dispose();
        } catch (_) {}
      }
      return false;
    }

    if (commitConfig != null) {
      _config = commitConfig;
      _cachedPacks = null;
      _lastConfigError = null;
    }
    _activeBackend = nextBackend;
    return true;
  }

  Future<BackendHealth> checkHealth() async {
    final backend = _activeBackend;
    if (backend == null) {
      return BackendHealth(
        ok: false,
        leanVersion: _lastConfigError != null ? 'error' : 'offline',
        detail: _lastConfigError ?? 'Backend not initialized yet.',
      );
    }
    return backend.checkHealth();
  }

  Future<PacksResponse> loadPacks({bool forceRefresh = false}) async {
    if (!forceRefresh && _cachedPacks != null) return _cachedPacks!;
    final backend = _activeBackend;
    if (backend == null) throw StateError('Backend not initialized.');
    final packs = await backend.fetchPacks();
    _cachedPacks = packs;
    return packs;
  }

  Future<EvalResponse> evalTree({
    required String packId,
    required String worldId,
    required int levelId,
    required List<StepNode> steps,
  }) async {
    final backend = _activeBackend;
    if (backend == null) throw StateError('Backend not initialized.');
    return backend.evalTree(
      packId: packId,
      worldId: worldId,
      levelId: levelId,
      steps: steps,
    );
  }

  Future<void> saveProof(String storageKey, List<StepNode> steps) async {
    if (steps.isEmpty) {
      if (!_savedProofs.containsKey(storageKey)) return;
      _savedProofs.remove(storageKey);
    } else {
      _savedProofs[storageKey] = List<StepNode>.of(steps);
    }
    await _persist();
  }

  Future<void> markSolved(String storageKey) async {
    if (_solvedKeys.contains(storageKey)) return;
    _solvedKeys = {..._solvedKeys, storageKey};
    await _persist();
  }

  Future<void> saveProofAndMarkSolved(
    String storageKey,
    List<StepNode> steps, {
    required bool solved,
  }) async {
    var changed = false;
    if (steps.isEmpty) {
      if (_savedProofs.remove(storageKey) != null) changed = true;
    } else {
      _savedProofs[storageKey] = List<StepNode>.of(steps);
      changed = true;
    }
    if (solved && !_solvedKeys.contains(storageKey)) {
      _solvedKeys = {..._solvedKeys, storageKey};
      changed = true;
    }
    if (changed) {
      await _persist();
    }
  }

  Future<void> setSandboxMode(bool enabled) async {
    _sandboxMode = enabled;
    await _persist();
  }

  Future<void> resetProgress() async {
    _solvedKeys = <String>{};
    _savedProofs = <String, List<StepNode>>{};
    await _persist();
  }

  Future<void> _persist() {
    final snapshot = <String, dynamic>{
      'schemaVersion': 2,
      'solvedKeys': _solvedKeys.toList(),
      'sandboxMode': _sandboxMode,
      'proofs': {
        for (final MapEntry(:key, :value) in _savedProofs.entries)
          key: value.map((s) => s.toJson()).toList(),
      },
      if (_config != null) 'config': _config!.toJson(),
    };
    _writeChain = _writeChain.catchError((Object _) {}).then((_) async {
      try {
        await _storage.saveState(snapshot);
      } catch (e) {
        _reportSaveError(
            'Could not save progress locally: ${formatUserError(e)}');
      }
    });
    return _writeChain;
  }

  Future<void> dispose() async {
    _backendGen++;
    try {
      await cancelActiveLakeBuilds();
    } catch (e) {
      debugPrint('[ProofScratch Repo] Lake build cancellation error: $e');
    }
    try {
      await _writeChain;
    } catch (e) {
      debugPrint('[ProofScratch Repo] Pending write drain error: $e');
    }
    if (_overrideBackend == null) {
      final b = _activeBackend;
      _activeBackend = null;
      if (b != null) {
        try {
          await b.dispose();
        } catch (e) {
          debugPrint('[ProofScratch Repo] Backend dispose error: $e');
        }
      }
    }
  }
}
