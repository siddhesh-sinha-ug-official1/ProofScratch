import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:proofscratch_app/ui/core/goal_diff.dart';
import 'package:proofscratch_app/ui/features/workspace/views/state_panel_widget.dart';

void main() {
  group('Goal diff segments & summaries', () {
    test('highlights exact changed spans on a standard rewrite using TextSpans',
        () {
      final summary = computeGoalDiff(
        previous: '2 * y = 2 * (x + 7)',
        current: '2 * (x + 7) = 2 * (x + 7)',
      );
      expect(summary.hasAddedTokens, isTrue);
      expect(summary.wasPureSimplification, isFalse);
      expect(
        summary.segments.any((s) => s.changed && s.text.contains('x + 7')),
        isTrue,
      );
      expect(summary.segments.any((s) => s.isDeletionMarker), isFalse);
      expect(
        summary.segments.map((s) => s.text).join(),
        '2 * (x + 7) = 2 * (x + 7)',
      );

      final spans = buildGoalDiffSpans(
        previous: '2 * y = 2 * (x + 7)',
        current: '2 * (x + 7) = 2 * (x + 7)',
      );
      expect(spans.every((s) => s is TextSpan), isTrue);
      expect(
        spans.cast<TextSpan>().map((s) => s.text ?? '').join(),
        '2 * (x + 7) = 2 * (x + 7)',
      );
    });

    test(
        'reports pure simplification cleanly via GoalDiffSummary with TextSpan-only spans',
        () {
      final summary = computeGoalDiff(
        previous: 'a + 0 = a',
        current: 'a = a',
      );
      expect(summary.wasPureSimplification, isTrue);
      expect(summary.hasAddedTokens, isFalse);
      expect(summary.deletedTokens, const ['+', '0']);
      expect(summary.deletionSites, const [2]);
      expect(summary.segments, const [DiffSegment('a = a', changed: false)]);

      final spans = buildGoalDiffSpans(
        previous: 'a + 0 = a',
        current: 'a = a',
      );
      expect(spans.length, 1);
      expect(spans.single, isA<TextSpan>());
      expect((spans.single as TextSpan).text, 'a = a');
    });

    test('never fires false deletion or change on whitespace-only edits', () {
      final summary = computeGoalDiff(
        previous: 'a  +  0  =  a',
        current: 'a + 0 = a',
      );
      expect(summary.hasChanges, isFalse);
      expect(summary.wasPureSimplification, isFalse);
      expect(summary.hasAddedTokens, isFalse);
      expect(summary.deletedTokens, isEmpty);
      expect(summary.deletionSites, isEmpty);
      expect(
        summary.segments,
        const [DiffSegment('a + 0 = a', changed: false)],
      );
    });

    test('accurately tracks multi-site deletions', () {
      final summary = computeGoalDiff(
        previous: 'a + 0 + b + 0 = c',
        current: 'a + b = c',
      );
      expect(summary.wasPureSimplification, isTrue);
      expect(summary.deletedTokens, containsAll(['+', '0']));
      expect(summary.deletedTokens.length, 4);
      expect(summary.deletionSites.length, greaterThanOrEqualTo(2));
      expect(summary.segments.map((s) => s.text).join(), 'a + b = c');
    });

    test(
        'tokenizes BMP & astral Unicode math symbols without splitting surrogates',
        () {
      final segs = computeGoalDiffSegments(
        previous: 'x₀ ∈ (A ∩ B)ᶜ',
        current: 'x₀ ∈ Aᶜ ∪ Bᶜ',
      );
      expect(segs.map((s) => s.text).join(), 'x₀ ∈ Aᶜ ∪ Bᶜ');
      expect(segs.first.changed, isFalse);
      expect(segs.first.text, startsWith('x₀ ∈ '));
      expect(segs.any((s) => s.changed && s.text.contains('Aᶜ')), isTrue);

      final realSummary = computeGoalDiff(
        previous: '∀ (x : ℝ), x + 0 = x',
        current: '∀ (x : ℝ), x = x',
      );
      expect(realSummary.wasPureSimplification, isTrue);
      expect(realSummary.deletedTokens, const ['+', '0']);

      // Astral Unicode Mathematical Alphanumeric Symbols (U+1D54F, U+1D41A, U+1D41B)
      final astralSimpl = computeGoalDiff(
        previous: '∀ 𝕏, 𝕏 + 0 = 𝕏',
        current: '∀ 𝕏, 𝕏 = 𝕏',
      );
      expect(astralSimpl.wasPureSimplification, isTrue);
      expect(astralSimpl.deletedTokens, const ['+', '0']);
      expect(astralSimpl.segments.map((s) => s.text).join(), '∀ 𝕏, 𝕏 = 𝕏');

      final astralSwap = computeGoalDiff(
        previous: '𝐚 + 𝐛 = 𝐜',
        current: '𝐛 + 𝐚 = 𝐜',
      );
      expect(astralSwap.hasAddedTokens, isTrue);
      expect(astralSwap.segments.map((s) => s.text).join(), '𝐛 + 𝐚 = 𝐜');
      // Verify no segment contains an unpaired UTF-16 surrogate
      for (final seg in astralSwap.segments) {
        for (var i = 0; i < seg.text.length; i++) {
          final cu = seg.text.codeUnitAt(i);
          if (cu >= 0xD800 && cu <= 0xDBFF) {
            expect(i + 1, lessThan(seg.text.length));
            final low = seg.text.codeUnitAt(i + 1);
            expect(low, inInclusiveRange(0xDC00, 0xDFFF));
            i++;
          } else {
            expect(cu < 0xDC00 || cu > 0xDFFF, isTrue);
          }
        }
      }
    });

    test('trims common prefix and suffix before checking >25000 DP guard', () {
      final hugePrefix = List.filled(180, 'a +').join(' ');
      final hugeSuffix = List.filled(180, '+ b').join(' ');
      final prev = '$hugePrefix y $hugeSuffix';
      final curr = '$hugePrefix (x + 1) $hugeSuffix';

      final segs = computeGoalDiffSegments(previous: prev, current: curr);
      expect(segs.any((s) => s.changed && s.text.contains('x + 1')), isTrue);

      final bigA = List.generate(200, (i) => 'a$i').join(' ');
      final bigB = List.generate(200, (i) => 'b$i').join(' ');
      final degraded = computeGoalDiffSegments(previous: bigA, current: bigB);
      expect(degraded, [DiffSegment(bigB, changed: false)]);
    });
  });

  group('Balanced-paren top-level goal shortcut helpers', () {
    test('canQuickIntroForGoal detects top-level →, ∀, ⊆, ¬, ≠ accurately', () {
      expect(canQuickIntroForGoal('P → Q'), isTrue);
      expect(canQuickIntroForGoal('∀ n : ℕ, n = n'), isTrue);
      expect(canQuickIntroForGoal('A ⊆ B'), isTrue);
      expect(canQuickIntroForGoal('¬P'), isTrue);
      expect(canQuickIntroForGoal('a ≠ b'), isTrue);
      expect(canQuickIntroForGoal('(P → Q) ∧ R'), isFalse);
      expect(canQuickIntroForGoal('a + b = b + a'), isFalse);
    });

    test('canQuickConstructorForGoal ignores ∧/↔ behind ∀ or top-level →', () {
      expect(canQuickConstructorForGoal('P ∧ Q'), isTrue);
      expect(canQuickConstructorForGoal('P ↔ Q'), isTrue);
      expect(canQuickConstructorForGoal('(P → Q) ∧ (Q → P)'), isTrue);
      expect(canQuickConstructorForGoal('∀ x, P x ∧ Q x'), isFalse);
      expect(canQuickConstructorForGoal('P → (Q ∧ R)'), isFalse);
      expect(canQuickConstructorForGoal('(P ∧ Q) → R'), isFalse);
    });
  });
}
