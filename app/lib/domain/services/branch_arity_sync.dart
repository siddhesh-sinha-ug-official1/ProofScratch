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
    if (snap != null) {
      if (snap.childBranchKeys.isEmpty && node.kind == 'cases') {
        return node.branches.isEmpty ? node : node.copyWith(branches: const []);
      }
      if (snap.childBranchKeys.isNotEmpty) {
        final targetLen = snap.childBranchKeys.length;
        final padded = List<List<StepNode>>.generate(
          targetLen,
          (b) => b < node.branches.length
              ? walk(node.branches[b], TreeOps.joinBranchKey(stepKey, b))
              : const [],
        );
        return node.copyWith(branches: padded);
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
