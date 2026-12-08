import 'game_models.dart';
import 'step_node.dart';

/// Pure immutable operations on Scratch proof trees and dot-path addressing.
///
/// Addressing syntax:
///   - Root branch: `""`
///   - Step `i` in branch `b`: `b.isEmpty ? "$i" : "$b.$i"` (e.g., `"0"`, `"0.b1.2"`)
///   - Child branch `k` of step `s`: `"$s.b$k"` (e.g., `"0.b0"`, `"0.b1.2.b0"`)
class TreeOps {
  static int _uidSeq = 0;
  static final RegExp _uidSeqRe = RegExp(r'^s_(\d+)$');

  /// Deterministic sequential UID without wall-clock dependency.
  static String nextUid() {
    _uidSeq += 1;
    return 's_$_uidSeq';
  }

  /// Advances the UID counter past all `s_<n>` UIDs present in [nodes] (and
  /// their nested branches) so newly created blocks never collide after reload.
  static void seedUidFromNodes(Iterable<StepNode> nodes) {
    for (final node in nodes) {
      final match = _uidSeqRe.firstMatch(node.uid);
      if (match != null) {
        final n = int.tryParse(match.group(1)!);
        if (n != null && n > _uidSeq) {
          _uidSeq = n;
        }
      }
      for (final branch in node.branches) {
        seedUidFromNodes(branch);
      }
    }
  }

  static void resetUidCounterForTesting() {
    _uidSeq = 0;
  }

  static String joinStepKey(String branchKey, int idx) =>
      branchKey.isEmpty ? '$idx' : '$branchKey.$idx';

  static String joinBranchKey(String stepKey, int bIdx) => '$stepKey.b$bIdx';

  static ({String branchKey, int index})? splitStepKey(String stepKey) {
    if (stepKey.isEmpty) return null;
    final lastDot = stepKey.lastIndexOf('.');
    final branchKey = lastDot < 0 ? '' : stepKey.substring(0, lastDot);
    final idxStr = lastDot < 0 ? stepKey : stepKey.substring(lastDot + 1);
    final idx = int.tryParse(idxStr);
    if (idx == null || idx < 0) return null;
    return (branchKey: branchKey, index: idx);
  }

  static String parentBranchOf(String branchKey) {
    if (branchKey.isEmpty) return '';
    final lastDotB = branchKey.lastIndexOf('.b');
    if (lastDotB < 0) return '';
    final stepKey = branchKey.substring(0, lastDotB);
    final lastDot = stepKey.lastIndexOf('.');
    return lastDot < 0 ? '' : stepKey.substring(0, lastDot);
  }

  static List<StepNode> _mapBranch(
    List<StepNode> steps,
    String currentBranchKey,
    String targetBranchKey,
    List<StepNode> Function(List<StepNode>) transform,
  ) {
    if (currentBranchKey == targetBranchKey) {
      return transform(steps);
    }
    return [
      for (var i = 0; i < steps.length; i++)
        _mapBranchChild(
          steps[i],
          joinStepKey(currentBranchKey, i),
          targetBranchKey,
          transform,
        ),
    ];
  }

  static StepNode _mapBranchChild(
    StepNode step,
    String stepKey,
    String targetBranchKey,
    List<StepNode> Function(List<StepNode>) transform,
  ) {
    if (!targetBranchKey.startsWith('$stepKey.b')) return step;
    final existing = step.branches;
    if (existing.isEmpty) return step;
    return step.copyWith(
      branches: [
        for (var b = 0; b < existing.length; b++)
          _mapBranch(
            existing[b],
            joinBranchKey(stepKey, b),
            targetBranchKey,
            transform,
          ),
      ],
    );
  }

  static List<StepNode> appendStepAtBranch(
    List<StepNode> tree,
    String branchKey,
    StepNode newStep,
  ) =>
      _mapBranch(tree, '', branchKey, (list) => [...list, newStep]);

  static List<StepNode> insertStepAt(
    List<StepNode> tree,
    String branchKey,
    int insertIndex,
    StepNode newStep,
  ) =>
      _mapBranch(tree, '', branchKey, (list) {
        final clamped = insertIndex.clamp(0, list.length);
        return [
          ...list.sublist(0, clamped),
          newStep,
          ...list.sublist(clamped),
        ];
      });

  static List<StepNode> moveStep(
    List<StepNode> tree,
    String branchKey,
    int fromIndex,
    int toIndex,
  ) =>
      _mapBranch(tree, '', branchKey, (list) {
        if (fromIndex < 0 ||
            fromIndex >= list.length ||
            toIndex < 0 ||
            toIndex >= list.length ||
            fromIndex == toIndex) {
          return list;
        }
        final copy = List<StepNode>.of(list);
        final item = copy.removeAt(fromIndex);
        copy.insert(toIndex, item);
        return copy;
      });

  static List<StepNode>? getBranchSteps(List<StepNode> tree, String branchKey) {
    if (branchKey.isEmpty) return tree;
    var cur = tree;
    final parts = branchKey.split('.');
    var i = 0;
    while (i < parts.length) {
      final stepIdx = int.tryParse(parts[i]);
      if (stepIdx == null || stepIdx < 0 || stepIdx >= cur.length) return null;
      if (i + 1 >= parts.length || !parts[i + 1].startsWith('b')) return null;
      final bIdx = int.tryParse(parts[i + 1].substring(1));
      final branches = cur[stepIdx].branches;
      if (bIdx == null || bIdx < 0 || bIdx >= branches.length) return null;
      cur = branches[bIdx];
      i += 2;
    }
    return cur;
  }

