import '../models/game_models.dart';
import '../models/step_node.dart';

/// Pure domain helper that reconciles each proof step's branch list arity
/// against the live Lean evaluation response (`stepSnapshots[].childBranchKeys`).
class BranchAritySync {
  const BranchAritySync._();

  static List<StepNode> sync(List<StepNode> steps, EvalResponse res) {
    List<StepNode> walk(List<StepNode> nodes, String branchKey) {
      return [
        for (var i = 0; i < nodes.length; i++)
          _syncNode(
            nodes[i],
            TreeOps.joinStepKey(branchKey, i),
            res,
            walk,
          ),
      ];
    }

    return walk(steps, '');
  }

  static StepNode _syncNode(
    StepNode node,
    String stepKey,
    EvalResponse res,
    List<StepNode> Function(List<StepNode>, String) walk,
  ) {
    final snap = res.stepSnapshots[stepKey];
    final hasStepError = res.errors.any((e) => e.stepKey == stepKey);
    if (snap != null && !hasStepError) {
      if (snap.childBranchKeys.isEmpty && node.kind == 'cases') {
        final allEmpty = node.branches.every((b) => b.isEmpty);
        if (allEmpty) {
          return node.branches.isEmpty
              ? node
              : node.copyWith(branches: const []);
        }
      }
      if (snap.childBranchKeys.isNotEmpty) {
        final targetLen = snap.childBranchKeys.length;
        // Preserve any non-empty existing child branches so transient edits
        // or temporary arity shrinks never wipe nested user work.
        var keepLen = node.branches.length;
        while (keepLen > targetLen && node.branches[keepLen - 1].isEmpty) {
          keepLen--;
        }
        final finalLen = keepLen > targetLen ? keepLen : targetLen;
        final synced = List<List<StepNode>>.generate(
          finalLen,
          (b) => b < node.branches.length
              ? walk(node.branches[b], TreeOps.joinBranchKey(stepKey, b))
              : const <StepNode>[],
        );
        return node.copyWith(branches: synced);
      }
    }
    if (node.branches.isNotEmpty) {
      return node.copyWith(
        branches: [
          for (var b = 0; b < node.branches.length; b++)
            walk(node.branches[b], TreeOps.joinBranchKey(stepKey, b)),
        ],
      );
    }
    return node;
  }
}
