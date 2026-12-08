import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../../core/app_config.dart';
import '../../../../data/repositories/proof_repository.dart';
import '../../../../data/services/local_lean_backend.dart';
import '../../../../domain/models/backend_config.dart';
import '../../../../domain/models/game_models.dart';
import '../../../../domain/models/step_node.dart';
import '../../../../domain/services/branch_arity_sync.dart';
import '../../../../domain/services/bug_report_formatter.dart';
import '../../../../domain/services/campaign_progress.dart';
import '../../../../domain/services/proof_history.dart';

enum AppScreen { loading, setup, hub, map, level }

typedef AppChromeState = ({
  bool healthOk,
  String badgeLabel,
  bool hasPacks,
});

class ProofAppViewModel extends ChangeNotifier {
  ProofAppViewModel({
    ProofRepository? repository,
    Duration remoteEvalDebounce = const Duration(milliseconds: 60),
  })  : _repo = repository ?? ProofRepository(),
        _remoteEvalDebounce = remoteEvalDebounce {
    _repo.onStorageError = _handleStorageSaveWarning;
  }

  final ProofRepository _repo;
  final Duration _remoteEvalDebounce;
  final ProofHistory _history = ProofHistory(maxEntries: 50);

  bool _disposed = false;
  bool _backendsShutDown = false;
  bool _notifiersDisposed = false;
  int _connectNonce = 0;
  int _evalNonce = 0;
  Timer? _remoteDebounceTimer;
  Completer<void>? _remoteDebounceCompleter;

  final ValueNotifier<AppScreen> _screenNotifier =
      ValueNotifier<AppScreen>(AppScreen.loading);
  final ValueNotifier<String?> _storageWarningNotifier =
      ValueNotifier<String?>(null);
  final ValueNotifier<AppChromeState> _chromeNotifier =
      ValueNotifier<AppChromeState>(
    (healthOk: false, badgeLabel: 'Setup Lean 4', hasPacks: false),
  );

  /// Fine-grained listenables allowing top-level AppBar, banner, and screen
  /// switcher widgets to skip rebuilds during frequent workspace block edits.
  ValueListenable<AppScreen> get screenListenable => _screenNotifier;
  ValueListenable<String?> get storageWarningListenable =>
      _storageWarningNotifier;
  ValueListenable<AppChromeState> get chromeListenable => _chromeNotifier;

  AppScreen _screen = AppScreen.loading;
  AppScreen get screen => _screen;

  LeanSetupConfig _config = LeanSetupConfig(
    mode: BackendMode.remote,
    elanHome: '',
    toolchainName: kDefaultToolchainDir,
    leanProjectDir: '',
    remoteUrl: defaultRemoteUrlForPlatform(),
  );
  LeanSetupConfig get config => _config;

  DetectedLeanEnv _detectedEnv = const DetectedLeanEnv(
    supportsLocal: false,
    detectedElanHomes: [],
    detectedToolchains: [],
    detectedProjectDir: '',
    engineBuilt: false,
    summary: 'Detecting Lean 4 environment...',
  );
  DetectedLeanEnv get detectedEnv => _detectedEnv;

  BackendHealth _health = const BackendHealth(
    ok: false,
    leanVersion: 'connecting',
    detail: 'Starting up...',
  );
  BackendHealth get health => _health;

  String? _storageCorruptionWarning;
  String? get storageCorruptionWarning => _storageCorruptionWarning;

  bool _isBuilding = false;
  bool get isBuilding => _isBuilding;

  final List<String> _buildLogs = <String>[];
  List<String> get buildLogs => List<String>.unmodifiable(_buildLogs);

  PacksResponse? _packsResponse;
  PacksResponse? get packsResponse => _packsResponse;

  String _activePackId = 'nng4';
  String _activeWorldId = 'tutorial';
  int? _activeLevelId;

  List<StepNode> _steps = const [];
  List<StepNode> get steps => _steps;

  String _focusedBranchKey = '';
  String get focusedBranchKey => _focusedBranchKey;

  String? _focusedStepKey;
  String? get focusedStepKey => _focusedStepKey;

  Set<String> _expandedSolvedBranches = <String>{};

  bool get canUndo => _history.canUndo;
  bool get canRedo => _history.canRedo;

  EvalResponse? _evalState;
  EvalResponse? get evalState => _evalState;

  bool _isEvaluating = false;
  bool get isEvaluating => _isEvaluating;

  String? _evalError;
  String? get evalError => _evalError;

  bool _rewriteReverse = false;
  bool get rewriteReverse => _rewriteReverse;

  String _rewriteTarget = '';
  String get rewriteTarget => _rewriteTarget;

  int _rewriteOcc = 0;
  int get rewriteOcc => _rewriteOcc;

  String? _cachedRulePackId;
  Map<String, RuleMeta> _cachedRuleMap = const {};

  Set<String> get solvedKeys => _repo.solvedKeys;
  bool get sandboxMode => _repo.sandboxMode;

