import 'package:flutter/foundation.dart' show LicenseRegistry;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:proofscratch_app/data/repositories/proof_repository.dart';
import 'package:proofscratch_app/data/services/proof_backend.dart';
import 'package:proofscratch_app/data/services/storage_service.dart';
import 'package:proofscratch_app/domain/models/backend_config.dart';
import 'package:proofscratch_app/domain/models/game_models.dart';
import 'package:proofscratch_app/domain/models/step_node.dart';
import 'package:proofscratch_app/main.dart';
import 'package:proofscratch_app/ui/features/workspace/view_models/proof_app_view_model.dart';
import 'package:proofscratch_app/ui/features/workspace/views/block_palette_widget.dart';
import 'package:proofscratch_app/ui/features/workspace/views/proof_stack_widget.dart';
import 'package:proofscratch_app/ui/features/workspace/views/state_panel_widget.dart';

class _MemoryStorage implements StorageService {
  _MemoryStorage({this.simulateCorruption = false});

  final bool simulateCorruption;
  Map<String, dynamic> _data = <String, dynamic>{};

  @override
  Future<StorageLoadResult> loadState() async => StorageLoadResult(
        Map<String, dynamic>.from(_data),
        recoveredFromCorruption: simulateCorruption,
      );

  @override
  Future<void> saveState(Map<String, dynamic> state) async {
    _data = Map<String, dynamic>.from(state);
  }
}

class _FakeBackend implements ProofBackend {
  _FakeBackend({
    this.multiPack = false,
    this.simulatePureSimplification = false,
    this.manyRules = false,
  });

  final bool multiPack;
  final bool simulatePureSimplification;
  final bool manyRules;

  List<StepNode> lastEvaluatedSteps = const [];
  bool failNextEval = false;
  int evalCalls = 0;

  @override
  Future<BackendHealth> checkHealth() async => const BackendHealth(
        ok: true,
        leanVersion: '4.33.1',
        detail: 'Fake test backend',
      );

  @override
  Future<PacksResponse> fetchPacks() async {
    final extraRules = manyRules
        ? const [
            RuleMeta(
              id: 'add_zero',
              label: 'Zero Identity',
              statement: 'a + 0 = a',
              arity: 1,
              category: 'theorem',
            ),
            RuleMeta(
              id: 'add_succ',
              label: 'Add Successor',
              statement: 'a + succ d = succ (a + d)',
              arity: 2,
              category: 'theorem',
            ),
            RuleMeta(
              id: 'zero_add',
              label: 'Left Zero',
              statement: '0 + a = a',
              arity: 1,
              category: 'theorem',
            ),
            RuleMeta(
              id: 'add_comm',
              label: 'Add Commutativity',
              statement: 'a + b = b + a',
              arity: 2,
              category: 'theorem',
            ),
            RuleMeta(
              id: 'add_assoc',
              label: 'Add Associativity',
              statement: '(a + b) + c = a + (b + c)',
              arity: 3,
              category: 'theorem',
            ),
            RuleMeta(
              id: 'mul_zero',
              label: 'Mul Zero',
              statement: 'a * 0 = 0',
              arity: 1,
              category: 'theorem',
            ),
            RuleMeta(
              id: 'mul_one',
              label: 'Mul One',
              statement: 'a * 1 = a',
              arity: 1,
              category: 'theorem',
            ),
          ]
        : const [
            RuleMeta(
              id: 'add_zero',
              label: 'Zero Identity',
              statement: 'a + 0 = a',
              arity: 1,
              category: 'theorem',
            ),
          ];

    final nng4 = GamePack(
      id: 'nng4',
      title: 'Natural Number Game 4',
      subtitle: 'Peano arithmetic with Scratch blocks.',
      openNamespaces: const ['NNG'],
      operators: const ['+', '*', '^', 'succ'],
      rules: extraRules,
      worlds: [
        WorldMeta(
          id: 'tutorial',
          title: 'Tutorial World',
          shortTitle: 'Tutorial',
          description: 'Learn rfl and rw.',
          icon: '🧭',
          tier: 0,
          requires: const [],
          levels: [
            LevelMeta(
              packId: 'nng4',
              worldId: 'tutorial',
              id: 1,
              slug: 'L1',
              title: 'The rfl tactic',
              subtitle: 'Prove 37 * x + q = 37 * x + q',
              isBoss: false,
              allowedTactics: const [
                'rfl',
                'trivial',
                'contradiction',
                'exact',
                'intro',
                'have',
                'induction',
                'cases',
                'symm',
                'simp_add',
                'contrapose',
                'rw',
              ],
              allowedRules: extraRules.map((r) => r.id).toList(),
              allowReverse: true,
              allowArgs: true,
              allowAtHyp: true,
              allowOcc: true,
              requireReverse: false,
              requireArg: false,
              unlockBanner: 'Unlocked all core tactics',
              hint: 'Select rfl to finish.',
              leanTheoremHeader:
                  'theorem L1 (x q : ℕ) (h : x = q) : 37 * x + q = 37 * x + q := by',
              initial: const StateSnapshot(
                objects: [ObjectItem(name: 'x', type: 'ℕ')],
                assumptions: [AssumptionItem(name: 'h', prop: 'x = q')],
                goals: ['37 * x + q = 37 * x + q'],
              ),
            ),
            const LevelMeta(
              packId: 'nng4',
              worldId: 'tutorial',
              id: 2,
              slug: 'L2',
              title: 'The Grand Associativity and Commutativity Boss Challenge',
              subtitle: 'Boss level testing narrow-screen overflow handling',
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
              leanTheoremHeader: 'theorem L2 : 0 = 0 := by',
              initial: StateSnapshot(
                objects: [],
                assumptions: [],
                goals: ['0 = 0'],
              ),
            ),
          ],
        ),
      ],
    );

    if (!multiPack) {
      return PacksResponse(leanVersion: '4.33.1', packs: [nng4]);
    }

    GamePack makeStubPack(String id, String title, String subtitle) => GamePack(
          id: id,
          title: title,
          subtitle: subtitle,
          openNamespaces: const [],
          operators: const [],
          rules: const [],
          worlds: [
            WorldMeta(
              id: '${id}_w1',
              title: '$title Basics',
              shortTitle: 'Basics',
              description: subtitle,
              icon: '',
              tier: 0,
              requires: const [],
              levels: [
                LevelMeta(
                  packId: id,
                  worldId: '${id}_w1',
                  id: 1,
                  slug: 'L1',
                  title: 'Intro Level',
                  subtitle: 'Prove 0 = 0',
                  isBoss: false,
                  allowedTactics: const ['rfl'],
                  allowedRules: const [],
                  allowReverse: false,
                  allowArgs: false,
                  allowAtHyp: false,
                  allowOcc: false,
                  requireReverse: false,
                  requireArg: false,
                  unlockBanner: '',
                  hint: '',
                  leanTheoremHeader: 'theorem L1 : 0 = 0 := by',
                  initial: const StateSnapshot(
                    objects: [],
                    assumptions: [],
                    goals: ['0 = 0'],
                  ),
                ),
              ],
            ),
          ],
        );

    return PacksResponse(
      leanVersion: '4.33.1',
      packs: [
        nng4,
        makeStubPack('set_theory', 'Set Theory Game', 'Subsets and unions.'),
        makeStubPack('logic', 'A Lean Intro to Logic', 'Propositional logic.'),
        makeStubPack('linalg', 'Linear Algebra Game', 'Inner product spaces.'),
        makeStubPack(
            'real_analysis', 'Real Analysis Game', 'Epsilon-N limits.'),
      ],
    );
  }

