import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../../domain/models/game_models.dart';
import '../../../../domain/models/step_node.dart';
import '../../../core/scratch_painter.dart';
import '../../../core/theme.dart';
import '../view_models/proof_app_view_model.dart';
import 'block_drag_data.dart';

typedef BranchChainBuilder = Widget Function(
  String branchKey,
  List<StepNode> steps,
);

/// Scratch 3.0 C-shaped branching block (`induction`, `cases`, `constructor`)
/// with O(1) single-pass spine rendering, auto-folding solved branches, and
/// drag-to-reorder handle.
class CBlockWidget extends StatelessWidget {
  const CBlockWidget({
    super.key,
    required this.vm,
    required this.step,
    required this.stepKey,
    required this.branchKey,
    required this.siblingIndex,
    required this.siblingCount,
    required this.snap,
    required this.eval,
    required this.fill,
    required this.border,
    required this.fg,
    required this.hasError,
    required this.isSelected,
    required this.onPickTarget,
    required this.buildBranchChain,
  });

  final ProofAppViewModel vm;
  final StepNode step;
  final String stepKey;
  final String branchKey;
  final int siblingIndex;
  final int siblingCount;
  final StepSnap? snap;
  final EvalResponse? eval;
  final Color fill;
  final Color border;
  final Color fg;
  final bool hasError;
  final bool isSelected;
  final VoidCallback onPickTarget;
  final BranchChainBuilder buildBranchChain;

  @override
  Widget build(BuildContext context) {
    final childKeys = snap != null && snap!.childBranchKeys.isNotEmpty
        ? snap!.childBranchKeys
        : [
            for (var b = 0;
                b < (step.branches.isEmpty ? 2 : step.branches.length);
                b++)
              TreeOps.joinBranchKey(stepKey, b),
          ];

    final spineBorderColor = hasError
        ? const Color(0xFFDC2626)
        : (isSelected ? const Color(0xFF0F172A) : border);
    final spineBorderWidth = (hasError || isSelected) ? 2.6 : 1.5;

    final semanticHeader = switch (step.kind) {
      'induction' => 'induction on ${step.target}',
      'cases' => 'cases on ${step.target}',
      'constructor' => 'constructor split goal',
      _ => step.kind,
    };

    final dragPayload = StackBlockDragData(
      stepKey: stepKey,
      branchKey: branchKey,
      index: siblingIndex,
      label: semanticHeader,
      fill: fill,
      border: border,
      fg: fg,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          button: true,
          selected: isSelected,
          label: 'Block ${siblingIndex + 1}: $semanticHeader',
          child: ScratchBlockFrame(
            shape: ScratchShape.cHeader,
            fillColor: fill,
            borderColor: border,
            foregroundColor: fg,
            isError: hasError,
            isSelected: isSelected,
            child: Row(
              children: [
                Draggable<BlockDragData>(
                  data: dragPayload,
                  maxSimultaneousDrags: 1,
                  dragAnchorStrategy: pointerDragAnchorStrategy,
                  feedback: DraggedBlockFeedback(data: dragPayload),
                  child: Tooltip(
                    message: 'Drag to reorder block',
                    child: Padding(
                      padding: const EdgeInsets.only(right: 4),
                      child: Icon(
                        Icons.drag_indicator_rounded,
                        size: 16,
                        color: fg.withValues(alpha: 0.72),
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(6),
                    onTap: () => vm.selectStep(stepKey),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: step.kind == 'induction' || step.kind == 'cases'
                          ? Wrap(
                              spacing: 6,
                              runSpacing: 4,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text(
                                  '${step.kind} on',
                                  style: mathMonoStyle.copyWith(
                                    color: fg,
                                    fontWeight: FontWeight.w900,
                                    fontSize: 13.5,
                                  ),
                                ),
                                InkWell(
                                  onTap: onPickTarget,
                                  child: BlockPillSlot(
                                    text:
                                        step.target.isEmpty ? '?' : step.target,
                                    tooltip:
                                        'Tap to change ${step.kind} target',
                                  ),
                                ),
                              ],
                            )
                          : Text(
                              'constructor  (split goal)',
                              style: mathMonoStyle.copyWith(
                                color: fg,
                                fontWeight: FontWeight.w900,
                                fontSize: 13.5,
                              ),
                            ),
                    ),
                  ),
                ),
                if (isSelected && siblingCount > 1) ...[
                  SmallBlockAction(
                    tooltip: 'Move block up',
                    icon: Icons.arrow_upward_rounded,
                    fg: fg,
                    onTap: siblingIndex > 0
                        ? () => unawaited(vm.moveBlock(stepKey, -1))
                        : null,
                  ),
                  SmallBlockAction(
                    tooltip: 'Move block down',
                    icon: Icons.arrow_downward_rounded,
                    fg: fg,
                    onTap: siblingIndex < siblingCount - 1
                        ? () => unawaited(vm.moveBlock(stepKey, 1))
                        : null,
                  ),
                ],
                if (hasError)
                  Padding(
                    padding: const EdgeInsets.only(right: 2),
                    child: Icon(Icons.error_rounded, size: 18, color: fg),
                  ),
                SmallBlockAction(
                  tooltip: 'Remove block',
                  icon: Icons.close_rounded,
                  fg: fg,
                  onTap: () => unawaited(vm.removeBlock(stepKey)),
                ),
              ],
            ),
          ),
        ),

        // O(1) Single-Pass Spine + Indented Branch Mouths
        Stack(
          children: [
            Positioned(
              left: 0,
              top: 0,
              bottom: 0,
              width: 14,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: fill,
                  border: Border(
                    left: BorderSide(
                      color: spineBorderColor,
                      width: spineBorderWidth,
                    ),
                    right: BorderSide(
                      color: spineBorderColor,
                      width: (hasError || isSelected) ? 2.0 : 1.2,
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(left: 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var b = 0; b < childKeys.length; b++)
                    _BranchMouthSection(
                      vm: vm,
                      childKey: childKeys[b],
                      branchIndex: b,
                      parentKind: step.kind,
                      branchSteps: b < step.branches.length
                          ? step.branches[b]
                          : const <StepNode>[],
                      eval: eval,
                      fill: fill,
                      border: border,
                      fg: fg,
                      buildBranchChain: buildBranchChain,
                    ),
                ],
              ),
            ),
          ],
        ),

        ScratchBlockFrame(
          shape: ScratchShape.cFoot,
          fillColor: fill,
          borderColor: border,
          foregroundColor: fg,
          isError: hasError,
          isSelected: isSelected,
          padding: const EdgeInsets.symmetric(vertical: 7),
          child: const SizedBox.shrink(),
        ),
      ],
    );
  }
}