  List<GamePack> get packs => _packsResponse?.packs ?? const [];

  int get totalWorlds => packs.fold(0, (s, p) => s + p.worlds.length);

  int get totalLevels => packs.fold(0, (s, p) => s + p.totalLevels);

  int get totalSolvedCount =>
      CampaignProgress.totalSolvedCount(packs, solvedKeys);

  int get totalBlockCount => TreeOps.countNodes(_steps);

  void _handleStorageSaveWarning(String message) {
    if (_disposed || _backendsShutDown) return;
    _storageCorruptionWarning = message;
    _safeNotify();
  }

  void dismissStorageWarning() {
    if (_storageCorruptionWarning == null) return;
    _storageCorruptionWarning = null;
    _safeNotify();
  }

  bool isSolvedBranchExpanded(String branchKey) =>
      _expandedSolvedBranches.contains(branchKey);

  void collapseSolvedBranch(String branchKey) {
    _expandedSolvedBranches.remove(branchKey);
    final isTargetOrDescendant = _focusedBranchKey == branchKey ||
        _focusedBranchKey.startsWith('$branchKey.');
    if (isTargetOrDescendant) {
      String nextFocus = '';
      final eval = _evalState;
      if (eval != null) {
        final dotB = branchKey.lastIndexOf('.b');
        final siblingPrefix =
            dotB >= 0 ? '${branchKey.substring(0, dotB)}.b' : '';
        String? openSibling;
        if (siblingPrefix.isNotEmpty) {
          for (final b in eval.branches.values) {
            if (b.branchKey != branchKey &&
                !b.branchKey.startsWith('$branchKey.') &&
                b.branchKey.startsWith(siblingPrefix) &&
                !b.solved) {
              openSibling = b.branchKey;
              break;
            }
          }
        }
        if (openSibling != null) {
          nextFocus = openSibling;
        } else {
          for (final b in eval.branches.values) {
            if (b.branchKey.isNotEmpty &&
                b.branchKey != branchKey &&
                !b.branchKey.startsWith('$branchKey.') &&
                !b.solved) {
              nextFocus = b.branchKey;
              break;
            }
          }
        }
      }
      _focusedBranchKey = nextFocus;
      if (_focusedStepKey != null &&
          (_focusedStepKey!.startsWith('$branchKey.') ||
              _focusedStepKey == branchKey)) {
        _focusedStepKey = null;
      }
      _rewriteTarget = '';
    }
    _safeNotify();
  }

  void toggleSolvedBranch(String branchKey) {
    final isCurrentlyExpanded = _focusedBranchKey == branchKey ||
        _expandedSolvedBranches.contains(branchKey);
    if (isCurrentlyExpanded) {
      collapseSolvedBranch(branchKey);
    } else {
      _expandedSolvedBranches.add(branchKey);
      _safeNotify();
    }
  }

  void toggleSolvedBranchExpanded(String branchKey) =>
      toggleSolvedBranch(branchKey);

  GamePack? get activePack {
    if (packs.isEmpty) return null;
    for (final p in packs) {
      if (p.id == _activePackId) return p;
    }
    return packs.first;
  }

  WorldMeta? get activeWorld {
    final pack = activePack;
    if (pack == null || pack.worlds.isEmpty) return null;
    for (final w in pack.worlds) {
      if (w.id == _activeWorldId) return w;
    }
    return pack.worlds.first;
  }

  LevelMeta? get activeLevel {
    final world = activeWorld;
    final id = _activeLevelId;
    if (world == null || world.levels.isEmpty || id == null) return null;
    for (final lv in world.levels) {
      if (lv.id == id) return lv;
    }
    return world.levels.first;
  }

  bool get isLastLevelInWorld {
    final world = activeWorld;
    final lv = activeLevel;
    if (world == null || lv == null || world.levels.isEmpty) return false;
    final idx = world.levels.indexWhere((x) => x.id == lv.id);
    return idx >= 0 && idx == world.levels.length - 1;
  }

  String? previousLevelLabel(WorldMeta world, int levelId) {
    final prev = CampaignProgress.previousLevel(world, levelId);
    if (prev == null) return null;
    return prev.slug.isNotEmpty ? prev.slug : 'L${prev.id}';
  }

  /// Returns the snapshot immediately before [stepKey]: the previous step's
  /// snapshot in the same branch, the branch's entry snapshot for step 0 of a
  /// child branch, or the level's initial snapshot for root step 0.
  StepSnap? snapshotBeforeStep(String stepKey) {
    final parsed = TreeOps.splitStepKey(stepKey);
    if (parsed == null) return null;

    if (parsed.index > 0) {
      for (var i = parsed.index - 1; i >= 0; i--) {
        final prevKey = TreeOps.joinStepKey(parsed.branchKey, i);
        final snap = _evalState?.stepSnapshots[prevKey];
        if (snap != null) return snap;
      }
    }

    if (parsed.branchKey.isNotEmpty) {
      final branch = _evalState?.branches[parsed.branchKey];
      if (branch == null) return null;
      return StepSnap(
        stepKey: parsed.branchKey,
        stepIndex: -1,
        leanLine: branch.label,
        childBranchKeys: const [],
        state: branch.initial,
      );
    }

    final initial = _evalState?.initial ?? activeLevel?.initial;
    if (initial == null) return null;
    return StepSnap(
      stepKey: '',
      stepIndex: -1,
      leanLine: '',
      childBranchKeys: const [],
      state: initial,
    );
  }

