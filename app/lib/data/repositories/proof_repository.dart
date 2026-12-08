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
  })  : _storage = storage ?? createStorageService(),
        _overrideBackend = overrideBackend,
        _envDetector = envDetector ?? detectLocalLeanEnv,
        _lakeBuilder = lakeBuilder ?? runLocalLakeBuild;

  final StorageService _storage;
  final ProofBackend? _overrideBackend;
  final EnvDetector _envDetector;
  final LakeBuilder _lakeBuilder;

  ProofBackend? _activeBackend;
  int _backendGen = 0;
  LeanSetupConfig? _config;
  PacksResponse? _cachedPacks;
  Set<String> _solvedKeys = <String>{};
  Map<String, List<StepNode>> _savedProofs = <String, List<StepNode>>{};
  bool _sandboxMode = false;
  bool _recoveredFromCorruption = false;
  String? _lastConfigError;
  Future<void> _writeChain = Future<void>.value();

  LeanSetupConfig? get config => _config;
  PacksResponse? get cachedPacks => _cachedPacks;
  Set<String> get solvedKeys => Set<String>.unmodifiable(_solvedKeys);
  bool get sandboxMode => _sandboxMode;
  bool get recoveredFromCorruption => _recoveredFromCorruption;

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
          if (parsed.isNotEmpty) _savedProofs[key] = parsed;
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
      await _rebuildBackend(cfg);
    } catch (e) {
      // Never brick startup on a malformed persisted or ?server= URL; land cleanly in Setup.
      _lastConfigError = 'Invalid server configuration: $e';
      _activeBackend = null;
    }
    return (config: cfg, detected: detected);
  }

  Future<void> updateConfig(LeanSetupConfig next) async {
    _config = next;
    _cachedPacks = null;
    _lastConfigError = null;
    await _rebuildBackend(next);
    await _persist();
  }

  Future<void> _rebuildBackend(LeanSetupConfig cfg) async {
    final gen = ++_backendGen;
    if (_overrideBackend != null) {
      _activeBackend = _overrideBackend;
      return;
    }
    final old = _activeBackend;
    _activeBackend = null;
    if (old != null) {
      await old.dispose();
    }
    if (gen != _backendGen) return;

    final ProofBackend nextBackend;
    if (cfg.mode == BackendMode.local) {
      nextBackend = createLocalLeanBackend(cfg);
    } else {
      nextBackend = RemoteHttpBackend(baseUrl: cfg.remoteUrl);
    }
    if (gen != _backendGen) {
      await nextBackend.dispose();
      return;
    }
    _activeBackend = nextBackend;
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

  Future<void> setSandboxMode(bool enabled) async {
    _sandboxMode = enabled;
    await _persist();
  }

  Future<void> resetProgress() async {
    _solvedKeys = <String>{};
    _savedProofs = <String, List<StepNode>>{};
    await _persist();
  }

  /// Serializes all disk/storage writes through a FIFO async chain so rapid edits
  /// never interleave or truncate `state.json`.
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
    _writeChain = _writeChain
        .catchError((Object _) {})
        .then((_) => _storage.saveState(snapshot));
    return _writeChain;
  }

  Future<void> dispose() async {
    await _writeChain;
    if (_overrideBackend == null) {
      final b = _activeBackend;
      _activeBackend = null;
      await b?.dispose();
    }
  }
}
