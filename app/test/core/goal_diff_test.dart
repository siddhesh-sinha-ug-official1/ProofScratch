import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:proofscratch_app/ui/core/goal_diff.dart';
import 'package:proofscratch_app/ui/features/workspace/views/state_panel_widget.dart';

void main() {
  group('Goal diff segments', () {
    test('highlights exact changed spans on a standard rewrite', () {
      final segs = computeGoalDiffSegments(
        previous: '2 * y = 2 * (x + 7)',
        current: '2 * (x + 7) = 2 * (x + 7)',
      );
      expect(segs.any((s) => s.changed && s.text.contains('x + 7')), isTrue);
      expect(segs.any((s) => s.isDeletionMarker), isFalse);
      expect(segs.map((s) => s.text).join(), '2 * (x + 7) = 2 * (x + 7)');
    });

    test('emits amber deletion marker on pure simplification (add_zero)', () {
      final segs = computeGoalDiffSegments(
        previous: 'a + 0 = a',
        current: 'a = a',
      );
      expect(
        segs,
        const [
          DiffSegment('a ', changed: false),
          DiffSegment('⌫', changed: true, isDeletionMarker: true),
          DiffSegment('= a', changed: false),
        ],
      );

      final spans = buildGoalDiffSpans(
        previous: 'a + 0 = a',
        current: 'a = a',
      );
      expect(spans.length, 3);
      expect(spans[0], isA<TextSpan>());
      expect(spans[1], isA<WidgetSpan>());
      expect(spans[2], isA<TextSpan>());
    });

    test('tokenizes Unicode math symbols (Aᶜ, ℝ, ℕ, subscripts) cleanly', () {
      final segs = computeGoalDiffSegments(
        previous: 'x₀ ∈ (A ∩ B)ᶜ',
        current: 'x₀ ∈ Aᶜ ∪ Bᶜ',
      );
      expect(segs.map((s) => s.text).join(), 'x₀ ∈ Aᶜ ∪ Bᶜ');
      // Common prefix `x₀ ∈ ` stays unchanged; changed right side is highlighted
      expect(segs.first.changed, isFalse);
      expect(segs.first.text, startsWith('x₀ ∈ '));
      expect(segs.any((s) => s.changed && s.text.contains('Aᶜ')), isTrue);

      final realSegs = computeGoalDiffSegments(
        previous: '∀ (x : ℝ), x + 0 = x',
        current: '∀ (x : ℝ), x = x',
      );
      expect(realSegs.any((s) => s.isDeletionMarker), isTrue);
    });

    test('trims common prefix and suffix before checking >25000 DP guard', () {
      final hugePrefix = List.filled(180, 'a +').join(' ');
      final hugeSuffix = List.filled(180, '+ b').join(' ');
      final prev = '$hugePrefix y $hugeSuffix';
      final curr = '$hugePrefix (x + 1) $hugeSuffix';

      // Full m*n > 250,000, but trimmed remA*remB is tiny -> still diffs!
      final segs = computeGoalDiffSegments(previous: prev, current: curr);
      expect(segs.any((s) => s.changed && s.text.contains('x + 1')), isTrue);

      // Completely different huge strings (>25000 after trim) degrade gracefully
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