class _BranchMouthSection extends StatelessWidget {
  const _BranchMouthSection({
    required this.vm,
    required this.childKey,
    required this.branchIndex,
    required this.parentKind,
    required this.branchSteps,
    required this.eval,
    required this.fill,
    required this.border,
    required this.fg,
    required this.buildBranchChain,
  });

  final ProofAppViewModel vm;
  final String childKey;
  final int branchIndex;
  final String parentKind;
  final List<StepNode> branchSteps;
  final EvalResponse? eval;
  final Color fill;
  final Color border;
  final Color fg;
  final BranchChainBuilder buildBranchChain;

  @override
  Widget build(BuildContext context) {
    final brState = eval?.branches[childKey];
    final brLabel = brState?.label ??
        (parentKind == 'induction'
            ? (branchIndex == 0 ? 'Base Case (0)' : 'Inductive Step (succ d)')
            : 'Branch ${branchIndex + 1}');
    final isFocused = vm.focusedBranchKey == childKey;
    final isSolved = brState?.solved == true;
    final isCollapsed =
        isSolved && !isFocused && !vm.isSolvedBranchExpanded(childKey);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: EdgeInsets.only(top: branchIndex == 0 ? 6 : 0),
          child: Semantics(
            button: true,
            label:
                '$brLabel${isSolved ? (isCollapsed ? ', proved, expand' : ', proved, collapse') : (isFocused ? ', focused' : ', focus branch')}',
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () {
                  if (isSolved && !isFocused) {
                    vm.toggleSolvedBranchExpanded(childKey);
                  } else {
                    vm.focusBranch(childKey);
                  }
                },
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                  decoration: BoxDecoration(
                    color: isFocused
                        ? fill.withValues(alpha: 0.24)
                        : (isSolved
                            ? ScratchPalette.successBg
                            : fill.withValues(alpha: 0.1)),
                    border: Border(
                      top: BorderSide(color: border.withValues(alpha: 0.45)),
                      bottom: BorderSide(
                        color: isFocused ? fill : ScratchPalette.borderLight,
                        width: isFocused ? 1.8 : 1.0,
                      ),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        isSolved
                            ? Icons.check_circle_rounded
                            : (isFocused
                                ? Icons.play_arrow_rounded
                                : Icons.subdirectory_arrow_right),
                        size: 16,
                        color: isSolved ? ScratchPalette.finishFill : border,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          brLabel,
                          style: TextStyle(
                            fontSize: 12.4,
                            fontWeight: FontWeight.w800,
                            color: isSolved
                                ? ScratchPalette.successInk
                                : ScratchPalette.inkDark,
                          ),
                        ),
                      ),
                      if (isSolved)
                        Text(
                          isCollapsed
                              ? '${branchSteps.length} blk · Expand'
                              : 'Collapse',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: ScratchPalette.successInk,
                          ),
                        )
                      else if (isFocused)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: fill,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            'FOCUSED',
                            style: TextStyle(
                              color: fg,
                              fontSize: 10,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        if (!isCollapsed)
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 8, 4, 8),
            child: buildBranchChain(childKey, branchSteps),
          ),
      ],
    );
  }
}