  @override
  Future<EvalResponse> evalTree({
    required String packId,
    required String worldId,
    required int levelId,
    required List<StepNode> steps,
  }) async {
    evalCalls++;
    lastEvaluatedSteps = steps;
    if (failNextEval) {
      failNextEval = false;
      throw Exception('Simulated network timeout');
    }

    final solved = steps.any(
      (s) =>
          s.kind == 'rfl' ||
          s.kind == 'trivial' ||
          s.kind == 'contradiction' ||
          s.kind == 'exact',
    );
    final hasInd = steps.any((s) => s.kind == 'induction');
    final hasFlatCases = steps.any((s) => s.kind == 'cases');

    final isSimpGoal =
        simulatePureSimplification && steps.isNotEmpty && !solved;
    final activeCurrent = solved
        ? StateSnapshot.empty
        : StateSnapshot(
            objects: const [ObjectItem(name: 'x', type: 'ℕ')],
            assumptions: steps.length >= 2
                ? const [
                    AssumptionItem(name: 'h', prop: 'q = x'),
                    AssumptionItem(name: 'h_later', prop: '2 = 2'),
                  ]
                : const [AssumptionItem(name: 'h', prop: 'x = q')],
            goals: [
              isSimpGoal ? 'a = a' : '37 * x + q = 37 * x + q',
            ],
          );

    final branches = <String, BranchState>{
      '': BranchState(
        branchKey: '',
        caseTag: '',
        label: 'Main Goal',
        initial: const StateSnapshot(
          objects: [ObjectItem(name: 'x', type: 'ℕ')],
          assumptions: [AssumptionItem(name: 'h', prop: 'x = q')],
          goals: ['37 * x + q = 37 * x + q'],
        ),
        current: activeCurrent,
        prevGoal: isSimpGoal ? 'a + 0 = a' : null,
        solved: solved,
        error: null,
      ),
    };
    final stepSnaps = <String, StepSnap>{};
    if (hasFlatCases) {
      stepSnaps['0'] = const StepSnap(
        stepKey: '0',
        stepIndex: 0,
        leanLine: 'have ⟨c, hc⟩ := h',
        comment: 'unpack (c, hc)',
        childBranchKeys: [],
        state: StateSnapshot(
          objects: [ObjectItem(name: 'c', type: 'ℕ')],
          assumptions: [AssumptionItem(name: 'hc', prop: 'x = q + c')],
          goals: ['37 * x + q = 37 * x + q'],
        ),
      );
    } else if (hasInd) {
      final b0Solved = steps.first.branches.isNotEmpty &&
          steps.first.branches[0].any((s) => s.kind == 'rfl');
      stepSnaps['0'] = const StepSnap(
        stepKey: '0',
        stepIndex: 0,
        leanLine: 'induction x with',
        childBranchKeys: ['0.b0', '0.b1'],
        state: StateSnapshot.empty,
      );
      branches['0.b0'] = BranchState(
        branchKey: '0.b0',
        caseTag: 'zero',
        label: 'Base Case (0)',
        initial:
            const StateSnapshot(objects: [], assumptions: [], goals: ['0 = 0']),
        current: b0Solved
            ? StateSnapshot.empty
            : const StateSnapshot(
                objects: [],
                assumptions: [],
                goals: ['0 = 0'],
              ),
        prevGoal: null,
        solved: b0Solved,
        error: null,
      );
      branches['0.b1'] = const BranchState(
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
      );
    } else {
      for (var i = 0; i < steps.length; i++) {
        final s = steps[i];
        stepSnaps['$i'] = StepSnap(
          stepKey: '$i',
          stepIndex: i,
          leanLine: s.kind == 'symm' ? 'symm at ${s.target}' : s.kind,
          childBranchKeys: const [],
          state: i == 0
              ? const StateSnapshot(
                  objects: [ObjectItem(name: 'x', type: 'ℕ')],
                  assumptions: [
                    AssumptionItem(name: 'h', prop: 'q = x'),
                    AssumptionItem(name: 'h_step0', prop: '1 = 1'),
                  ],
                  goals: ['37 * x + q = 37 * x + q'],
                )
              : const StateSnapshot(
                  objects: [ObjectItem(name: 'x', type: 'ℕ')],
                  assumptions: [
                    AssumptionItem(name: 'h', prop: 'q = x'),
                    AssumptionItem(name: 'h_later', prop: '2 = 2'),
                  ],
                  goals: ['37 * x + q = 37 * x + q'],
                ),
        );
      }
    }

    return EvalResponse(
      ok: true,
      packId: packId,
      worldId: worldId,
      levelId: levelId,
      initial: const StateSnapshot(
        objects: [ObjectItem(name: 'x', type: 'ℕ')],
        assumptions: [AssumptionItem(name: 'h', prop: 'x = q')],
        goals: ['37 * x + q = 37 * x + q'],
      ),
      branches: branches,
      stepSnapshots: stepSnaps,
      goals: solved ? const [] : activeCurrent.goals,
      errors: const [],
      sorryCount: 0,
      kernelVerified: solved,
      leanSolved: solved,
      solved: solved,
      masteryNudge: null,
      leanTheoremHeader:
          'theorem L1 (x q : ℕ) (h : x = q) : 37 * x + q = 37 * x + q := by',
      leanProofLines: solved ? const ['  rfl'] : const [],
    );
  }