  Map<String, RuleMeta> get ruleMap {
    final pack = activePack;
    if (pack == null) return const {};
    if (_cachedRulePackId != pack.id) {
      _cachedRulePackId = pack.id;
      _cachedRuleMap = {for (final r in pack.rules) r.id: r};
    }
    return _cachedRuleMap;
  }

  BranchState? get focusedBranch {
    final eval = _evalState;
    if (eval == null) return null;
    return eval.branches[_focusedBranchKey] ?? eval.branches[''];
  }

  StepSnap? get inspectedStepSnap {
    final sk = _focusedStepKey;
    if (sk == null) return null;
    return _evalState?.stepSnapshots[sk];
  }

  StateSnapshot get activeSnapshot {
    final snap = inspectedStepSnap;
    if (snap != null) return snap.state;
    final fb = focusedBranch;
    if (fb != null) return fb.current;
    return activeLevel?.initial ?? StateSnapshot.empty;
  }

  String get connectionBadgeLabel {
    if (!_health.ok) return 'Setup Lean 4';
    if (_config.mode == BackendMode.local) {
      return 'Local Lean ${_health.leanVersion}';
    }
    return 'Lean ${_health.leanVersion}';
  }

  void _cancelRemoteDebounce() {
    _remoteDebounceTimer?.cancel();
    _remoteDebounceTimer = null;
    final pending = _remoteDebounceCompleter;
    _remoteDebounceCompleter = null;
    if (pending != null && !pending.isCompleted) {
      pending.complete();
    }
  }

  void _cancelPendingEval() {
    _cancelRemoteDebounce();
    _evalNonce++;
    _isEvaluating = false;
  }

  void _safeNotify() {
    if (_disposed || _backendsShutDown) return;
    _screenNotifier.value = _screen;
    _storageWarningNotifier.value = _storageCorruptionWarning;
    _chromeNotifier.value = (
      healthOk: _health.ok,
      badgeLabel: connectionBadgeLabel,
      hasPacks: _packsResponse != null,
    );
    notifyListeners();
  }

  Future<void> initialize() async {
    final nonce = ++_connectNonce;
    _screen = AppScreen.loading;
    _safeNotify();

    final init = await _repo.initialize();
    if (_disposed || _backendsShutDown || nonce != _connectNonce) return;
    _config = init.config;
    _detectedEnv = init.detected;
    if (_repo.recoveredFromCorruption) {
      _storageCorruptionWarning =
          'Your previous saved progress file could not be read and was backed up (.bak).';
    }

    final h = await _repo.checkHealth();
    if (_disposed || _backendsShutDown || nonce != _connectNonce) return;
    _health = h;

    if (h.ok) {
      try {
        _packsResponse = await _repo.loadPacks();
        if (_disposed || _backendsShutDown || nonce != _connectNonce) return;
        _cachedRulePackId = null;
        _screen = AppScreen.hub;
      } catch (e) {
        if (_disposed || _backendsShutDown || nonce != _connectNonce) return;
        _health = BackendHealth(
          ok: false,
          leanVersion: 'error',
          detail: 'Connected, but loading packs failed: ${formatUserError(e)}',
        );
        _screen = AppScreen.setup;
      }
    } else {
      _screen = AppScreen.setup;
    }
    _safeNotify();
  }

  Future<void> refreshEnvironmentDetection({
    String? overrideElanHome,
    String? overrideProjectDir,
  }) async {
    final det = await _repo.detectEnvironment(
      overrideElanHome: overrideElanHome,
      overrideProjectDir: overrideProjectDir,
    );
    if (_disposed || _backendsShutDown) return;
    _detectedEnv = det;
    _safeNotify();
  }

