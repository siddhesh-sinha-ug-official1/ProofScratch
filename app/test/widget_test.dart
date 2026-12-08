import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:proofscratch_app/data/repositories/proof_repository.dart';
import 'package:proofscratch_app/data/services/proof_backend.dart';
import 'package:proofscratch_app/data/services/storage_service.dart';
import 'package:proofscratch_app/domain/models/backend_config.dart';
import 'package:proofscratch_app/domain/models/game_models.dart';
import 'package:proofscratch_app/domain/models/step_node.dart';
import 'package:proofscratch_app/main.dart';
import 'package:proofscratch_app/ui/features/workspace/view_models/proof_app_view_model.dart';
import 'package:proofscratch_app/ui/features/workspace/views/block_palette_widget.dart';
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
  Future<PacksResponse> fetchPacks() async => const PacksResponse(
        leanVersion: '4.33.1',
        packs: [
          GamePack(
            id: 'nng4',
            title: 'Natural Number Game 4',
            subtitle: 'Peano arithmetic with Scratch blocks.',
            openNamespaces: ['NNG'],
            operators: ['+', '*', '^', 'succ'],
            rules: [
              RuleMeta(
                id: 'add_zero',
                label: 'Zero Identity',
                statement: 'a + 0 = a',
                arity: 1,
                category: 'theorem',
              ),
            ],
            worlds: [
              WorldMeta(
                id: 'tutorial',
                title: 'Tutorial World',
                shortTitle: 'Tutorial',
                description: 'Learn rfl and rw.',
                icon: '🧭',
                tier: 0,
                requires: [],
                levels: [
                  LevelMeta(
                    packId: 'nng4',
                    worldId: 'tutorial',
                    id: 1,
                    slug: 'L1',
                    title: 'The rfl tactic',
                    subtitle: 'Prove 37 * x + q = 37 * x + q',
                    isBoss: false,
                    allowedTactics: [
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
                    allowedRules: ['add_zero'],
                    allowReverse: true,
                    allowArgs: true,
                    allowAtHyp: true,
                    allowOcc: true,
                    requireReverse: false,
                    requireArg: false,
                    unlockBanner: 'Unlocked all core tactics!',
                    hint: 'Click rfl to finish!',
                    leanTheoremHeader:
                        'theorem L1 (x q : ℕ) (h : x = q) : 37 * x + q = 37 * x + q := by',
                    initial: StateSnapshot(
                      objects: [ObjectItem(name: 'x', type: 'ℕ')],
                      assumptions: [AssumptionItem(name: 'h', prop: 'x = q')],
                      goals: ['37 * x + q = 37 * x + q'],
                    ),
                  ),
                  LevelMeta(
                    packId: 'nng4',
                    worldId: 'tutorial',
                    id: 2,
                    slug: 'L2',
                    title:
                        'The Grand Associativity and Commutativity Boss Challenge',
                    subtitle:
                        'Boss level testing narrow-screen overflow handling',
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
          ),
        ],
      );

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
        current: solved
            ? StateSnapshot.empty
            : const StateSnapshot(
                objects: [ObjectItem(name: 'x', type: 'ℕ')],
                assumptions: [AssumptionItem(name: 'h', prop: 'x = q')],
                goals: ['37 * x + q = 37 * x + q'],
              ),
        prevGoal: null,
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
          state: const StateSnapshot(
            objects: [ObjectItem(name: 'x', type: 'ℕ')],
            assumptions: [AssumptionItem(name: 'h', prop: 'q = x')],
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
      goals: solved ? const [] : const ['37 * x + q = 37 * x + q'],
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

        expect(find.text('Natural Number Game 4'), findsOneWidget);
        await tester.tap(find.text('Open World Map'));
        await tester.pumpAndSettle();

        expect(find.text('Tutorial World'), findsOneWidget);
        await tester.tap(find.text('L1 The rfl tactic'));
        await tester.pumpAndSettle();

        // Verify tactics render in Block Tray
        expect(find.text('trivial'), findsOneWidget);
        expect(find.text('contradiction'), findsOneWidget);

        // Select `at h` target and tap `symm at h`
        await tester.tap(find.text('at h'));
        await tester.pumpAndSettle();
        final paletteScroll = find.descendant(
          of: find.byType(BlockPaletteWidget),
          matching: find.byType(Scrollable),
        );
        await _scrollAndTap(tester, find.text('symm at h'), paletteScroll);
        expect(backend.lastEvaluatedSteps.first.kind, 'symm');
        expect(backend.lastEvaluatedSteps.first.target, 'h');

        // Snap `rfl` to solve level
        await _scrollAndTap(
          tester,
          find.text('rfl'),
          paletteScroll,
          delta: -200,
        );
        expect(find.text('Level Proved!'), findsOneWidget);
        expect(vm.solvedKeys.contains('nng4/tutorial/1'), isTrue);

        // Keyboard Ctrl+Z Undo & Ctrl+Y Redo hosted on LevelStudioView root Focus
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

        // Re-opening level restores persisted proof blocks
        vm.openWorldMap();
        await tester.pumpAndSettle();
        await vm.openLevel(packId: 'nng4', worldId: 'tutorial', levelId: 1);
        await tester.pumpAndSettle();
        expect(vm.steps.length, 2);
      },
    );

    testWidgets(
      'flat 1-branch cases displays StepSnap.comment; induction undo preserves sibling',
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

        // Clear and test `induction x` + solve Base Case -> auto-focuses Step -> Undo preserves induction
        await vm.retryLevel();
        await tester.pumpAndSettle();

        await tester.tap(find.text('induction [n]'));
        await tester.pumpAndSettle();
        expect(find.text('Base Case (0)'), findsAtLeastNWidgets(1));
        expect(find.text('Inductive Step (succ d)'), findsOneWidget);

        await tester.tap(find.text('rfl'));
        await tester.pumpAndSettle();
        expect(vm.focusedBranchKey, '0.b1');

        await vm.undoLast();
        await tester.pumpAndSettle();
        expect(vm.steps.length, 1);
        expect(vm.steps.first.kind, 'induction');
        expect(vm.focusedBranchKey, '0.b0');
      },
    );

    testWidgets(
      'TermInputDialog validates intro/have/exact/+ arg and dialogs render cleanly',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1400, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final backend = _FakeBackend();
        final vm = _createTestVm(backend: backend);
        addTearDown(vm.dispose);
        await vm.initialize();
        await vm.openLevel(packId: 'nng4', worldId: 'tutorial', levelId: 1);

        await tester.pumpWidget(ProofScratchApp(viewModel: vm));
        await tester.pumpAndSettle();

        final paletteScroll = find.descendant(
          of: find.byType(BlockPaletteWidget),
          matching: find.byType(Scrollable),
        );

        // 1. intro binderOnlyMode rejects reserved keyword `rfl`, accepts `k`
        await _scrollAndTap(tester, find.text('intro [x]'), paletteScroll);
        await tester.enterText(find.byType(TextField).last, 'rfl');
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<FilledButton>(
                find.widgetWithText(FilledButton, 'Snap Block'),
              )
              .onPressed,
          isNull,
        );
        await tester.enterText(find.byType(TextField).last, 'k');
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(FilledButton, 'Snap Block'));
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
                find.widgetWithText(FilledButton, 'Snap Block'),
              )
              .onPressed,
          isNull,
        );
        await tester.enterText(haveFields.at(0), 'h1');
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(FilledButton, 'Snap Block'));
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
        await tester.tap(find.widgetWithText(FilledButton, 'Snap Block'));
        await tester.pumpAndSettle();
        expect(vm.steps.last.kind, 'rw');
        expect(vm.steps.last.args.length, 2);

        // 4. exact dialog
        await _scrollAndTap(
          tester,
          find.text('exact [...]'),
          paletteScroll,
          delta: -200,
        );
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(FilledButton, 'Snap Block'));
        await tester.pumpAndSettle();
        expect(vm.steps.last.kind, 'exact');

        // 5. Dialogs: Peek Lean, Guide, Bug, Credits
        await tester.tap(find.text('Peek Lean'));
        await tester.pumpAndSettle();
        expect(find.textContaining('import ProofScratch'), findsOneWidget);
        await tester.tap(find.text('Close'));
        await tester.pumpAndSettle();

        await tester.tap(find.text('Guide'));
        await tester.pumpAndSettle();
        expect(find.text('Notation & Controls Quick Guide'), findsOneWidget);
        await tester.tap(find.text('Got it!'));
        await tester.pumpAndSettle();

        await tester.tap(find.text('Bug'));
        await tester.pumpAndSettle();
        expect(find.text('Report a Bug (GitHub Ready)'), findsOneWidget);
        await tester.tap(find.text('Close'));
        await tester.pumpAndSettle();

        await tester.tap(find.byTooltip('Credits & License'));
        await tester.pumpAndSettle();
        expect(find.textContaining('Apache-2.0'), findsAtLeastNWidgets(1));
        expect(find.text('View Licenses'), findsOneWidget);
        await tester.tap(find.text('Close'));
        await tester.pumpAndSettle();
      },
    );

    testWidgets(
      'Time-Travel banner, error Retry button, and storageCorruptionWarning MaterialBanner work',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1400, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final backend = _FakeBackend();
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

        // Snap a block and tap it to activate Time-Travel banner
        final paletteScroll = find.descendant(
          of: find.byType(BlockPaletteWidget),
          matching: find.byType(Scrollable),
        );
        await _scrollAndTap(tester, find.text('symm'), paletteScroll);
        await tester.tap(find.text('symm').last);
        await tester.pumpAndSettle();
        expect(find.textContaining('Time-Travel: state after'), findsOneWidget);
        await tester.tap(find.text('Live'));
        await tester.pumpAndSettle();
        expect(find.textContaining('Time-Travel: state after'), findsNothing);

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
        expect(find.text('Level Proved!'), findsOneWidget);
      },
    );

    testWidgets(
      'zero overflow on 360x800 (incl. Local SetupScreen & Boss WorldMap) and 800x900 with Semantics',
      (WidgetTester tester) async {
        final semanticsHandle = tester.ensureSemantics();
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        try {
          for (final size in const [Size(360, 800), Size(800, 900)]) {
            tester.view.physicalSize = size;
            tester.view.devicePixelRatio = 1.0;

            final vm = _createTestVm(supportsLocal: true);
            addTearDown(vm.dispose);
            await vm.initialize();
            await tester.pumpWidget(
              ProofScratchApp(key: ValueKey(size), viewModel: vm),
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);

            // Hub Semantics check
            final hubCardSemantics = tester.getSemantics(
              find.text('Natural Number Game 4'),
            );
            expect(hubCardSemantics.label, contains('Natural Number Game 4'));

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

            // LevelStudioView on narrow phone & tablet
            await vm.openLevel(packId: 'nng4', worldId: 'tutorial', levelId: 1);
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
            // Tablet (800px) must keep Current Goal visible above Proof Blocks tab
            if (size.width == 800) {
              expect(
                find.textContaining('⊢ 37 * x + q = 37 * x + q'),
                findsOneWidget,
              );
            }

            // SetupScreen with supportsLocal: true on 360x800!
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
        final snapTarget = find.textContaining('Active snap target');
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
        expect(find.text('Level Proved!'), findsOneWidget);

        // Verify programmatic insertBlockAt & reorderBlockTo
        await vm.retryLevel();
        await vm.insertBlockAt(
          '',
          0,
          StepNode(uid: TreeOps.nextUid(), kind: 'symm'),
        );
        await vm.insertBlockAt(
          '',
          1,
          StepNode(uid: TreeOps.nextUid(), kind: 'rfl'),
        );
        expect(vm.steps.map((s) => s.kind).toList(), ['symm', 'rfl']);
        await vm.reorderBlockTo('1', '', 0);
        expect(vm.steps.map((s) => s.kind).toList(), ['rfl', 'symm']);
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
          of: find.byType(BlockPaletteWidget),
          matching: find.byType(Scrollable),
        );
        await _scrollAndTap(tester, find.text('← Reverse'), paletteScroll);
        expect(vm.rewriteReverse, isTrue);
        expect(find.byType(SegmentedButton<bool>), findsOneWidget);
        expect(chromeNotifications, 0);
        expect(screenNotifications, 0);

        // Solve level: empty Objects / Assumptions / Goal cards collapse into a clean Time-Travel tip
        await _scrollAndTap(
          tester,
          find.text('rfl'),
          paletteScroll,
          delta: -200,
        );
        expect(find.text('Level Proved!'), findsOneWidget);
        expect(find.text('None in scope'), findsNothing);
        expect(find.text('No assumptions yet'), findsNothing);
        expect(
          find.textContaining('Click any block on the canvas to time-travel'),
          findsOneWidget,
        );
        expect(chromeNotifications, 0);
        expect(screenNotifications, 0);

        // Verify zero overflow on narrow tablet (800px) with SegmentedButton in 290px palette
        tester.view.physicalSize = const Size(800, 900);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      },
    );
  });
}
