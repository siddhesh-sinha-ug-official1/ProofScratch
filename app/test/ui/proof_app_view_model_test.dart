import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:proofscratch_app/data/repositories/proof_repository.dart';
import 'package:proofscratch_app/data/services/proof_backend.dart';
import 'package:proofscratch_app/data/services/storage_service.dart';
import 'package:proofscratch_app/domain/models/backend_config.dart';
import 'package:proofscratch_app/domain/models/game_models.dart';
import 'package:proofscratch_app/domain/models/step_node.dart';
import 'package:proofscratch_app/domain/services/bug_report_formatter.dart';
import 'package:proofscratch_app/domain/services/campaign_progress.dart';
import 'package:proofscratch_app/domain/services/proof_history.dart';
import 'package:proofscratch_app/ui/features/workspace/view_models/proof_app_view_model.dart';

class _InMemStorage implements StorageService {
  _InMemStorage({this.corrupt = false});

  final bool corrupt;
  Map<String, dynamic> data = <String, dynamic>{};

  @override
  Future<StorageLoadResult> loadState() async => StorageLoadResult(
        Map<String, dynamic>.from(data),
        recoveredFromCorruption: corrupt,
      );

  @override
  Future<void> saveState(Map<String, dynamic> state) async {
    data = Map<String, dynamic>.from(state);
  }
}

class _ControllableBackend implements ProofBackend {
  final List<({List<StepNode> steps, Completer<EvalResponse> completer})>
      pending = [];
  bool disposed = false;

  @override
  Future<BackendHealth> checkHealth() async => const BackendHealth(
        ok: true,
        leanVersion: '4.33.1',
        detail: 'ok',
      );

  @override
  Future<PacksResponse> fetchPacks() async => const PacksResponse(
        leanVersion: '4.33.1',
        packs: [
          GamePack(
            id: 'nng4',
            title: 'NNG4',
            subtitle: 'Peano',
            openNamespaces: ['NNG'],
            operators: ['+'],
            rules: [],
            worlds: [
              WorldMeta(
                id: 'tutorial',
                title: 'Tutorial',
                shortTitle: 'Tutorial',
                description: 'Basics',
                icon: '🧭',
                tier: 0,
                requires: [],
                levels: [
                  LevelMeta(
                    packId: 'nng4',
                    worldId: 'tutorial',
                    id: 1,
                    slug: 'L1',
                    title: 'L1',
                    subtitle: 'Sub',
                    isBoss: false,
                    allowedTactics: ['rfl', 'rw', 'induction'],
                    allowedRules: ['add_zero'],
                    allowReverse: true,
                    allowArgs: false,
                    allowAtHyp: false,
                    allowOcc: false,
                    requireReverse: false,
                    requireArg: false,
                    unlockBanner: '',
                    hint: '',
                    leanTheoremHeader: 'theorem L1 (a : ℕ) : a = a := by',
                    initial: StateSnapshot(
                      objects: [ObjectItem(name: 'a', type: 'ℕ')],
                      assumptions: [AssumptionItem(name: 'h', prop: 'a = a')],
                      goals: ['a = a'],
                    ),
                  ),
                  LevelMeta(
                    packId: 'nng4',
                    worldId: 'tutorial',
                    id: 3,
                    slug: 'L3',
                    title: 'L3',
                    subtitle: 'Non-contiguous ID',
                    isBoss: true,
                    allowedTactics: ['rfl'],
                    allowedRules: [],
                    allowReverse: false,
                    allowArgs: false,
                    allowAtHyp: false,
                    allowOcc: false,
                    requireReverse: false,
                    requireArg: false,
                    unlockBanner: '',
                    hint: '',
                    leanTheoremHeader: 'theorem L3 : True := by',
                    initial: StateSnapshot(
                      objects: [],
                      assumptions: [],
                      goals: ['True'],
                    ),
                  ),
                ],
              ),
              WorldMeta(
                id: 'addition',
                title: 'Addition',
                shortTitle: 'Addition',
                description: 'Add',
                icon: '➕',
                tier: 1,
                requires: ['tutorial'],
                levels: [
                  LevelMeta(
                    packId: 'nng4',
                    worldId: 'addition',
                    id: 1,
                    slug: 'A1',
                    title: 'A1',
                    subtitle: '',
                    isBoss: false,
                    allowedTactics: ['rfl'],
                    allowedRules: [],
                    allowReverse: false,
                    allowArgs: false,
                    allowAtHyp: false,
                    allowOcc: false,
                    requireReverse: false,
                    requireArg: false,
                    unlockBanner: '',
                    hint: '',
                    leanTheoremHeader: 'theorem A1 : True := by',
                    initial: StateSnapshot.empty,
                  ),
                ],
              ),
            ],
          ),
        ],
      );