  Future<bool> applyConfigAndConnect(LeanSetupConfig next) async {
    final nonce = ++_connectNonce;
    _cancelPendingEval();
    _config = next;
    _health = const BackendHealth(
      ok: false,
      leanVersion: 'connecting',
      detail: 'Connecting to Lean 4 engine...',
    );
    _safeNotify();

    try {
      await _repo.updateConfig(next);
    } catch (e) {
      if (_disposed || _backendsShutDown || nonce != _connectNonce) {
        return false;
      }
      _health = BackendHealth(
        ok: false,
        leanVersion: 'error',
        detail: 'Invalid configuration: ${formatUserError(e)}',
      );
      _safeNotify();
      return false;
    }
    if (_disposed || _backendsShutDown || nonce != _connectNonce) return false;

    final h = await _repo.checkHealth();
    if (_disposed || _backendsShutDown || nonce != _connectNonce) return false;
    _health = h;
    if (!h.ok) {
      _safeNotify();
      return false;
    }

    try {
      _packsResponse = await _repo.loadPacks(forceRefresh: true);
      if (_disposed || _backendsShutDown || nonce != _connectNonce) {
        return false;
      }
      _cachedRulePackId = null;
      _activeLevelId = null;
      _screen = AppScreen.hub;
      _safeNotify();
      return true;
    } catch (e) {
      if (_disposed || _backendsShutDown || nonce != _connectNonce) {
        return false;
      }
      _health = BackendHealth(
        ok: false,
        leanVersion: 'error',
        detail: 'Connected, but loading packs failed: ${formatUserError(e)}',
      );
      _safeNotify();
      return false;
    }
  }

  Future<bool> buildLocalEngine(LeanSetupConfig cfg) async {
    if (_isBuilding) return false;
    _isBuilding = true;
    _buildLogs
      ..clear()
      ..add('Starting lake build...');
    _safeNotify();

    final ok = await _repo.buildLocalEngine(
      config: cfg,
      onLog: (line) {
        if (_disposed || _backendsShutDown) return;
        _buildLogs.add(line);
        if (_buildLogs.length > 200) _buildLogs.removeAt(0);
        _safeNotify();
      },
    );
    if (_disposed || _backendsShutDown) return false;

    _isBuilding = false;
    await refreshEnvironmentDetection(
      overrideElanHome: cfg.elanHome,
      overrideProjectDir: cfg.leanProjectDir,
    );
    if (_disposed || _backendsShutDown) return false;
    _safeNotify();
    return ok;
  }

  void openSetup() {
    _cancelPendingEval();
    _screen = AppScreen.setup;
    _safeNotify();
  }

  void openHub() {
    _cancelPendingEval();
    if (_repo.config != null) {
      _config = _repo.config!;
    }
    _activeLevelId = null;
    _screen = _packsResponse == null ? AppScreen.setup : AppScreen.hub;
    _safeNotify();
  }

  void openPack(String packId) {
    _cancelPendingEval();
    _activePackId = packId;
    final pack = activePack;
    if (pack != null && pack.worlds.isNotEmpty) {
      _activeWorldId = pack.worlds.first.id;
    } else {
      _activeWorldId = '';
    }
    _activeLevelId = null;
    _steps = const [];
    _evalState = null;
    _evalError = null;
    _focusedBranchKey = '';
    _focusedStepKey = null;
    _expandedSolvedBranches.clear();
    _history.clear();
    _screen = AppScreen.map;
    _safeNotify();
  }

  void openWorldMap() {
    _cancelPendingEval();
    _activeLevelId = null;
    _screen = AppScreen.map;
    _safeNotify();
  }

  bool isWorldUnlocked(GamePack pack, WorldMeta world) =>
      CampaignProgress.isWorldUnlocked(
        pack,
        world,
        solvedKeys: solvedKeys,
        sandboxMode: sandboxMode,
      );

  bool isLevelUnlocked(WorldMeta world, int levelId) =>
      CampaignProgress.isLevelUnlocked(
        world,
        levelId,
        solvedKeys: solvedKeys,
        sandboxMode: sandboxMode,
      );

  int solvedInPack(GamePack pack) =>
      CampaignProgress.solvedInPack(pack, solvedKeys);

  int solvedInWorld(WorldMeta world) =>
      CampaignProgress.solvedInWorld(world, solvedKeys);

  Future<void> openLevel({
    required String packId,
    required String worldId,
    required int levelId,
  }) async {
    _cancelRemoteDebounce();
    _activePackId = packId;
    _activeWorldId = worldId;
    _activeLevelId = levelId;
    final lv = activeLevel;
    final restored =
        lv != null ? _repo.getSavedProof(lv.storageKey) : const <StepNode>[];

    _steps = restored;
    _focusedBranchKey = '';
    _focusedStepKey = null;
    _expandedSolvedBranches.clear();
    _history.clear();
    _evalError = null;
    _rewriteReverse = false;
    _rewriteTarget = '';
    _rewriteOcc = 0;
    _screen = AppScreen.level;

    if (lv != null && restored.isEmpty) {
      _evalNonce++;
      _isEvaluating = false;
      _evalState = EvalResponse.initialFromLevel(lv);
      _safeNotify();
      return;
    }

    _evalState = lv != null ? EvalResponse.initialFromLevel(lv) : null;
    _safeNotify();
    await _evaluateCurrentTree(immediate: true);
  }

