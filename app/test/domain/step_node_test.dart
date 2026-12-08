import 'package:flutter_test/flutter_test.dart';
import 'package:proofscratch_app/domain/models/game_models.dart';
import 'package:proofscratch_app/domain/models/step_node.dart';
import 'package:proofscratch_app/domain/services/branch_arity_sync.dart';
import 'package:proofscratch_app/ui/core/theme.dart';

void main() {
  group('TacticKind registry & UI cap mapping', () {
    test('registers exact 18 Lean tactics with accurate cap & target flags',
        () {
      expect(TacticKind.values.length, 18);
      expect(
        ScratchPalette.isFinishCapForKind(TacticKind.tryParse('rfl')),
        isTrue,
      );
      expect(
        ScratchPalette.isFinishCapForKind(TacticKind.tryParse('trivial')),
        isTrue,
      );
      expect(
        ScratchPalette.isFinishCapForKind(TacticKind.tryParse('contradiction')),
        isTrue,
      );
      expect(
        ScratchPalette.isFinishCapForKind(TacticKind.tryParse('exact')),
        isTrue,
      );
      expect(
        ScratchPalette.isFinishCapForKind(TacticKind.tryParse('decide')),
        isTrue,
      );
      expect(
        ScratchPalette.isFinishCapForKind(TacticKind.tryParse('simp_add')),
        isFalse,
      );
      expect(TacticKind.tryParse('simp_add')?.supportsAtHyp, isTrue);
      expect(TacticKind.tryParse('symm')?.supportsAtHyp, isTrue);
      expect(TacticKind.tryParse('contrapose')?.supportsAtHyp, isTrue);
      expect(TacticKind.tryParse('rw')?.supportsAtHyp, isTrue);
      expect(TacticKind.tryParse('tauto'), isNull);
      expect(TacticKind.tryParse('exfalso'), isNull);
      expect(TacticKind.tryParse('rcases'), isNull);
    });
  });

  group('SafeTerm & strict parser', () {
    test('parses valid math, set, linear algebra, and Greek expressions', () {
      final smul = SafeTerm.parse('0 • v');
      expect(smul, const SafeApp('•', [SafeAtom('0'), SafeAtom('v')]));
      expect(smul.format(), '0 • v');

      final setExpr = SafeTerm.parse('(A ∩ B) ∪ C');
      expect(setExpr.format(), '(A ∩ B) ∪ C');

      final greek = SafeTerm.parse('rhalf ε');
      expect(greek, const SafeApp('rhalf', [SafeAtom('ε')]));

      final applyMap = SafeTerm.parse('applyMap T (u + v)');
      expect(
        applyMap,
        const SafeApp('applyMap', [
          SafeAtom('T'),
          SafeApp('+', [SafeAtom('u'), SafeAtom('v')]),
        ]),
      );

      final maxCall = SafeTerm.parse('max N1 N2');
      expect(maxCall, const SafeApp('max', [SafeAtom('N1'), SafeAtom('N2')]));

      final pow = SafeTerm.parse('a ^ b ^ c');
      expect(
        pow,
        const SafeApp('^', [
          SafeAtom('a'),
          SafeApp('^', [SafeAtom('b'), SafeAtom('c')]),
        ]),
      );
    });

    test(
        'flattens curried applications and enforces unary minus vs power precedence',
        () {
      final curried = SafeTerm.parse('(f a) b');
      expect(curried, const SafeApp('f', [SafeAtom('a'), SafeAtom('b')]));

      final curried3 = SafeTerm.parse('((h a) b) c');
      expect(
        curried3,
        const SafeApp('h', [SafeAtom('a'), SafeAtom('b'), SafeAtom('c')]),
      );

      // -a ^ 2 parses as -(a ^ 2), never (-a) ^ 2
      final negPow = SafeTerm.parse('-a ^ 2');
      expect(
        negPow,
        const SafeApp('-', [
          SafeApp('^', [SafeAtom('a'), SafeAtom('2')]),
        ]),
      );
      expect(negPow.format(), '-(a ^ 2)');

      final parenNegPow = SafeTerm.parse('(-a) ^ 2');
      expect(
        parenNegPow,
        const SafeApp('^', [
          SafeApp('-', [SafeAtom('a')]),
          SafeAtom('2'),
        ]),
      );
    });

    test(
        'strictly rejects non-identifier heads, invalid tokens, and DoS limits',
        () {
      for (final bad in const [
        '(a + b',
        'a + b)',
        'Aᶜ',
        'a / 2',
        '0 1',
        '(0) 1',
        '(a + b) c',
        'a, b',
        '51', // exceeds maxNumericLit (50)
      ]) {
        expect(() => SafeTerm.parse(bad), throwsFormatException, reason: bad);
        expect(TreeOps.parseSimpleExpr(bad), isNull, reason: bad);
      }

      // Identifier length limit (64 ok, 65 rejected)
      final ok64 = 'a' * 64;
      final bad65 = 'a' * 65;
      expect(SafeTerm.parse(ok64), SafeAtom(ok64));
      expect(() => SafeTerm.parse(bad65), throwsFormatException);

      // Depth limit (> 5 rejected)
      expect(
        () => SafeTerm.parse('succ (succ (succ (succ (succ (succ 0)))))'),
        throwsFormatException,
      );

      // Node count limit (> 24 nodes rejected: 13 atoms + 12 '+' = 25 nodes)
      final tooManyNodes = List.filled(13, 'a').join(' + ');
      expect(() => SafeTerm.parse(tooManyNodes), throwsFormatException);
    });

    test(
        'isSafeUserBinder, SafeTerm.parse & fromJson enforce all Lean keywords and safe idents',
        () {
      expect(SafeTerm.reservedKeywords.length, 58);
      expect(SafeTerm.isSafeUserBinder('x'), isTrue);
      expect(SafeTerm.isSafeUserBinder('ε'), isTrue);
      expect(SafeTerm.isSafeUserBinder("h1'"), isTrue);
      expect(SafeTerm.isSafeUserBinder('a' * 64), isTrue);

      for (final bad in [
        '',
        '_x',
        '1x',
        'a b',
        'rfl',
        'sorry',
        'admit',
        'nomatch',
        'nofun',
        'opaque',
        'by',
        'theorem',
        'forall',
        'exists',
        'class',
        'instance',
        'structure',
        'inductive',
        'section',
        'end',
        'namespace',
        'open',
        'import',
        'calc',
        'syntax',
        'macro',
        'set_option',
        'at',
        'using',
        'mut',
        'return',
        'for',
        'while',
        'repeat',
        'try',
        'catch',
        'finally',
        'variable',
        'universe',
        'abbrev',
        'example',
        'Type',
        'Prop',
        'Sort',
        'true',
        'false',
        '\u037E', // Greek question mark (outside Ast.lean isGreekLetter)
        '\u03E2', // Coptic letter (outside Ast.lean isGreekLetter)
        'a' * 65,
      ]) {
        expect(SafeTerm.isSafeUserBinder(bad), isFalse, reason: bad);
      }

      // SafeTerm.parse rejects reserved keywords as atoms or heads
      for (final kw in const [
        'sorry',
        'admit',
        'rfl',
        'forall',
        'exists',
        'by',
        'let',
        'fun',
        'Type',
        'Prop',
        'sorry a',
        'f sorry',
      ]) {
        expect(() => SafeTerm.parse(kw), throwsFormatException, reason: kw);
      }

      // SafeTerm.fromJson validates identifiers, numbers, and heads
      expect(SafeTerm.fromJson('x'), const SafeAtom('x'));
      expect(SafeTerm.fromJson('42'), const SafeAtom('42'));
      expect(SafeTerm.fromJson('51'), isNull);
      expect(SafeTerm.fromJson('sorry'), isNull);
      expect(SafeTerm.fromJson('forall'), isNull);
      expect(SafeTerm.fromJson('bad ident!'), isNull);
      expect(SafeTerm.fromJson({'atom': 'admit'}), isNull);
      expect(
          SafeTerm.fromJson({
            'head': 'sorry',
            'args': ['a']
          }),
          isNull);
      expect(
          SafeTerm.fromJson({
            'head': 'a b',
            'args': ['a']
          }),
          isNull);
      expect(
        SafeTerm.fromJson({
          'op': '+',
          'args': ['a', 'b']
        }),
        const SafeApp('+', [SafeAtom('a'), SafeAtom('b')]),
      );
    });

    test('parseArgList preserves parenthesized multi-argument expressions', () {
      final args = TreeOps.parseArgList('(b ^ d) a b');
      expect(args, isNotNull);
      expect(args!.length, 3);
      expect(args[0].format(parenthesize: true), '(b ^ d)');
      expect(args[1].format(), 'a');
      expect(args[2].format(), 'b');

      expect(TreeOps.parseArgList('(a * a) (a * b)')?.length, 2);
      expect(TreeOps.parseArgList('((a + b) c'), isNull);
      expect(TreeOps.parseArgList('a / 2 b'), isNull);
      expect(TreeOps.parseArgList('(a + b) c')?[0], isA<SafeApp>());
    });
  });

  group('StepNode equality, copyWith & safe legacy fromJson', () {
    test('supports value equality, clear flags, and omits empty rule in toJson',
        () {
      const n1 = StepNode(
        uid: 's_1',
        kind: 'rw',
        rule: 'add_zero',
        target: 'h',
        name: 'x',
      );
      const n2 = StepNode(
        uid: 's_1',
        kind: 'rw',
        rule: 'add_zero',
        target: 'h',
        name: 'x',
      );
      expect(n1, equals(n2));
      expect(n1.hashCode, equals(n2.hashCode));

      final cleared = n1.copyWith(
        clearRule: true,
        clearTarget: true,
        clearName: true,
      );
      expect(cleared.rule, isNull);
      expect(cleared.target, '');
      expect(cleared.name, '');
      expect(cleared.toJson().containsKey('rule'), isFalse);
    });

    test('normalizes legacy JSON shapes and returns null for corrupt nodes',
        () {
      final legacySimple = StepNode.fromJson({
        'uid': 'u1',
        'kind': 'simple',
        'op': 'rfl',
      });
      expect(legacySimple?.kind, 'rfl');

      final legacyTerm = StepNode.fromJson({
        'uid': 'u2',
        'kind': 'term_tac',
        'op': 'exact',
        'expr': 'h',
      });
      expect(legacyTerm?.kind, 'exact');
      expect(legacyTerm?.expr, const SafeAtom('h'));

      final legacyNth = StepNode.fromJson({
        'uid': 'u3',
        'kind': 'nth_rewrite',
        'rule': 'add_comm',
        'occ': 2,
      });
      expect(legacyNth?.kind, 'rw');
      expect(legacyNth?.occ, 2);

      // Malformed / unknown tactics return null instead of throwing
      expect(StepNode.fromJson({'kind': 'unknown_tactic'}), isNull);
      expect(StepNode.fromJson({'kind': 123}), isNull);
      expect(StepNode.fromJson('not_a_map'), isNull);
    });
  });

  group('TreeOps mutations, deterministic UIDs & index-safe rewriting', () {
    test('generates deterministic sequential UIDs and seeds past loaded nodes',
        () {
      TreeOps.resetUidCounterForTesting();
      expect(TreeOps.nextUid(), 's_1');
      expect(TreeOps.nextUid(), 's_2');
      expect(TreeOps.nextUid(), 's_3');

      TreeOps.seedUidFromNodes(const [
        StepNode(
          uid: 's_10',
          kind: 'induction',
          target: 'n',
          branches: [
            [StepNode(uid: 's_25', kind: 'rfl')],
            [StepNode(uid: 'custom_id', kind: 'symm')],
          ],
        ),
      ]);
      expect(TreeOps.nextUid(), 's_26');
    });

    test('insertStepAt, moveStep, and JSON round-trip work cleanly', () {
      const a = StepNode(uid: 'a', kind: 'intro', name: 'x');
      const b = StepNode(uid: 'b', kind: 'rw', rule: 'add_zero');
      const c = StepNode(uid: 'c', kind: 'rfl');

      var tree = TreeOps.appendStepAtBranch(const [], '', a);
      tree = TreeOps.appendStepAtBranch(tree, '', c);
      tree = TreeOps.insertStepAt(tree, '', 1, b);
      expect(tree.map((s) => s.uid).toList(), ['a', 'b', 'c']);

      tree = TreeOps.moveStep(tree, '', 1, 0);
      expect(tree.map((s) => s.uid).toList(), ['b', 'a', 'c']);

      final roundTripped = StepNode.fromJson(tree.first.toJson());
      expect(roundTripped, equals(tree.first));
    });

    test(
        'rewriteFocusAfterRemove and rewriteStepKeyAfterRemove stay index-safe',
        () {
      expect(TreeOps.rewriteFocusAfterRemove('0.b1.0.b0', '0'), '');
      expect(TreeOps.rewriteFocusAfterRemove('1.b0.0.b1', '1.b0.0'), '1.b0');
      expect(TreeOps.rewriteFocusAfterRemove('2.b1', '0'), '1.b1');
      expect(
        TreeOps.rewriteFocusAfterRemove('0.b1.2.b0', '0.b1.0'),
        '0.b1.1.b0',
      );
      expect(TreeOps.rewriteFocusAfterRemove('0.b1', '2'), '0.b1');

      expect(TreeOps.rewriteStepKeyAfterRemove('0', '0'), isNull);
      expect(TreeOps.rewriteStepKeyAfterRemove('2', '0'), '1');
      expect(TreeOps.rewriteStepKeyAfterRemove('0.b1.3', '0.b1.1'), '0.b1.2');
      expect(TreeOps.rewriteStepKeyAfterRemove('0.b0.1', '0'), isNull);
    });

    test('rewriteExpandedAfterMutation shifts expanded solved branch keys', () {
      final initial = {'1.b0', '0.b1.2.b0'};

      final afterInsert = TreeOps.rewriteExpandedAfterMutation(
        initial,
        '',
        insertedAt: 1,
      );
      expect(afterInsert, {'2.b0', '0.b1.2.b0'});

      final afterRemove = TreeOps.rewriteExpandedAfterMutation(
        {'0.b0', '1.b0', '2.b1'},
        '',
        removedAt: 1,
      );
      expect(afterRemove, {'0.b0', '1.b1'});

      final afterMove = TreeOps.rewriteExpandedAfterMutation(
        {'0.b0', '2.b1'},
        '',
        movedFrom: 2,
        movedTo: 0,
      );
      expect(afterMove, {'1.b0', '0.b1'});
    });
  });

  group('BranchAritySync non-destructive branch reconciliation', () {
    EvalResponse makeEval({
      required Map<String, StepSnap> snaps,
      List<TreeError> errors = const [],
    }) =>
        EvalResponse(
          ok: true,
          packId: 'nng4',
          worldId: 'tutorial',
          levelId: 1,
          initial: StateSnapshot.empty,
          branches: const {},
          stepSnapshots: snaps,
          goals: const [],
          errors: errors,
          sorryCount: 0,
          kernelVerified: false,
          leanSolved: false,
          solved: false,
          masteryNudge: null,
          leanTheoremHeader: '',
          leanProofLines: const [],
        );

    test(
        'preserves non-empty nested branches on transient errors and arity shrink',
        () {
      const populatedCases = StepNode(
        uid: 's_1',
        kind: 'cases',
        target: 'h',
        branches: [
          [StepNode(uid: 's_2', kind: 'rfl')],
          [StepNode(uid: 's_3', kind: 'symm')],
        ],
      );

      // 1. Transient error returning empty childBranchKeys must NOT wipe branches
      final afterEmpty = BranchAritySync.sync(
        const [populatedCases],
        makeEval(
          snaps: const {
            '0': StepSnap(
              stepKey: '0',
              stepIndex: 0,
              leanLine: 'cases h',
              childBranchKeys: [],
              state: StateSnapshot.empty,
            ),
          },
        ),
      );
      expect(afterEmpty.first.branches.length, 2);
      expect(afterEmpty.first.branches[0].single.uid, 's_2');
      expect(afterEmpty.first.branches[1].single.uid, 's_3');

      // 2. Temporary arity shrink from 2 -> 1 must NOT drop non-empty branch 1
      final afterShrink = BranchAritySync.sync(
        const [populatedCases],
        makeEval(
          snaps: const {
            '0': StepSnap(
              stepKey: '0',
              stepIndex: 0,
              leanLine: 'cases h',
              childBranchKeys: ['0.b0'],
              state: StateSnapshot.empty,
            ),
          },
        ),
      );
      expect(afterShrink.first.branches.length, 2);
      expect(afterShrink.first.branches[1].single.uid, 's_3');

      // 3. All-empty placeholder branches on flat cases still collapse cleanly
      const emptyCases = StepNode(
        uid: 's_4',
        kind: 'cases',
        target: 'h',
        branches: [<StepNode>[], <StepNode>[]],
      );
      final afterFlat = BranchAritySync.sync(
        const [emptyCases],
        makeEval(
          snaps: const {
            '0': StepSnap(
              stepKey: '0',
              stepIndex: 0,
              leanLine: 'have ⟨c, hc⟩ := h',
              childBranchKeys: [],
              state: StateSnapshot.empty,
            ),
          },
        ),
      );
      expect(afterFlat.first.branches, isEmpty);

      // 4. Pads missing branches when arity grows
      final afterGrow = BranchAritySync.sync(
        const [StepNode(uid: 's_5', kind: 'cases', target: 'h')],
        makeEval(
          snaps: const {
            '0': StepSnap(
              stepKey: '0',
              stepIndex: 0,
              leanLine: 'cases h',
              childBranchKeys: ['0.b0', '0.b1'],
              state: StateSnapshot.empty,
            ),
          },
        ),
      );
      expect(afterGrow.first.branches.length, 2);
    });
  });
}