  @override
  Future<EvalResponse> evalTree({
    required String packId,
    required String worldId,
    required int levelId,
    required List<StepNode> steps,
  }) {
    final c = Completer<EvalResponse>();
    pending.add((steps: steps, completer: c));
    return c.future;
  }

  @override
  Future<void> dispose() async {
    disposed = true;
  }
}

EvalResponse _makeEvalResponse({
  required String goalText,
  Map<String, StepSnap> stepSnaps = const {},
  Map<String, BranchState>? branches,
  bool solved = false,
}) {
  return EvalResponse(
    ok: true,
    packId: 'nng4',
    worldId: 'tutorial',
    levelId: 1,
    initial:
        const StateSnapshot(objects: [], assumptions: [], goals: ['a = a']),
    branches: branches ??
        {
          '': BranchState(
            branchKey: '',
            caseTag: '',
            label: 'Main Goal',
            initial: const StateSnapshot(
              objects: [],
              assumptions: [],
              goals: ['a = a'],
            ),
            current: StateSnapshot(
              objects: const [],
              assumptions: const [],
              goals: solved ? const [] : [goalText],
            ),
            prevGoal: null,
            solved: solved,
            error: null,
          ),
        },
    stepSnapshots: stepSnaps,
    goals: solved ? const [] : [goalText],
    errors: const [],
    sorryCount: 0,
    kernelVerified: solved,
    leanSolved: solved,
    solved: solved,
    masteryNudge: null,
    leanTheoremHeader: 'theorem L1 (a : ℕ) : a = a := by',
    leanProofLines: solved ? const ['  rfl'] : const ['  rewrite [add_zero]'],
  );
}