  Future<void> openNextLevel() async {
    final pack = activePack;
    final world = activeWorld;
    final lv = activeLevel;
    if (pack == null || world == null || lv == null) return;
    final idx = world.levels.indexWhere((x) => x.id == lv.id);
    if (idx >= 0 && idx + 1 < world.levels.length) {
      await openLevel(
        packId: pack.id,
        worldId: world.id,
        levelId: world.levels[idx + 1].id,
      );
    } else {
      openWorldMap();
    }
  }

  void setRewriteReverse(bool value) {
    _rewriteReverse = value;
    _safeNotify();
  }

  void setRewriteTarget(String value) {
    _rewriteTarget = value;
    _safeNotify();
  }

  void setRewriteOcc(int value) {
    _rewriteOcc = value.clamp(0, 64);
    _safeNotify();
  }

  Future<void> toggleSandboxMode(bool enabled) async {
    await _repo.setSandboxMode(enabled);
    _safeNotify();
  }

  Future<void> resetProgress() async {
    _cancelPendingEval();
    await _repo.resetProgress();
    if (_disposed || _backendsShutDown) return;

    _steps = const [];
    _focusedBranchKey = '';
    _focusedStepKey = null;
    _expandedSolvedBranches.clear();
    _history.clear();
    _evalError = null;
    _rewriteReverse = false;
    _rewriteTarget = '';
    _rewriteOcc = 0;

    if (_screen == AppScreen.level) {
      final pack = activePack;
      final world = activeWorld;
      final lv = activeLevel;
      if (pack != null && world != null && lv != null) {
        final stillUnlocked =
            isWorldUnlocked(pack, world) && isLevelUnlocked(world, lv.id);
        if (stillUnlocked) {
          _evalState = EvalResponse.initialFromLevel(lv);
        } else {
          _evalState = null;
          _activeLevelId = null;
          _screen = AppScreen.map;
        }
      } else {
        _evalState = null;
      }
    }
    _safeNotify();
  }

  void focusBranch(String branchKey) {
    _focusedBranchKey = branchKey;
    _focusedStepKey = null;
    _rewriteTarget = '';
    _safeNotify();
  }

  void selectStep(String? stepKey) {
    if (_focusedStepKey == stepKey) {
      _focusedStepKey = null;
    } else {
      _focusedStepKey = stepKey;
      if (stepKey != null) {
        final parsed = TreeOps.splitStepKey(stepKey);
        if (parsed != null && _focusedBranchKey != parsed.branchKey) {
          _focusedBranchKey = parsed.branchKey;
          _rewriteTarget = '';
        }
      }
    }
    _safeNotify();
  }

  void _pushUndoSnapshot() {
    _history.record(
      ProofHistoryEntry(
        steps: _steps,
        focusedBranchKey: _focusedBranchKey,
        focusedStepKey: _focusedStepKey,
        expandedSolvedBranches:
            Set<String>.unmodifiable(_expandedSolvedBranches),
      ),
    );
  }

  Future<void> appendBlock(StepNode node) async {
    _pushUndoSnapshot();
    final parentBranch = _focusedBranchKey;
    String newStepKey;

    final selected =
        _focusedStepKey != null ? TreeOps.splitStepKey(_focusedStepKey!) : null;
    if (selected != null && selected.branchKey == parentBranch) {
      final insertIdx = selected.index + 1;
      _steps = TreeOps.insertStepAt(_steps, parentBranch, insertIdx, node);
      _expandedSolvedBranches = TreeOps.rewriteExpandedAfterMutation(
        _expandedSolvedBranches,
        parentBranch,
        insertedAt: insertIdx,
      );
      newStepKey = TreeOps.joinStepKey(parentBranch, insertIdx);
    } else {
      final currentBranchSteps =
          TreeOps.getBranchSteps(_steps, parentBranch) ?? const [];
      newStepKey = TreeOps.joinStepKey(parentBranch, currentBranchSteps.length);
      _steps = TreeOps.appendStepAtBranch(_steps, parentBranch, node);
    }

    _focusedStepKey = null;
    final isAlwaysBranching =
        node.kind == 'induction' || node.kind == 'constructor';
    final isDynamicCases = node.kind == 'cases';
    if (isAlwaysBranching) {
      _focusedBranchKey = TreeOps.joinBranchKey(newStepKey, 0);
    } else if (isDynamicCases) {
      _focusedBranchKey = parentBranch;
    }
    _rewriteTarget = '';
    _rewriteOcc = 0;
    _safeNotify();

    await _evaluateCurrentTree(
      autoAdvanceSolvedBranch: !isAlwaysBranching,
      fallbackBranchIfMissing: parentBranch,
      autoEnterBranchesForStepKey: isDynamicCases ? newStepKey : null,
    );
  }

  Future<void> updateBlock(
    String stepKey,
    StepNode Function(StepNode) updater,
  ) async {
    final parsed = TreeOps.splitStepKey(stepKey);
    if (parsed == null) return;
    final list = TreeOps.getBranchSteps(_steps, parsed.branchKey);
    if (list == null || parsed.index >= list.length) return;

    _pushUndoSnapshot();
    _steps = TreeOps.updateStepByKey(_steps, stepKey, updater);
    _safeNotify();
    await _evaluateCurrentTree();
  }