  static List<StepNode> updateStepByKey(
    List<StepNode> tree,
    String targetStepKey,
    StepNode Function(StepNode) updater,
  ) {
    final parsed = splitStepKey(targetStepKey);
    if (parsed == null) return tree;
    return _mapBranch(tree, '', parsed.branchKey, (list) {
      return [
        for (var i = 0; i < list.length; i++)
          i == parsed.index ? updater(list[i]) : list[i],
      ];
    });
  }

  static List<StepNode> removeStepByKey(
    List<StepNode> tree,
    String targetStepKey,
  ) {
    final parsed = splitStepKey(targetStepKey);
    if (parsed == null) return tree;
    return _mapBranch(tree, '', parsed.branchKey, (list) {
      return [
        for (var i = 0; i < list.length; i++)
          if (i != parsed.index) list[i],
      ];
    });
  }

  /// Rewrites [focusedBranchKey] cleanly after deleting [removedStepKey].
  static String rewriteFocusAfterRemove(
    String focusedBranchKey,
    String removedStepKey,
  ) {
    if (focusedBranchKey.isEmpty) return '';
    final removed = splitStepKey(removedStepKey);
    if (removed == null) return focusedBranchKey;

    if (focusedBranchKey.startsWith('$removedStepKey.b')) {
      return removed.branchKey;
    }

    final prefix = removed.branchKey.isEmpty ? '' : '${removed.branchKey}.';
    if (!focusedBranchKey.startsWith(prefix)) return focusedBranchKey;
    final tail = focusedBranchKey.substring(prefix.length);
    final dotIdx = tail.indexOf('.');
    if (dotIdx <= 0) return focusedBranchKey;
    final sibIdx = int.tryParse(tail.substring(0, dotIdx));
    if (sibIdx == null || sibIdx <= removed.index) return focusedBranchKey;
    return '$prefix${sibIdx - 1}${tail.substring(dotIdx)}';
  }

  /// Rewrites a selected step key [focusedStepKey] after deleting [removedStepKey],
  /// returning `null` if the deleted step or its ancestor was selected, or decrementing
  /// sibling indices when an earlier sibling was removed.
  static String? rewriteStepKeyAfterRemove(
    String? focusedStepKey,
    String removedStepKey,
  ) {
    if (focusedStepKey == null || focusedStepKey.isEmpty) return null;
    if (focusedStepKey == removedStepKey ||
        focusedStepKey.startsWith('$removedStepKey.')) {
      return null;
    }
    final removed = splitStepKey(removedStepKey);
    if (removed == null) return focusedStepKey;

    final prefix = removed.branchKey.isEmpty ? '' : '${removed.branchKey}.';
    if (!focusedStepKey.startsWith(prefix)) return focusedStepKey;
    final tail = focusedStepKey.substring(prefix.length);
    final dotIdx = tail.indexOf('.');
    final headStr = dotIdx < 0 ? tail : tail.substring(0, dotIdx);
    final rest = dotIdx < 0 ? '' : tail.substring(dotIdx);
    final sibIdx = int.tryParse(headStr);
    if (sibIdx == null || sibIdx <= removed.index) return focusedStepKey;
    return '$prefix${sibIdx - 1}$rest';
  }

  /// Rewrites a set of expanded branch keys consistently after inserting, removing,
  /// or moving a step inside [branchKey].
  static Set<String> rewriteExpandedAfterMutation(
    Set<String> expanded,
    String branchKey, {
    int? insertedAt,
    int? removedAt,
    int? movedFrom,
    int? movedTo,
  }) {
    if (expanded.isEmpty) return <String>{};
    final prefix = branchKey.isEmpty ? '' : '$branchKey.';
    final out = <String>{};

    for (final key in expanded) {
      if (!key.startsWith(prefix)) {
        out.add(key);
        continue;
      }
      final tail = key.substring(prefix.length);
      final dotIdx = tail.indexOf('.');
      if (dotIdx <= 0) {
        out.add(key);
        continue;
      }
      final sibIdx = int.tryParse(tail.substring(0, dotIdx));
      final rest = tail.substring(dotIdx);
      if (sibIdx == null) {
        out.add(key);
        continue;
      }

      if (removedAt != null) {
        if (sibIdx == removedAt) continue; // drop deleted subtree keys
        final nextIdx = sibIdx > removedAt ? sibIdx - 1 : sibIdx;
        out.add('$prefix$nextIdx$rest');
      } else if (insertedAt != null) {
        final nextIdx = sibIdx >= insertedAt ? sibIdx + 1 : sibIdx;
        out.add('$prefix$nextIdx$rest');
      } else if (movedFrom != null && movedTo != null) {
        var nextIdx = sibIdx;
        if (sibIdx == movedFrom) {
          nextIdx = movedTo;
        } else if (movedFrom < movedTo &&
            sibIdx > movedFrom &&
            sibIdx <= movedTo) {
          nextIdx = sibIdx - 1;
        } else if (movedFrom > movedTo &&
            sibIdx >= movedTo &&
            sibIdx < movedFrom) {
          nextIdx = sibIdx + 1;
        }
        out.add('$prefix$nextIdx$rest');
      } else {
        out.add(key);
      }
    }
    return out;
  }

  static String? findFirstUnsolvedBranch(EvalResponse? evalState) {
    if (evalState == null) return null;
    for (final b in evalState.branches.values) {
      if (b.branchKey.isNotEmpty && !b.solved) return b.branchKey;
    }
    final root = evalState.branches[''];
    if (root != null && !root.solved) return '';
    return null;
  }

  static int countNodes(List<StepNode> steps) {
    var total = 0;
    for (final s in steps) {
      total += 1;
      for (final br in s.branches) {
        total += countNodes(br);
      }
    }
    return total;
  }

  static SafeTerm? parseSimpleExpr(String input) => SafeTerm.tryParse(input);

  static List<SafeTerm>? parseArgList(String raw) => SafeTerm.parseArgList(raw);
}