void main() {
  group('ProofHistory bounded 50-step stack', () {
    test('caps undo history at 50 entries and clears redo on new edit', () {
      final h = ProofHistory(maxEntries: 50);
      for (var i = 0; i < 65; i++) {
        h.record(
          ProofHistoryEntry(
            steps: [StepNode(uid: 's_$i', kind: 'rfl')],
            focusedBranchKey: '',
            focusedStepKey: null,
          ),
        );
      }
      expect(h.undoLength, 50);

      final undone = h.undo(
        const ProofHistoryEntry(
          steps: [],
          focusedBranchKey: '',
          focusedStepKey: null,
        ),
      );
      expect(undone?.steps.first.uid, 's_64');
      expect(h.canRedo, isTrue);

      h.record(
        const ProofHistoryEntry(
          steps: [],
          focusedBranchKey: '',
          focusedStepKey: null,
        ),
      );
      expect(h.canRedo, isFalse);
    });
  });

  group('CampaignProgress DAG gating', () {
    test(
        'enforces prerequisite worlds and sequential levels unless sandboxMode',
        () async {
      final packs = (await _ControllableBackend().fetchPacks()).packs;
      final pack = packs.first;
      final tut = pack.worlds[0];
      final add = pack.worlds[1];

      expect(
        CampaignProgress.isWorldUnlocked(
          pack,
          tut,
          solvedKeys: const {},
          sandboxMode: false,
        ),
        isTrue,
      );
      expect(
        CampaignProgress.isWorldUnlocked(
          pack,
          add,
          solvedKeys: const {},
          sandboxMode: false,
        ),
        isFalse,
      );
      expect(
        CampaignProgress.isWorldUnlocked(
          pack,
          add,
          solvedKeys: const {'nng4/tutorial/1'},
          sandboxMode: false,
        ),
        isFalse,
      );
      expect(
        CampaignProgress.isWorldUnlocked(
          pack,
          add,
          solvedKeys: const {'nng4/tutorial/1', 'nng4/tutorial/3'},
          sandboxMode: false,
        ),
        isTrue,
      );
      expect(
        CampaignProgress.isWorldUnlocked(
          pack,
          add,
          solvedKeys: const {},
          sandboxMode: true,
        ),
        isTrue,
      );
      // Non-contiguous level IDs [1, 3] use actual world.levels order
      expect(
        CampaignProgress.isLevelUnlocked(
          tut,
          3,
          solvedKeys: const {},
          sandboxMode: false,
        ),
        isFalse,
      );
      expect(
        CampaignProgress.isLevelUnlocked(
          tut,
          3,
          solvedKeys: const {'nng4/tutorial/1'},
          sandboxMode: false,
        ),
        isTrue,
      );
      expect(
        CampaignProgress.isLevelUnlocked(
          tut,
          999,
          solvedKeys: const {'nng4/tutorial/1'},
          sandboxMode: false,
        ),
        isFalse,
      );
      // Unknown prerequisite world fails closed
      const unknownReqWorld = WorldMeta(
        id: 'mystery',
        title: 'Mystery',
        shortTitle: 'Mystery',
        description: '',
        icon: '?',
        tier: 2,
        requires: ['missing_world'],
        levels: [],
      );
      expect(
        CampaignProgress.isWorldUnlocked(
          pack,
          unknownReqWorld,
          solvedKeys: const {'nng4/tutorial/1', 'nng4/tutorial/3'},
          sandboxMode: false,
        ),
        isFalse,
      );
      expect(
        CampaignProgress.totalSolvedCount(packs, const {'nng4/tutorial/1'}),
        1,
      );
    });
  });

  group('BugReportFormatter redaction, priority & fence escaping', () {
    test(
        'redacts spaces, UNC, /root, /tmp, /var/folders, /Volumes, prioritizes active evalError, and escapes backticks',
        () async {
      final pack = (await _ControllableBackend().fetchPacks()).packs.first;
      final world = pack.worlds.first;
      final level = world.levels.first;

      final sampleWinSpace =
          '${'C'}:${'\\'}Users${'\\'}John Doe${'\\'}My Docs${'\\'}secret.lean';
      final samplePosixSpace = '/${'Users'}/Jane Doe/My Projects/secret.lean';
      final sampleUnc = '${'\\\\'}fileserver${'\\'}My Share${'\\'}secret.lean';
      const sampleRoot = '/root/.elan/bin/lake';
      const sampleTmp = '/tmp/ps_123/worker.dart';
      const sampleVar = '/var/folders/ab/cdef/T/build';
      const sampleVol = '/Volumes/My Drive/ProofScratch/lean';

      const staleErrorEval = EvalResponse(
        ok: true,
        packId: 'nng4',
        worldId: 'tutorial',
        levelId: 1,
        initial: StateSnapshot.empty,
        branches: {},
        stepSnapshots: {},
        goals: ['a = a'],
        errors: [
          TreeError(
            stepKey: '0',
            branchKey: '',
            stepIndex: 0,
            friendly: 'stale friendly',
            leanMessage: 'STALE_PREVIOUS_ERROR',
          ),
        ],
        sorryCount: 0,
        kernelVerified: false,
        leanSolved: false,
        solved: false,
        masteryNudge: null,
        leanTheoremHeader: 'theorem L1 (a : ℕ) : a = a := by',
        leanProofLines: ['  rfl'],
      );

      final md = BugReportFormatter.formatMarkdown(
        pack: pack,
        world: world,
        level: level,
        evalState: staleErrorEval,
        steps: const [StepNode(uid: 's_1', kind: 'rfl')],
        backendMode: BackendMode.local,
        leanVersion: '4.33.1',
        platformLabel: 'windows',
        evalError:
            'ACTIVE_ERR at $sampleWinSpace and $samplePosixSpace and $sampleUnc '
            'and $sampleRoot and $sampleTmp and $sampleVar and $sampleVol '
            'with ```injected``` fence',
      );

      expect(md, contains('## Environment'));
      expect(md, contains('## Level & Progress'));
      expect(md, contains('## Steps to Reproduce'));
      expect(md, contains('## Proof Blocks'));
      expect(md, contains('## Lean Error / State'));
      expect(md, contains('import ProofScratch'));
      expect(md, contains('open NNG'));
      expect(md, contains('ACTIVE_ERR'));
      expect(md, isNot(contains('STALE_PREVIOUS_ERROR')));
      expect(md, isNot(contains('John Doe')));
      expect(md, isNot(contains('Jane Doe')));
      expect(md, isNot(contains('fileserver')));
      expect(md, isNot(contains('/root/')));
      expect(md, isNot(contains('/tmp/')));
      expect(md, isNot(contains('/var/folders/')));
      expect(md, isNot(contains('/Volumes/')));
      expect(md, isNot(contains('secret')));
      expect(md, contains('<local-path>'));
      expect(md, isNot(contains('```injected```')));
    });
  });

  group('ProofAppViewModel nonce dropping, mutations & lifecycle', () {
    test('drops stale out-of-order eval responses via _evalNonce', () async {
      final backend = _ControllableBackend();
      final repo = ProofRepository(
        storage: _InMemStorage(corrupt: true),
        overrideBackend: backend,
        envDetector: ({overrideElanHome, overrideProjectDir}) async =>
            const DetectedLeanEnv(
          supportsLocal: false,
          detectedElanHomes: [],
          detectedToolchains: [],
          detectedProjectDir: '',
          engineBuilt: false,
          summary: 'test',
        ),
      );
      final vm = ProofAppViewModel(
        repository: repo,
        remoteEvalDebounce: Duration.zero,
      );
      addTearDown(vm.disposeAsync);

      await vm.initialize();
      expect(vm.storageCorruptionWarning, isNotNull);
      vm.dismissStorageWarning();
      expect(vm.storageCorruptionWarning, isNull);

      await vm.openLevel(packId: 'nng4', worldId: 'tutorial', levelId: 1);

      // Start two evals concurrently; resolve the SECOND before the FIRST
      final firstOp = vm.appendBlock(
        const StepNode(uid: 's_1', kind: 'rw', rule: 'add_zero'),
      );
      await Future<void>.delayed(Duration.zero);
      final secondOp = vm.appendBlock(const StepNode(uid: 's_2', kind: 'rfl'));
      await Future<void>.delayed(Duration.zero);

      expect(backend.pending.length, 2);

      // Complete newer eval #2 first
      backend.pending[1].completer.complete(
        _makeEvalResponse(goalText: 'newer_done', solved: true),
      );
      await secondOp;
      expect(vm.evalState?.solved, isTrue);

      // Complete stale eval #1 later -> must be ignored!
      backend.pending[0].completer.complete(
        _makeEvalResponse(goalText: 'stale_goal', solved: false),
      );
      await firstOp;
      expect(vm.evalState?.solved, isTrue);
      expect(vm.activeSnapshot.goals, isEmpty);
    });

    test(
        'moveBlock clears stale selection and removeBlock rewrites focus & expanded keys',
        () async {
      final backend = _ControllableBackend();
      final repo = ProofRepository(
        storage: _InMemStorage(),
        overrideBackend: backend,
        envDetector: ({overrideElanHome, overrideProjectDir}) async =>
            const DetectedLeanEnv(
          supportsLocal: false,
          detectedElanHomes: [],
          detectedToolchains: [],
          detectedProjectDir: '',
          engineBuilt: false,
          summary: 'test',
        ),
      );
      final vm = ProofAppViewModel(
        repository: repo,
        remoteEvalDebounce: Duration.zero,
      );

      await vm.initialize();
      await vm.openLevel(packId: 'nng4', worldId: 'tutorial', levelId: 1);

      final op1 = vm.appendBlock(
        const StepNode(uid: 's_1', kind: 'rw', rule: 'add_zero'),
      );
      await Future<void>.delayed(Duration.zero);
      backend.pending.last.completer.complete(
        _makeEvalResponse(
          goalText: 'g1',
          stepSnaps: const {
            '0': StepSnap(
              stepKey: '0',
              stepIndex: 0,
              leanLine: 'rewrite [add_zero]',
              childBranchKeys: [],
              state: StateSnapshot(objects: [], assumptions: [], goals: ['g1']),
            ),
          },
        ),
      );
      await op1;

      final op2 = vm.appendBlock(const StepNode(uid: 's_2', kind: 'rfl'));
      await Future<void>.delayed(Duration.zero);
      backend.pending.last.completer.complete(
        _makeEvalResponse(
          goalText: 'g2',
          stepSnaps: const {
            '0': StepSnap(
              stepKey: '0',
              stepIndex: 0,
              leanLine: 'rewrite [add_zero]',
              childBranchKeys: [],
              state: StateSnapshot(objects: [], assumptions: [], goals: ['g1']),
            ),
            '1': StepSnap(
              stepKey: '1',
              stepIndex: 1,
              leanLine: 'rfl',
              childBranchKeys: [],
              state: StateSnapshot.empty,
            ),
          },
        ),
      );
      await op2;

      vm.toggleSolvedBranchExpanded('1.b0');
      vm.selectStep('1');
      expect(vm.focusedStepKey, '1');

      // Moving block 1 up to 0 immediately clears stale selection before eval finishes
      final moveOp = vm.moveBlock('1', -1);
      expect(vm.focusedStepKey, isNull);
      expect(vm.isSolvedBranchExpanded('0.b0'), isTrue);
      await Future<void>.delayed(Duration.zero);
      backend.pending.last.completer.complete(
        _makeEvalResponse(
          goalText: 'moved',
          stepSnaps: const {
            '0': StepSnap(
              stepKey: '0',
              stepIndex: 0,
              leanLine: 'rfl',
              childBranchKeys: [],
              state: StateSnapshot.empty,
            ),
          },
        ),
      );
      await moveOp;
      expect(vm.focusedStepKey, '0');

      // Removing block 0 clears focusedStepKey & expanded key cleanly
      final remOp = vm.removeBlock('0');
      expect(vm.focusedStepKey, isNull);
      expect(vm.isSolvedBranchExpanded('0.b0'), isFalse);
      await Future<void>.delayed(Duration.zero);
      backend.pending.last.completer
          .complete(_makeEvalResponse(goalText: 'after_rm'));
      await remOp;

      await vm.disposeAsync();
      expect(vm.steps.length, 1);
      // ValueNotifiers remain usable after shutdownBackends/disposeAsync until dispose()
      expect(() => vm.chromeListenable.addListener(() {}), returnsNormally);
      vm.dispose();
    });

    test(
        'remote debounce cancellation completes pending completers cleanly and dispatches only latest edit',
        () async {
      final backend = _ControllableBackend();
      final repo = ProofRepository(
        storage: _InMemStorage(),
        overrideBackend: backend,
        envDetector: ({overrideElanHome, overrideProjectDir}) async =>
            const DetectedLeanEnv(
          supportsLocal: false,
          detectedElanHomes: [],
          detectedToolchains: [],
          detectedProjectDir: '',
          engineBuilt: false,
          summary: 'test',
        ),
      );
      final vm = ProofAppViewModel(
        repository: repo,
        remoteEvalDebounce: const Duration(milliseconds: 40),
      );
      addTearDown(vm.dispose);

      await vm.initialize();
      expect(vm.connectionBadgeLabel, 'Lean 4.33.1');
      await vm.openLevel(packId: 'nng4', worldId: 'tutorial', levelId: 1);

      final firstOp = vm.appendBlock(
        const StepNode(uid: 's_1', kind: 'rw', rule: 'add_zero'),
      );
      // Immediately supersede while still inside debounce timer
      final secondOp = vm.appendBlock(
        const StepNode(uid: 's_2', kind: 'rfl'),
      );

      // firstOp must complete immediately instead of hanging forever on a leaked Completer!
      await firstOp.timeout(const Duration(milliseconds: 200));
      await Future<void>.delayed(const Duration(milliseconds: 60));

      expect(backend.pending.length, 1);
      expect(backend.pending.single.steps.length, 2);

      backend.pending.single.completer
          .complete(_makeEvalResponse(goalText: '', solved: true));
      await secondOp;
      expect(vm.evalState?.solved, isTrue);
    });

    test(
        'resetProgress resets active level state, openPack clears activeLevel, and Wave B helpers work',
        () async {
      final backend = _ControllableBackend();
      final repo = ProofRepository(
        storage: _InMemStorage(corrupt: true),
        overrideBackend: backend,
        envDetector: ({overrideElanHome, overrideProjectDir}) async =>
            const DetectedLeanEnv(
          supportsLocal: false,
          detectedElanHomes: [],
          detectedToolchains: [],
          detectedProjectDir: '',
          engineBuilt: false,
          summary: 'test',
        ),
      );
      final vm = ProofAppViewModel(
        repository: repo,
        remoteEvalDebounce: Duration.zero,
      );
      addTearDown(vm.dispose);

      await vm.initialize();
      expect(vm.storageCorruptionWarning, isNot(contains('Starting fresh')));

      final tutWorld = vm.packs.first.worlds.first;
      expect(vm.previousLevelLabel(tutWorld, 1), isNull);
      expect(vm.previousLevelLabel(tutWorld, 3), 'L1');

      await vm.openLevel(packId: 'nng4', worldId: 'tutorial', levelId: 1);
      expect(vm.isLastLevelInWorld, isFalse);

      // Invalid stepKeys do not pollute undo history
      await vm.updateBlock('99', (s) => s);
      await vm.removeBlock('99');
      expect(vm.canUndo, isFalse);

      final op1 = vm.appendBlock(
        const StepNode(
          uid: 's_1',
          kind: 'induction',
          target: 'a',
          branches: [<StepNode>[], <StepNode>[]],
        ),
      );
      await Future<void>.delayed(Duration.zero);
      backend.pending.last.completer.complete(
        _makeEvalResponse(
          goalText: '0 = 0',
          branches: const {
            '': BranchState(
              branchKey: '',
              caseTag: '',
              label: 'Main Goal',
              initial: StateSnapshot(
                objects: [ObjectItem(name: 'a', type: 'ℕ')],
                assumptions: [AssumptionItem(name: 'h', prop: 'a = a')],
                goals: ['a = a'],
              ),
              current: StateSnapshot.empty,
              prevGoal: null,
              solved: false,
              error: null,
            ),
            '0.b0': BranchState(
              branchKey: '0.b0',
              caseTag: 'zero',
              label: 'Base Case (0)',
              initial: StateSnapshot(
                objects: [],
                assumptions: [],
                goals: ['0 = 0'],
              ),
              current: StateSnapshot.empty,
              prevGoal: null,
              solved: true,
              error: null,
            ),
            '0.b1': BranchState(
              branchKey: '0.b1',
              caseTag: 'succ',
              label: 'Inductive Step (succ d)',
              initial: StateSnapshot(
                objects: [ObjectItem(name: 'd', type: 'ℕ')],
                assumptions: [AssumptionItem(name: 'hd', prop: 'd = d')],
                goals: ['succ d = succ d'],
              ),
              current: StateSnapshot(
                objects: [ObjectItem(name: 'd', type: 'ℕ')],
                assumptions: [AssumptionItem(name: 'hd', prop: 'd = d')],
                goals: ['succ d = succ d'],
              ),
              prevGoal: null,
              solved: false,
              error: null,
            ),
          },
          stepSnaps: const {
            '0': StepSnap(
              stepKey: '0',
              stepIndex: 0,
              leanLine: 'induction a with',
              childBranchKeys: ['0.b0', '0.b1'],
              state: StateSnapshot.empty,
            ),
          },
        ),
      );
      await op1;

      // snapshotBeforeStep for root step 0 -> level initial state; branch step 0 -> branch initial state
      expect(vm.snapshotBeforeStep('0')?.state.goals, const ['a = a']);
      expect(vm.snapshotBeforeStep('0.b1.0')?.state.objects.single.name, 'd');
      expect(
          vm.snapshotBeforeStep('0.b1.0')?.state.assumptions.single.name, 'hd');

      // selectStep resets rewriteTarget when changing branch
      vm.focusBranch('0.b1');
      vm.setRewriteTarget('hd');
      expect(vm.rewriteTarget, 'hd');
      vm.selectStep('0');
      expect(vm.focusedBranchKey, '');
      expect(vm.rewriteTarget, '');

      // collapseSolvedBranch / toggleSolvedBranch moves focus off focused solved branch 0.b0 to open sibling 0.b1
      vm.focusBranch('0.b0');
      expect(vm.focusedBranchKey, '0.b0');
      vm.toggleSolvedBranch('0.b0');
      expect(vm.focusedBranchKey, '0.b1');
      expect(vm.isSolvedBranchExpanded('0.b0'), isFalse);

      // resetProgress while on AppScreen.level clears steps & restores clean initial state
      await vm.resetProgress();
      expect(vm.screen, AppScreen.level);
      expect(vm.steps, isEmpty);
      expect(vm.canUndo, isFalse);
      expect(vm.evalState?.goals, const ['a = a']);

      // Open last level in world -> isLastLevelInWorld is true
      await vm.openLevel(packId: 'nng4', worldId: 'tutorial', levelId: 3);
      expect(vm.isLastLevelInWorld, isTrue);

      // openPack clears activeLevel
      vm.openPack('nng4');
      expect(vm.activeLevel, isNull);
    });

    test(
        'undoLast restores expandedSolvedBranches and avoids stale StepSnap during eval',
        () async {
      final backend = _ControllableBackend();
      final repo = ProofRepository(
        storage: _InMemStorage(),
        overrideBackend: backend,
        envDetector: ({overrideElanHome, overrideProjectDir}) async =>
            const DetectedLeanEnv(
          supportsLocal: false,
          detectedElanHomes: [],
          detectedToolchains: [],
          detectedProjectDir: '',
          engineBuilt: false,
          summary: 'test',
        ),
      );
      final vm = ProofAppViewModel(
        repository: repo,
        remoteEvalDebounce: Duration.zero,
      );
      addTearDown(vm.dispose);

      await vm.initialize();
      await vm.openLevel(packId: 'nng4', worldId: 'tutorial', levelId: 1);

      final op1 = vm.appendBlock(
          const StepNode(uid: 's_1', kind: 'rw', rule: 'add_zero'));
      await Future<void>.delayed(Duration.zero);
      backend.pending.last.completer.complete(
        _makeEvalResponse(
          goalText: 'g1',
          stepSnaps: const {
            '0': StepSnap(
              stepKey: '0',
              stepIndex: 0,
              leanLine: 'rewrite [add_zero]',
              childBranchKeys: [],
              state: StateSnapshot(objects: [], assumptions: [], goals: ['g1']),
            ),
          },
        ),
      );
      await op1;

      vm.toggleSolvedBranch('0.b0');
      vm.selectStep('0');
      expect(vm.isSolvedBranchExpanded('0.b0'), isTrue);
      expect(vm.focusedStepKey, '0');

      final op2 = vm.appendBlock(const StepNode(uid: 's_2', kind: 'rfl'));
      await Future<void>.delayed(Duration.zero);
      backend.pending.last.completer.complete(
        _makeEvalResponse(
          goalText: 'g2',
          stepSnaps: const {
            '0': StepSnap(
              stepKey: '0',
              stepIndex: 0,
              leanLine: 'rewrite [add_zero]',
              childBranchKeys: [],
              state: StateSnapshot(
                  objects: [], assumptions: [], goals: ['stale_snap']),
            ),
            '1': StepSnap(
              stepKey: '1',
              stepIndex: 1,
              leanLine: 'rfl',
              childBranchKeys: [],
              state: StateSnapshot.empty,
            ),
          },
        ),
      );
      await op2;

      vm.collapseSolvedBranch('0.b0');
      expect(vm.isSolvedBranchExpanded('0.b0'), isFalse);

      // Start undo: expandedSolvedBranches restored immediately, focusedStepKey cleared until fresh eval arrives
      final undoOp = vm.undoLast();
      expect(vm.isSolvedBranchExpanded('0.b0'), isTrue);
      expect(vm.focusedStepKey, isNull);
      expect(vm.inspectedStepSnap, isNull);

      await Future<void>.delayed(Duration.zero);
      backend.pending.last.completer.complete(
        _makeEvalResponse(
          goalText: 'fresh_after_undo',
          stepSnaps: const {
            '0': StepSnap(
              stepKey: '0',
              stepIndex: 0,
              leanLine: 'rewrite [add_zero]',
              childBranchKeys: [],
              state: StateSnapshot(
                objects: [],
                assumptions: [],
                goals: ['fresh_after_undo'],
              ),
            ),
          },
        ),
      );
      await undoOp;
      expect(vm.focusedStepKey, '0');
      expect(vm.inspectedStepSnap?.state.goals, const ['fresh_after_undo']);
    });
  });
}