  Future<void> insertBlockAt(
    String branchKey,
    int index,
    StepNode node,
  ) async {
    final currentBranchSteps = TreeOps.getBranchSteps(_steps, branchKey);
    if (currentBranchSteps == null) return;
    final insertIdx = index.clamp(0, currentBranchSteps.length);

    _pushUndoSnapshot();
    _steps = TreeOps.insertStepAt(_steps, branchKey, insertIdx, node);
    _expandedSolvedBranches = TreeOps.rewriteExpandedAfterMutation(
      _expandedSolvedBranches,
      branchKey,
      insertedAt: insertIdx,
    );
    final newStepKey = TreeOps.joinStepKey(branchKey, insertIdx);
    _focusedStepKey = null;

    final isAlwaysBranching =
        node.kind == 'induction' || node.kind == 'constructor';
    final isDynamicCases = node.kind == 'cases';
    if (isAlwaysBranching) {
      _focusedBranchKey = TreeOps.joinBranchKey(newStepKey, 0);
    } else {
      _focusedBranchKey = branchKey;
    }
    _rewriteTarget = '';
    _rewriteOcc = 0;
    _safeNotify();

    await _evaluateCurrentTree(
      autoAdvanceSolvedBranch: !isAlwaysBranching,
      fallbackBranchIfMissing: branchKey,
      autoEnterBranchesForStepKey: isDynamicCases ? newStepKey : null,
    );
  }

  Future<void> reorderBlockTo(
    String sourceStepKey,
    String targetBranchKey,
    int targetIndex,
  ) async {
    final parsed = TreeOps.splitStepKey(sourceStepKey);
    if (parsed == null) return;
    if (targetBranchKey == sourceStepKey ||
        targetBranchKey.startsWith('$sourceStepKey.b')) {
      return;
    }
    final sourceList = TreeOps.getBranchSteps(_steps, parsed.branchKey);
    if (sourceList == null || parsed.index >= sourceList.length) return;

    if (parsed.branchKey == targetBranchKey) {
      var destIdx = targetIndex.clamp(0, sourceList.length);
      if (destIdx > parsed.index) destIdx -= 1;
      destIdx = destIdx.clamp(0, sourceList.length - 1);
      if (destIdx == parsed.index) return;

      _pushUndoSnapshot();
      _steps =
          TreeOps.moveStep(_steps, parsed.branchKey, parsed.index, destIdx);
      _expandedSolvedBranches = TreeOps.rewriteExpandedAfterMutation(
        _expandedSolvedBranches,
        parsed.branchKey,
        movedFrom: parsed.index,
        movedTo: destIdx,
      );
      _focusedStepKey = null;
      _focusedBranchKey = parsed.branchKey;
      final nextSelected = TreeOps.joinStepKey(parsed.branchKey, destIdx);
      _safeNotify();
      await _evaluateCurrentTree(selectStepAfterEval: nextSelected);
      return;
    }

    final movedNode = sourceList[parsed.index];
    final adjustedTargetBranch =
        TreeOps.rewriteFocusAfterRemove(targetBranchKey, sourceStepKey);
    final withoutSource = TreeOps.removeStepByKey(_steps, sourceStepKey);
    final destList =
        TreeOps.getBranchSteps(withoutSource, adjustedTargetBranch);
    if (destList == null) return;
    final clampedIdx = targetIndex.clamp(0, destList.length);

    _pushUndoSnapshot();
    _steps = TreeOps.insertStepAt(
      withoutSource,
      adjustedTargetBranch,
      clampedIdx,
      movedNode,
    );
    _expandedSolvedBranches = TreeOps.rewriteExpandedAfterMutation(
      TreeOps.rewriteExpandedAfterMutation(
        _expandedSolvedBranches,
        parsed.branchKey,
        removedAt: parsed.index,
      ),
      adjustedTargetBranch,
      insertedAt: clampedIdx,
    );
    _focusedStepKey = null;
    _focusedBranchKey = adjustedTargetBranch;
    _rewriteTarget = '';
    _safeNotify();
    await _evaluateCurrentTree(fallbackBranchIfMissing: adjustedTargetBranch);
  }

  Future<void> moveBlock(String stepKey, int delta) async {
    final parsed = TreeOps.splitStepKey(stepKey);
    if (parsed == null) return;
    final list = TreeOps.getBranchSteps(_steps, parsed.branchKey);
    if (list == null) return;
    final toIdx = parsed.index + delta;
    if (toIdx < 0 || toIdx >= list.length) return;

    _pushUndoSnapshot();
    _steps = TreeOps.moveStep(_steps, parsed.branchKey, parsed.index, toIdx);
    _expandedSolvedBranches = TreeOps.rewriteExpandedAfterMutation(
      _expandedSolvedBranches,
      parsed.branchKey,
      movedFrom: parsed.index,
      movedTo: toIdx,
    );
    _focusedStepKey = null;
    final nextSelected = TreeOps.joinStepKey(parsed.branchKey, toIdx);
    _safeNotify();
    await _evaluateCurrentTree(selectStepAfterEval: nextSelected);
  }