  @override
  Future<void> dispose() async {}
}

ProofAppViewModel _createTestVm({
  _FakeBackend? backend,
  _MemoryStorage? storage,
  bool supportsLocal = false,
}) {
  final repo = ProofRepository(
    storage: storage ?? _MemoryStorage(),
    overrideBackend: backend ?? _FakeBackend(),
    envDetector: ({overrideElanHome, overrideProjectDir}) async =>
        DetectedLeanEnv(
      supportsLocal: supportsLocal,
      detectedElanHomes: supportsLocal ? const ['/mock/.elan'] : const [],
      detectedToolchains:
          supportsLocal ? const ['leanprover--lean4---v4.33.1'] : const [],
      detectedProjectDir: supportsLocal ? '/mock/ProofScratch/lean' : '',
      engineBuilt: supportsLocal,
      summary: supportsLocal ? 'Desktop local test env' : 'Remote test env',
    ),
  );
  return ProofAppViewModel(
    repository: repo,
    remoteEvalDebounce: Duration.zero,
  );
}

Future<void> _scrollAndTap(
  WidgetTester tester,
  Finder finder,
  Finder scrollable, {
  double delta = 200,
}) async {
  await tester.scrollUntilVisible(finder, delta, scrollable: scrollable);
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  group('ProofScratch Widget & Flow Tests', () {
    testWidgets(
      'navigates Hub -> World Map -> Level, verifies Ctrl+Z/Ctrl+Y Undo/Redo, solves & persists proof',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1400, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final backend = _FakeBackend();
        final storage = _MemoryStorage();
        final vm = _createTestVm(backend: backend, storage: storage);
        addTearDown(vm.dispose);
        await vm.initialize();

        await tester.pumpWidget(ProofScratchApp(viewModel: vm));
        await tester.pumpAndSettle();

        // Editorial Hub renders math emblem and Unlock All switch without Open World Map pill
        expect(find.text('Natural Number Game 4'), findsOneWidget);
        expect(find.text('ℕ'), findsOneWidget);
        expect(find.text('Unlock All'), findsOneWidget);
        expect(find.text('Open World Map'), findsNothing);

        await tester.tap(find.text('Natural Number Game 4'));
        await tester.pumpAndSettle();

        expect(find.text('Tutorial World'), findsOneWidget);
        expect(find.text('Fundamentals'), findsOneWidget);
        await tester.tap(find.text('L1 The rfl tactic'));
        await tester.pumpAndSettle();

        // Canvas toolbar has no duplicate Guide or Bug buttons
        expect(
          find.descendant(
            of: find.byType(ProofStackWidget),
            matching: find.text('Guide'),
          ),
          findsNothing,
        );
        expect(
          find.descendant(
            of: find.byType(ProofStackWidget),
            matching: find.text('Bug'),
          ),
          findsNothing,
        );

        // Verify tactics render in Block Tray
        expect(find.text('trivial'), findsOneWidget);
        expect(find.text('contradiction'), findsOneWidget);

        // Select `at h` target and tap `symm at h`
        await tester.tap(find.text('at h'));
        await tester.pumpAndSettle();
        final paletteScroll = find.descendant(
          of: find.descendant(
            of: find.byType(BlockPaletteWidget),
            matching: find.byType(ListView),
          ),
          matching: find.byType(Scrollable),
        );
        await _scrollAndTap(tester, find.text('symm at h'), paletteScroll);
        expect(backend.lastEvaluatedSteps.first.kind, 'symm');
        expect(backend.lastEvaluatedSteps.first.target, 'h');

        // Snap `rfl` to solve level 1 (shows Next Level, hides unlock banner)
        await _scrollAndTap(
          tester,
          find.text('rfl'),
          paletteScroll,
          delta: -200,
        );
        expect(find.text('Level Proved'), findsOneWidget);
        expect(find.text('Next Level'), findsOneWidget);
        expect(find.text('Unlocked all core tactics'), findsNothing);
        expect(vm.solvedKeys.contains('nng4/tutorial/1'), isTrue);

        // Keyboard Ctrl+Z Undo & Ctrl+Y Redo work reliably via HardwareKeyboard
        await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
        await tester.sendKeyDownEvent(LogicalKeyboardKey.keyZ);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.keyZ);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
        await tester.pumpAndSettle();
        expect(vm.steps.length, 1);

        await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
        await tester.sendKeyDownEvent(LogicalKeyboardKey.keyY);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.keyY);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
        await tester.pumpAndSettle();
        expect(vm.steps.length, 2);

        // UI Undo button & UI Redo button
        await tester.tap(find.text('Undo'));
        await tester.pumpAndSettle();
        expect(vm.steps.length, 1);
        await tester.tap(find.text('Redo'));
        await tester.pumpAndSettle();
        expect(vm.steps.length, 2);

        // Advance to last level in world -> solving shows "Back to World Map"
        await tester.tap(find.text('Next Level'));
        await tester.pumpAndSettle();
        expect(vm.activeLevel?.id, 2);
        await tester.tap(find.text('rfl'));
        await tester.pumpAndSettle();
        expect(find.text('Back to World Map'), findsOneWidget);

        // Re-opening level 1 restores persisted proof blocks
        vm.openWorldMap();
        await tester.pumpAndSettle();
        await vm.openLevel(packId: 'nng4', worldId: 'tutorial', levelId: 1);
        await tester.pumpAndSettle();
        expect(vm.steps.length, 2);
      },
    );

    testWidgets(
      'Collapse on focused solved C-block branch genuinely collapses it; flat cases & induction undo work',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1400, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final vm = _createTestVm();
        addTearDown(vm.dispose);
        await vm.initialize();
        await vm.openLevel(packId: 'nng4', worldId: 'tutorial', levelId: 1);

        await tester.pumpWidget(ProofScratchApp(viewModel: vm));
        await tester.pumpAndSettle();

        // Snap flat `cases h` -> reads StepSnap.comment directly without phantom branches
        await vm.appendBlock(
          const StepNode(uid: 'c1', kind: 'cases', target: 'h'),
        );
        await tester.pumpAndSettle();
        expect(find.text('Branch 1'), findsNothing);
        expect(find.text('unpack (c, hc)'), findsOneWidget);

        // Clear and test `induction x` + solve Base Case -> focus Base Case -> Collapse works!
        await vm.retryLevel();
        await tester.pumpAndSettle();

        await tester.tap(find.text('induction [n]'));
        await tester.pumpAndSettle();
        expect(find.text('Base Case (0)'), findsAtLeastNWidgets(1));
        expect(find.text('Inductive Step (succ d)'), findsOneWidget);

        await tester.tap(find.text('rfl'));
        await tester.pumpAndSettle();
        expect(vm.focusedBranchKey, '0.b1');

        // Re-focus solved Base Case (0) so it is BOTH solved and focused -> shows Collapse
        vm.focusBranch('0.b0');
        await tester.pumpAndSettle();
        expect(vm.focusedBranchKey, '0.b0');
        expect(find.text('Collapse'), findsOneWidget);
        expect(find.text('Branch proved'), findsOneWidget);

        // Regression: clicking Collapse on a focused solved branch MUST collapse it
        await tester.tap(find.text('Collapse'));
        await tester.pumpAndSettle();
        expect(vm.focusedBranchKey, '0.b1');
        expect(find.text('Branch proved'), findsNothing);
        expect(find.text('1 blk · Expand'), findsOneWidget);

        await vm.undoLast();
        await tester.pumpAndSettle();
        expect(vm.steps.length, 1);
        expect(vm.steps.first.kind, 'induction');
        expect(vm.focusedBranchKey, '0.b0');
      },
    );

    testWidgets(
      'editing an earlier block uses snapshotBeforeStep (pre-step variables & assumptions)',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1400, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final vm = _createTestVm();
        addTearDown(vm.dispose);
        await vm.initialize();
        await vm.openLevel(packId: 'nng4', worldId: 'tutorial', levelId: 1);

        await tester.pumpWidget(ProofScratchApp(viewModel: vm));
        await tester.pumpAndSettle();

        // Add 2 steps: step 0 is `symm`, step 1 is `simp_add`.
        // Active (live) snapshot after step 1 contains `h_later`, whereas
        // snapshotBeforeStep('0') only has initial assumption `h`.
        await vm.appendBlock(const StepNode(uid: 's0', kind: 'symm'));
        await vm.appendBlock(const StepNode(uid: 's1', kind: 'simp_add'));
        await tester.pumpAndSettle();
        expect(
          vm.activeSnapshot.assumptions.any((a) => a.name == 'h_later'),
          isTrue,
        );

        // Open `+ at h` inline target picker on step 0 (first `+ at h` pill in ProofStackWidget)
        final firstAtPill = find
            .descendant(
              of: find.byType(ProofStackWidget),
              matching: find.text('+ at h'),
            )
            .first;
        await tester.tap(firstAtPill);
        await tester.pumpAndSettle();

        // Pre-step scope for step 0 shows `at h` and MUST NOT show post-step `at h_later`
        final dialog = find.byType(AlertDialog);
        expect(
          find.descendant(of: dialog, matching: find.text('at h')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: dialog, matching: find.text('at h_later')),
          findsNothing,
        );
        expect(find.text('Cancel'), findsOneWidget);
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();

        // Open `+ at h` on step 1 -> pre-step scope is after step 0 (`h_step0`), not `h_later`
        final secondAtPill = find
            .descendant(
              of: find.byType(ProofStackWidget),
              matching: find.text('+ at h'),
            )
            .last;
        await tester.tap(secondAtPill);
        await tester.pumpAndSettle();
        expect(
          find.descendant(of: dialog, matching: find.text('at h_step0')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: dialog, matching: find.text('at h_later')),
          findsNothing,
        );
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();
      },
    );

    testWidgets(
      'TermInputDialog validates intro/have/exact/+ arg, search filters assumptions & rules, and menu dialogs render cleanly',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1400, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final backend = _FakeBackend(manyRules: true);
        final vm = _createTestVm(backend: backend);
        addTearDown(vm.dispose);
        await vm.initialize();
        await vm.openLevel(packId: 'nng4', worldId: 'tutorial', levelId: 1);

        await tester.pumpWidget(ProofScratchApp(viewModel: vm));
        await tester.pumpAndSettle();

        // Block Tray search filters BOTH assumptions AND unlocked theorems
        final searchField = find.descendant(
          of: find.byType(BlockPaletteWidget),
          matching: find.byType(TextField),
        );
        expect(searchField, findsOneWidget);
        await tester.enterText(searchField, 'mul_zero');
        await tester.pumpAndSettle();
        expect(find.text('From Your Assumptions'), findsNothing);
        expect(find.textContaining('mul_zero'), findsOneWidget);
        await tester.enterText(searchField, '');
        await tester.pumpAndSettle();

        final paletteScroll = find.descendant(
          of: find.descendant(
            of: find.byType(BlockPaletteWidget),
            matching: find.byType(ListView),
          ),
          matching: find.byType(Scrollable),
        );

        // 1. intro binderOnlyMode rejects reserved keyword `rfl`, accepts `k`
        await _scrollAndTap(tester, find.text('intro [x]'), paletteScroll);
        final introField = find.descendant(
          of: find.byType(AlertDialog),
          matching: find.byType(TextField),
        );
        await tester.enterText(introField.last, 'rfl');
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<FilledButton>(
                find.widgetWithText(FilledButton, 'Add Block'),
              )
              .onPressed,
          isNull,
        );
        await tester.enterText(introField.last, 'k');
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(FilledButton, 'Add Block'));
        await tester.pumpAndSettle();
        expect(vm.steps.last.kind, 'intro');
        expect(vm.steps.last.name, 'k');

        // 2. have validates binder name (`_bad` disabled, `h1` + `add_zero x` accepted)
        await _scrollAndTap(
          tester,
          find.text('have [h := ...]'),
          paletteScroll,
        );
        final haveFields = find.descendant(
          of: find.byType(AlertDialog),
          matching: find.byType(TextField),
        );
        await tester.enterText(haveFields.at(0), '_bad');
        await tester.enterText(haveFields.at(1), 'add_zero x');
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<FilledButton>(
                find.widgetWithText(FilledButton, 'Add Block'),
              )
              .onPressed,
          isNull,
        );
        await tester.enterText(haveFields.at(0), 'h1');
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(FilledButton, 'Add Block'));
        await tester.pumpAndSettle();
        expect(vm.steps.last.kind, 'have');
        expect(vm.steps.last.name, 'h1');

        // 3. rw + arg multi-arg parsing
        await _scrollAndTap(
          tester,
          find.text('+ arg').first,
          paletteScroll,
        );
        final argField = find.descendant(
          of: find.byType(AlertDialog),
          matching: find.byType(TextField),
        );
        await tester.enterText(argField.first, '(x + 0) x');
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(FilledButton, 'Add Block'));
        await tester.pumpAndSettle();
        expect(vm.steps.last.kind, 'rw');
        expect(vm.steps.last.args.length, 2);

        // 4. exact dialog starts empty so tapping chip `h` inserts clean `h` (not `h h`)
        await _scrollAndTap(
          tester,
          find.text('exact [...]'),
          paletteScroll,
          delta: -300,
        );
        await tester.pumpAndSettle();
        final hChip = find.descendant(
          of: find.byType(AlertDialog),
          matching: find.widgetWithText(ActionChip, 'h'),
        );
        await tester.tap(hChip);
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(FilledButton, 'Add Block'));
        await tester.pumpAndSettle();
        expect(vm.steps.last.kind, 'exact');
        expect(vm.steps.last.expr?.format(), 'h');

        // 5. Dialogs: Peek Lean (canvas toolbar), Guide (AppBar), Report a Bug & Credits (More menu)
        await tester.tap(find.text('Peek Lean'));
        await tester.pumpAndSettle();
        expect(find.textContaining('import ProofScratch'), findsOneWidget);
        await tester.tap(find.text('Close'));
        await tester.pumpAndSettle();

        await tester.tap(find.byTooltip('Guide'));
        await tester.pumpAndSettle();
        expect(find.text('Notation & Controls Guide'), findsOneWidget);
        await tester.tap(find.text('Got it'));
        await tester.pumpAndSettle();

        await tester.tap(find.byTooltip('More'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Report a Bug'));
        await tester.pumpAndSettle();
        expect(find.text('Report a Bug'), findsOneWidget);
        expect(
          find.textContaining('ProofScratch/issues'),
          findsOneWidget,
        );
        await tester.tap(find.text('Close'));
        await tester.pumpAndSettle();

        await tester.tap(find.byTooltip('More'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Credits & License'));
        await tester.pumpAndSettle();
        expect(find.textContaining('Apache-2.0'), findsAtLeastNWidgets(1));
        expect(find.textContaining('Mohammad Pedramfar'), findsOneWidget);
        expect(find.textContaining('Mark Fischer'), findsOneWidget);
        expect(find.textContaining('Colleen Robles'), findsOneWidget);
        expect(find.textContaining('Scratch Foundation'), findsOneWidget);
        expect(find.text('View Licenses'), findsOneWidget);
        await tester.tap(find.text('Close'));
        await tester.pumpAndSettle();

        registerBundledLicenses();
        final dejavuEntries = await tester.runAsync(
          () => LicenseRegistry.licenses
              .where((entry) => entry.packages.contains('dejavu_fonts'))
              .toList(),
        );
        expect(dejavuEntries, isNotNull);
        expect(dejavuEntries!, isNotEmpty);
        final dejavuText =
            dejavuEntries.first.paragraphs.map((p) => p.text).join('\n');
        expect(dejavuText, contains('Bitstream Vera'));
      },
    );

    testWidgets(
      'Step inspection, Escape shortcut, pure simplification badge without ⌫, error Retry, and corruption banner work',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1400, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final backend = _FakeBackend(simulatePureSimplification: true);
        final vm = _createTestVm(
          backend: backend,
          storage: _MemoryStorage(simulateCorruption: true),
        );
        addTearDown(vm.dispose);
        await vm.initialize();
        await vm.openLevel(packId: 'nng4', worldId: 'tutorial', levelId: 1);

        await tester.pumpWidget(ProofScratchApp(viewModel: vm));
        await tester.pumpAndSettle();

        // Corruption MaterialBanner renders and dismisses cleanly
        expect(find.byType(MaterialBanner), findsOneWidget);
        await tester.tap(find.text('Dismiss'));
        await tester.pumpAndSettle();
        expect(find.byType(MaterialBanner), findsNothing);

        // Snap a block -> pure simplification shows Simplified badge with zero ⌫ glyph
        final paletteScroll = find.descendant(
          of: find.descendant(
            of: find.byType(BlockPaletteWidget),
            matching: find.byType(ListView),
          ),
          matching: find.byType(Scrollable),
        );
        await _scrollAndTap(tester, find.text('symm'), paletteScroll);
        expect(find.text('Simplified'), findsOneWidget);
        expect(find.textContaining('⌫'), findsNothing);

        // Tap block to inspect step -> Escape clears inspection cleanly
        await tester.tap(find.text('symm').last);
        await tester.pumpAndSettle();
        expect(find.textContaining('Inspecting step #1'), findsOneWidget);
        await tester.sendKeyDownEvent(LogicalKeyboardKey.escape);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(find.textContaining('Inspecting step #1'), findsNothing);

        // Re-select and exit via Live button
        await tester.tap(find.text('symm').last);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Live'));
        await tester.pumpAndSettle();
        expect(find.textContaining('Inspecting step #1'), findsNothing);

        // Trigger simulated eval error -> verify Retry button re-evaluates cleanly
        backend.failNextEval = true;
        final callsBefore = backend.evalCalls;
        await _scrollAndTap(
          tester,
          find.text('rfl'),
          paletteScroll,
          delta: -200,
        );
        expect(
          find.textContaining('Simulated network timeout'),
          findsOneWidget,
        );
        await tester.tap(
          find.descendant(
            of: find.byType(StatePanelWidget),
            matching: find.widgetWithText(OutlinedButton, 'Retry'),
          ),
        );
        await tester.pumpAndSettle();
        expect(backend.evalCalls, greaterThan(callsBefore + 1));
        expect(find.text('Level Proved'), findsOneWidget);
      },
    );

    testWidgets(
      'zero overflow on 360x800, 800x900, and 1020x800 across 5-pack Hub, World Map, Studio, and Setup Screen',
      (WidgetTester tester) async {
        final semanticsHandle = tester.ensureSemantics();
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        try {
          for (final size in const [
            Size(360, 800),
            Size(800, 900),
            Size(1020, 800),
          ]) {
            tester.view.physicalSize = size;
            tester.view.devicePixelRatio = 1.0;

            final vm = _createTestVm(
              backend: _FakeBackend(multiPack: true),
              supportsLocal: true,
            );
            addTearDown(vm.dispose);
            await vm.initialize();
            await tester.pumpWidget(
              ProofScratchApp(key: ValueKey(size), viewModel: vm),
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);

            // Hub Semantics & math emblems check
            final hubCardSemantics = tester.getSemantics(
              find.text('Natural Number Game 4'),
            );
            expect(hubCardSemantics.label, contains('Natural Number Game 4'));
            expect(find.text('⟨·,·⟩'), findsOneWidget);

            // Boss WorldMapView (long boss title on 360x800!)
            vm.openPack('nng4');
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
            final bossPillSemantics = tester.getSemantics(
              find.textContaining('The Grand Associativity'),
            );
            expect(
              bossPillSemantics.label,
              contains('The Grand Associativity'),
            );

            // LevelStudioView across mobile, tablet, and compact desktop
            await vm.openLevel(packId: 'nng4', worldId: 'tutorial', levelId: 1);
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);

            if (size.width == 360) {
              // Mobile tray copy does not falsely promise cross-tab drag
              expect(find.text('Tap a block to add it.'), findsOneWidget);
            } else if (size.width == 800) {
              // Tablet goal banner is visible and tapping switches to Lean State tab
              final goalBanner =
                  find.textContaining('⊢ 37 * x + q = 37 * x + q');
              expect(goalBanner, findsOneWidget);
              await tester.tap(goalBanner);
              await tester.pumpAndSettle();
              expect(find.byType(StatePanelWidget), findsOneWidget);
            } else if (size.width == 1020) {
              // Compact desktop leaves roomy >= 450px proof canvas
              final canvasSize = tester.getSize(find.byType(ProofStackWidget));
              expect(canvasSize.width, greaterThanOrEqualTo(450));
            }

            // SetupScreen with supportsLocal: true across all widths
            vm.openSetup();
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
          }
        } finally {
          semanticsHandle.dispose();
        }
      },
    );

    testWidgets(
      'Scratch drag-and-drop from Block Tray snaps into canvas & reorderBlockTo preserves order',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1400, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final vm = _createTestVm();
        addTearDown(vm.dispose);
        await vm.initialize();
        await vm.openLevel(packId: 'nng4', worldId: 'tutorial', levelId: 1);

        await tester.pumpWidget(ProofScratchApp(viewModel: vm));
        await tester.pumpAndSettle();

        // Drag `rfl` from BlockPaletteWidget onto the active snap target in ProofStackWidget
        final rflTile = find.descendant(
          of: find.byType(BlockPaletteWidget),
          matching: find.text('rfl'),
        );
        final snapTarget = find.text('Drop or select a block to add here');
        expect(rflTile, findsOneWidget);
        expect(snapTarget, findsOneWidget);

        final gesture = await tester.startGesture(tester.getCenter(rflTile));
        await tester.pump();
        await gesture.moveTo(tester.getCenter(snapTarget));
        await tester.pump();
        await gesture.up();
        await tester.pumpAndSettle();

        expect(vm.steps.length, 1);
        expect(vm.steps.first.kind, 'rfl');
        expect(find.text('Level Proved'), findsOneWidget);

        // Verify programmatic insertBlockAt & whole-block drag reorder on canvas
        await vm.retryLevel();
        await vm.insertBlockAt(
          '',
          0,
          StepNode(uid: TreeOps.nextUid(), kind: 'symm'),
        );
        await vm.insertBlockAt(
          '',
          1,
          StepNode(uid: TreeOps.nextUid(), kind: 'simp_add'),
        );
        await tester.pumpAndSettle();
        expect(vm.steps.map((s) => s.kind).toList(), ['symm', 'simp_add']);

        // Drag second block body onto top half of first block -> reorders cleanly
        final secondBlock = find.descendant(
          of: find.byType(ProofStackWidget),
          matching: find.text('simp_add'),
        );
        final firstBlock = find.descendant(
          of: find.byType(ProofStackWidget),
          matching: find.text('symm'),
        );
        final firstRect = tester.getRect(firstBlock);
        final drag = await tester.startGesture(tester.getCenter(secondBlock));
        await tester.pump();
        await drag.moveTo(Offset(firstRect.center.dx, firstRect.top + 2));
        await tester.pump();
        await drag.up();
        await tester.pumpAndSettle();
        expect(vm.steps.map((s) => s.kind).toList(), ['simp_add', 'symm']);
      },
    );

    testWidgets(
      'segmented Forward/Reverse toggle, solved-state collapse, and scoped AppBar rebuilds work cleanly',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1400, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final vm = _createTestVm();
        addTearDown(vm.dispose);
        await vm.initialize();
        await vm.openLevel(packId: 'nng4', worldId: 'tutorial', levelId: 1);

        await tester.pumpWidget(ProofScratchApp(viewModel: vm));
        await tester.pumpAndSettle();

        // Track chromeListenable & screenListenable notifications during workspace-only edits
        var chromeNotifications = 0;
        var screenNotifications = 0;
        void onChrome() => chromeNotifications++;
        void onScreen() => screenNotifications++;
        vm.chromeListenable.addListener(onChrome);
        vm.screenListenable.addListener(onScreen);
        addTearDown(() {
          vm.chromeListenable.removeListener(onChrome);
          vm.screenListenable.removeListener(onScreen);
        });

        // SegmentedButton toggles rewrite direction without rebuilding AppBar/Scaffold chrome
        final paletteScroll = find.descendant(
          of: find.descendant(
            of: find.byType(BlockPaletteWidget),
            matching: find.byType(ListView),
          ),
          matching: find.byType(Scrollable),
        );
        await _scrollAndTap(tester, find.text('← Reverse'), paletteScroll);
        expect(vm.rewriteReverse, isTrue);
        expect(find.byType(SegmentedButton<bool>), findsOneWidget);
        expect(chromeNotifications, 0);
        expect(screenNotifications, 0);

        // Solve level: empty Objects / Assumptions / Goal cards collapse into an inspection tip
        await _scrollAndTap(
          tester,
          find.text('rfl'),
          paletteScroll,
          delta: -200,
        );
        expect(find.text('Level Proved'), findsOneWidget);
        expect(find.text('None in scope'), findsNothing);
        expect(find.text('No assumptions yet'), findsNothing);
        expect(
          find.textContaining('Click any block on the canvas to inspect'),
          findsOneWidget,
        );
        expect(chromeNotifications, 0);
        expect(screenNotifications, 0);

        // Verify zero overflow on narrow tablet (800px) with SegmentedButton in 280px palette
        tester.view.physicalSize = const Size(800, 900);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      },
    );
  });
}