  Future<void> removeBlock(String stepKey) async {
    final parsed = TreeOps.splitStepKey(stepKey);
    if (parsed == null) return;
    final list = TreeOps.getBranchSteps(_steps, parsed.branchKey);
    if (list == null || parsed.index >= list.length) return;

    _pushUndoSnapshot();
    _steps = TreeOps.removeStepByKey(_steps, stepKey);
    _focusedBranchKey =
        TreeOps.rewriteFocusAfterRemove(_focusedBranchKey, stepKey);
    _focusedStepKey =
        TreeOps.rewriteStepKeyAfterRemove(_focusedStepKey, stepKey);
    _expandedSolvedBranches = TreeOps.rewriteExpandedAfterMutation(
      _expandedSolvedBranches,
      parsed.branchKey,
      removedAt: parsed.index,
    );
    _rewriteTarget = '';
    _safeNotify();
    await _evaluateCurrentTree(fallbackBranchIfMissing: _focusedBranchKey);
  }

  Future<void> undoLast() async {
    final prev = _history.undo(
      ProofHistoryEntry(
        steps: _steps,
        focusedBranchKey: _focusedBranchKey,
        focusedStepKey: _focusedStepKey,
        expandedSolvedBranches:
            Set<String>.unmodifiable(_expandedSolvedBranches),
      ),
    );
    if (prev == null) return;
    _steps = prev.steps;
    _focusedBranchKey = prev.focusedBranchKey;
    _focusedStepKey = null;
    _expandedSolvedBranches = Set<String>.of(prev.expandedSolvedBranches);
    _rewriteTarget = '';
    _safeNotify();
    await _evaluateCurrentTree(
      fallbackBranchIfMissing: _focusedBranchKey,
      selectStepAfterEval: prev.focusedStepKey,
    );
  }

  Future<void> redo() async {
    final next = _history.redo(
      ProofHistoryEntry(
        steps: _steps,
        focusedBranchKey: _focusedBranchKey,
        focusedStepKey: _focusedStepKey,
        expandedSolvedBranches:
            Set<String>.unmodifiable(_expandedSolvedBranches),
      ),
    );
    if (next == null) return;
    _steps = next.steps;
    _focusedBranchKey = next.focusedBranchKey;
    _focusedStepKey = null;
    _expandedSolvedBranches = Set<String>.of(next.expandedSolvedBranches);
    _rewriteTarget = '';
    _safeNotify();
    await _evaluateCurrentTree(
      fallbackBranchIfMissing: _focusedBranchKey,
      selectStepAfterEval: next.focusedStepKey,
    );
  }

  Future<void> retryLevel() async {
    if (_steps.isEmpty) return;
    _cancelRemoteDebounce();
    _pushUndoSnapshot();
    _steps = const [];
    _focusedBranchKey = '';
    _focusedStepKey = null;
    _expandedSolvedBranches.clear();
    _evalError = null;
    _rewriteTarget = '';
    _rewriteOcc = 0;
    final lv = activeLevel;
    if (lv != null) {
      unawaited(_repo.saveProof(lv.storageKey, const []));
      _evalNonce++;
      _isEvaluating = false;
      _evalState = EvalResponse.initialFromLevel(lv);
      _safeNotify();
      return;
    }
    _safeNotify();
    await _evaluateCurrentTree(immediate: true);
  }

  Future<void> retryLastEvaluation() {
    _repo.resetBackendCircuitBreaker();
    return _evaluateCurrentTree(immediate: true);
  }

  Future<void> _evaluateCurrentTree({
    bool autoAdvanceSolvedBranch = false,
    String? fallbackBranchIfMissing,
    String? autoEnterBranchesForStepKey,
    String? selectStepAfterEval,
    bool immediate = false,
  }) async {
    final lv = activeLevel;
    if (lv == null) return;

    _cancelRemoteDebounce();

    if (_steps.isEmpty) {
      unawaited(_repo.saveProof(lv.storageKey, const []));
      _evalNonce++;
      _isEvaluating = false;
      _evalError = null;
      _evalState = EvalResponse.initialFromLevel(lv);
      _focusedBranchKey = '';
      _safeNotify();
      return;
    }

    final nonce = ++_evalNonce;
    _isEvaluating = true;
    _evalError = null;
    _safeNotify();

    if (!immediate &&
        _config.mode == BackendMode.remote &&
        _remoteEvalDebounce > Duration.zero) {
      final wait = Completer<void>();
      _remoteDebounceCompleter = wait;
      _remoteDebounceTimer = Timer(_remoteEvalDebounce, () {
        if (identical(_remoteDebounceCompleter, wait)) {
          _remoteDebounceCompleter = null;
          _remoteDebounceTimer = null;
        }
        if (!wait.isCompleted) wait.complete();
      });
      await wait.future;
      if (_disposed || _backendsShutDown || nonce != _evalNonce) return;
    }

    try {
      final res = await _repo.evalTree(
        packId: lv.packId,
        worldId: lv.worldId,
        levelId: lv.id,
        steps: _steps,
      );
      if (_disposed || _backendsShutDown || nonce != _evalNonce) return;

      _evalState = res;
      _isEvaluating = false;
      _steps = BranchAritySync.sync(_steps, res);

      if (selectStepAfterEval != null &&
          res.stepSnapshots.containsKey(selectStepAfterEval)) {
        _focusedStepKey = selectStepAfterEval;
      }

      if (autoEnterBranchesForStepKey != null) {
        final snap = res.stepSnapshots[autoEnterBranchesForStepKey];
        if (snap != null && snap.childBranchKeys.length >= 2) {
          _focusedBranchKey = snap.childBranchKeys.first;
        }
      }

      if (!res.branches.containsKey(_focusedBranchKey)) {
        if (fallbackBranchIfMissing != null &&
            res.branches.containsKey(fallbackBranchIfMissing)) {
          _focusedBranchKey = fallbackBranchIfMissing;
        } else {
          _focusedBranchKey = TreeOps.findFirstUnsolvedBranch(res) ?? '';
        }
      } else if (autoAdvanceSolvedBranch) {
        final cur = res.branches[_focusedBranchKey];
        if (cur != null && cur.solved) {
          final nextUnsolved = TreeOps.findFirstUnsolvedBranch(res);
          if (nextUnsolved != null) {
            _focusedBranchKey = nextUnsolved;
          }
        }
      }

      if (_rewriteTarget.isNotEmpty) {
        final exists =
            activeSnapshot.assumptions.any((a) => a.name == _rewriteTarget);
        if (!exists) _rewriteTarget = '';
      }

      final isSolved = res.solved && res.kernelVerified && res.sorryCount == 0;
      final persistFuture = _repo.saveProofAndMarkSolved(
        lv.storageKey,
        _steps,
        solved: isSolved,
      );
      _safeNotify();
      await persistFuture;
    } catch (e) {
      if (_disposed ||
          _backendsShutDown ||
          nonce != _evalNonce ||
          e is SupersededEvalException) {
        return;
      }
      unawaited(_repo.saveProof(lv.storageKey, _steps));
      _isEvaluating = false;
      _evalError = formatUserError(e);
      _safeNotify();
    }
  }

  List<({String branchKey, String label})> get focusBreadcrumb {
    final eval = _evalState;
    if (_focusedBranchKey.isEmpty || eval == null) {
      return const [(branchKey: '', label: 'Main Goal')];
    }
    final trail = <({String branchKey, String label})>[];
    var cur = _focusedBranchKey;
    while (cur.isNotEmpty) {
      final br = eval.branches[cur];
      trail.add((branchKey: cur, label: br?.label ?? cur));
      cur = TreeOps.parentBranchOf(cur);
    }
    trail.add((branchKey: '', label: 'Main Goal'));
    return trail.reversed.toList();
  }

  String generateLeanFileText() => BugReportFormatter.formatLeanFile(
        pack: activePack,
        level: activeLevel,
        evalState: _evalState,
      );

  String generateBugReportMarkdown() => BugReportFormatter.formatMarkdown(
        pack: activePack,
        world: activeWorld,
        level: activeLevel,
        evalState: _evalState,
        steps: _steps,
        backendMode: _config.mode,
        leanVersion: _health.leanVersion,
        platformLabel: kIsWeb ? 'Web' : defaultTargetPlatform.name,
        evalError: _evalError,
      );

  void _disposeScopedNotifiers() {
    if (_notifiersDisposed) return;
    _notifiersDisposed = true;
    _screenNotifier.dispose();
    _storageWarningNotifier.dispose();
    _chromeNotifier.dispose();
  }

  /// Shuts down timers, cancels pending work, flushes storage writes, and stops
  /// backend processes without disposing Flutter [ValueNotifier]s while widgets
  /// may still be mounted (e.g. during `AppLifecycleListener.onExitRequested`).
  Future<void> shutdownBackends() async {
    if (_backendsShutDown) return;
    _backendsShutDown = true;
    _cancelPendingEval();
    _connectNonce++;
    await _repo.dispose();
  }

  /// Clean async shutdown awaiting storage writes and local Lean process
  /// termination safely before widget tree teardown.
  Future<void> disposeAsync() => shutdownBackends();

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _cancelPendingEval();
    _connectNonce++;
    if (!_backendsShutDown) {
      _backendsShutDown = true;
      unawaited(_repo.dispose());
    }
    _disposeScopedNotifiers();
    super.dispose();
  }
}
