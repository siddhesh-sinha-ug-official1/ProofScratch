import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../../domain/models/game_models.dart';
import '../../../../domain/models/step_node.dart';
import '../../../core/scratch_painter.dart';
import '../../../core/theme.dart';
import '../view_models/proof_app_view_model.dart';
import 'block_drag_data.dart';
import 'c_block_widget.dart';
import 'dialogs.dart';
import 'linear_block_widget.dart';
import 'shared_widgets.dart';

class ProofStackWidget extends StatelessWidget {
  const ProofStackWidget({
    super.key,
    required this.vm,
    this.onRequestBlockTray,
  });

  final ProofAppViewModel vm;
  final VoidCallback? onRequestBlockTray;

  @override
  Widget build(BuildContext context) {
    final lv = vm.activeLevel;
    if (lv == null) return const SizedBox.shrink();

    final eval = vm.evalState;
    final breadcrumb = vm.focusBreadcrumb;
    final compactActionStyle = TextButton.styleFrom(
      visualDensity: VisualDensity.compact,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
    );
    final compactOutlinedStyle = OutlinedButton.styleFrom(
      visualDensity: VisualDensity.compact,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    );

    return Stack(
      children: [
        const Positioned.fill(
          child: RepaintBoundary(
            child: ColoredBox(
              color: ScratchPalette.canvasBg,
              child: CustomPaint(painter: DotGridPainter()),
            ),
          ),
        ),
        Column(
          children: [
            // Sleek single-row Workspace Action Toolbar at desktop widths
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.95),
                border: const Border(
                  bottom: BorderSide(color: ScratchPalette.borderLight),
                ),
              ),
              child: Wrap(
                spacing: 6,
                runSpacing: 4,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Wrap(
                    spacing: 5,
                    runSpacing: 4,
                    children: [
                      OutlinedButton.icon(
                        style: compactOutlinedStyle,
                        onPressed:
                            vm.canUndo ? () => unawaited(vm.undoLast()) : null,
                        icon: const Icon(Icons.undo_rounded, size: 15),
                        label: const Text('Undo'),
                      ),
                      OutlinedButton.icon(
                        style: compactOutlinedStyle,
                        onPressed:
                            vm.canRedo ? () => unawaited(vm.redo()) : null,
                        icon: const Icon(Icons.redo_rounded, size: 15),
                        label: const Text('Redo'),
                      ),
                      OutlinedButton.icon(
                        style: compactOutlinedStyle,
                        onPressed: vm.steps.isEmpty
                            ? null
                            : () async {
                                await vm.retryLevel();
                                if (!context.mounted) return;
                                ScaffoldMessenger.of(context)
                                  ..hideCurrentSnackBar()
                                  ..showSnackBar(
                                    SnackBar(
                                      content: const Text('Proof cleared.'),
                                      action: SnackBarAction(
                                        label: 'Undo',
                                        onPressed: () =>
                                            unawaited(vm.undoLast()),
                                      ),
                                    ),
                                  );
                              },
                        icon: const Icon(Icons.restart_alt_rounded, size: 15),
                        label: const Text('Retry'),
                      ),
                    ],
                  ),
                  Wrap(
                    spacing: 2,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      TextButton.icon(
                        style: compactActionStyle,
                        onPressed: () => unawaited(
                          showPeekLeanDialog(context, vm),
                        ),
                        icon: const Icon(Icons.code_rounded, size: 16),
                        label: const Text('Peek Lean'),
                      ),
                      TextButton.icon(
                        style: compactActionStyle,
                        onPressed: () => unawaited(
                          showQuickHelpDialog(context),
                        ),
                        icon: const Icon(Icons.help_outline_rounded, size: 16),
                        label: const Text('Guide'),
                      ),
                      TextButton.icon(
                        style: compactActionStyle,
                        onPressed: () => unawaited(
                          showBugReportDialog(context, vm),
                        ),
                        icon: const Icon(Icons.bug_report_outlined, size: 16),
                        label: const Text('Bug'),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // Clickable Focus Breadcrumb when inside nested C-blocks
            if (breadcrumb.length > 1)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 5,
                ),
                color: ScratchPalette.warnBg,
                child: Wrap(
                  spacing: 4,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    for (var i = 0; i < breadcrumb.length; i++) ...[
                      if (i > 0)
                        const Icon(
                          Icons.chevron_right,
                          size: 14,
                          color: ScratchPalette.warnInk,
                        ),
                      InkWell(
                        borderRadius: BorderRadius.circular(6),
                        onTap: () => vm.focusBranch(breadcrumb[i].branchKey),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 5,
                            vertical: 2,
                          ),
                          child: Text(
                            breadcrumb[i].label,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: i == breadcrumb.length - 1
                                  ? FontWeight.w900
                                  : FontWeight.w600,
                              color: ScratchPalette.warnInk,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),

            // Interactive Scratch Proof Canvas
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 36),
                child: Align(
                  alignment: Alignment.topLeft,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 680),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        ScratchBlockFrame(
                          shape: ScratchShape.hat,
                          fillColor: ScratchPalette.hatFill,
                          borderColor: ScratchPalette.hatBorder,
                          foregroundColor: ScratchPalette.darkGoldInk,
                          child: Row(
                            children: [
                              const Icon(
                                Icons.flag_rounded,
                                size: 17,
                                color: ScratchPalette.darkGoldInk,
                              ),
                              const SizedBox(width: 7),
                              Expanded(
                                child: Text(
                                  'when proving  L${lv.id}: ${lv.title}',
                                  style: const TextStyle(
                                    color: ScratchPalette.darkGoldInk,
                                    fontWeight: FontWeight.w900,
                                    fontSize: 14,
                                  ),
                                ),
                              ),
                              if (vm.isEvaluating)
                                const SizedBox(
                                  width: 14,
                                  height: 14,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: ScratchPalette.darkGoldInk,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        _BranchChain(
                          vm: vm,
                          branchKey: '',
                          steps: vm.steps,
                          eval: eval,
                          onRequestBlockTray: onRequestBlockTray,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _BranchChain extends StatelessWidget {
  const _BranchChain({
    required this.vm,
    required this.branchKey,
    required this.steps,
    required this.eval,
    this.onRequestBlockTray,
  });

  final ProofAppViewModel vm;
  final String branchKey;
  final List<StepNode> steps;
  final EvalResponse? eval;
  final VoidCallback? onRequestBlockTray;

  bool _hasOpenChildBranch() {
    final ev = eval;
    if (ev == null) return false;
    for (var i = 0; i < steps.length; i++) {
      final stepKey = TreeOps.joinStepKey(branchKey, i);
      final snap = ev.stepSnapshots[stepKey];
      final childKeys = snap?.childBranchKeys ?? const <String>[];
      for (final ck in childKeys) {
        final br = ev.branches[ck];
        if (br == null || !br.solved) return true;
      }
    }
    return false;
  }

  void _acceptDrop(BlockDragData data, int insertIndex) {
    switch (data) {
      case PaletteBlockDragData(:final buildNode):
        unawaited(vm.insertBlockAt(branchKey, insertIndex, buildNode()));
      case StackBlockDragData(:final stepKey):
        unawaited(vm.reorderBlockTo(stepKey, branchKey, insertIndex));
    }
  }

  bool _canAcceptDrop(BlockDragData? data) {
    if (data == null) return false;
    if (data is StackBlockDragData) {
      if (branchKey == data.stepKey ||
          branchKey.startsWith('${data.stepKey}.b')) {
        return false;
      }
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final isFocused =
        vm.focusedBranchKey == branchKey && vm.focusedStepKey == null;
    final branchState = eval?.branches[branchKey];
    final isSolved = branchState?.solved == true;
    final blockedByOpenCBlock = _hasOpenChildBranch();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < steps.length; i++) ...[
          _DropSlotBar(
            onWillAccept: _canAcceptDrop,
            onAccept: (data) => _acceptDrop(data, i),
          ),
          _StepBlockDispatcher(
            vm: vm,
            step: steps[i],
            stepKey: TreeOps.joinStepKey(branchKey, i),
            branchKey: branchKey,
            siblingIndex: i,
            siblingCount: steps.length,
            eval: eval,
            onRequestBlockTray: onRequestBlockTray,
          ),
          if (vm.focusedStepKey == TreeOps.joinStepKey(branchKey, i))
            Container(
              margin: const EdgeInsets.only(top: 6, bottom: 2),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: ScratchPalette.motionFill.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: ScratchPalette.motionFill,
                  width: 1.5,
                ),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.subdirectory_arrow_right,
                    size: 15,
                    color: ScratchPalette.motionFill,
                  ),
                  const SizedBox(width: 6),
                  const Expanded(
                    child: Text(
                      'Time-Travel active · Next block inserts right here',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        color: ScratchPalette.motionBorder,
                      ),
                    ),
                  ),
                  TextButton(
                    style: TextButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                    ),
                    onPressed: () => vm.selectStep(null),
                    child: const Text('Back to tail'),
                  ),
                ],
              ),
            ),
        ],
        if (!isSolved && blockedByOpenCBlock)
          Container(
            margin: const EdgeInsets.only(top: 8, bottom: 4),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: ScratchPalette.borderLight),
            ),
            child: const Row(
              children: [
                Icon(
                  Icons.account_tree_outlined,
                  size: 15,
                  color: ScratchPalette.inkMuted,
                ),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Finish the open branch inside the C-block above first.',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: ScratchPalette.inkMuted,
                    ),
                  ),
                ),
              ],
            ),
          )
        else if (!isSolved)
          DragTarget<BlockDragData>(
            onWillAcceptWithDetails: (d) => _canAcceptDrop(d.data),
            onAcceptWithDetails: (d) => _acceptDrop(d.data, steps.length),
            builder: (context, candidateData, rejectedData) {
              final isHovering = candidateData.isNotEmpty;
              final active = isFocused || isHovering;
              return Semantics(
                button: true,
                label: isFocused
                    ? 'Active snap target for proof blocks'
                    : 'Focus this branch to snap blocks',
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: () {
                      vm.focusBranch(branchKey);
                      onRequestBlockTray?.call();
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 140),
                      margin: const EdgeInsets.only(top: 8, bottom: 6),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: isHovering
                            ? ScratchPalette.motionFill.withValues(alpha: 0.22)
                            : (isFocused
                                ? ScratchPalette.motionFill
                                    .withValues(alpha: 0.12)
                                : Colors.white.withValues(alpha: 0.72)),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: active
                              ? ScratchPalette.motionFill
                              : ScratchPalette.borderLight,
                          width: active ? 2.0 : 1.2,
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            isHovering
                                ? Icons.download_done_rounded
                                : (isFocused
                                    ? Icons.add_circle_rounded
                                    : Icons.radio_button_unchecked),
                            size: 16,
                            color: active
                                ? ScratchPalette.motionFill
                                : ScratchPalette.inkMuted,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              isHovering
                                  ? 'Release to snap block here!'
                                  : (isFocused
                                      ? 'Active snap target — tap or drag a block here!'
                                      : 'Tap or drop a block here to snap into this branch'),
                              style: TextStyle(
                                fontSize: 12.2,
                                fontWeight:
                                    active ? FontWeight.w800 : FontWeight.w600,
                                color: active
                                    ? ScratchPalette.motionBorder
                                    : ScratchPalette.inkMuted,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          )
        else if (branchKey.isNotEmpty)
          Container(
            margin: const EdgeInsets.only(top: 6, bottom: 4),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: ScratchPalette.successBg,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: ScratchPalette.successBorder),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.check_circle,
                  size: 14,
                  color: ScratchPalette.finishFill,
                ),
                SizedBox(width: 6),
                Text(
                  'Branch proved in Lean 4!',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    color: ScratchPalette.successInk,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _DropSlotBar extends StatelessWidget {
  const _DropSlotBar({
    required this.onWillAccept,
    required this.onAccept,
  });

  final bool Function(BlockDragData?) onWillAccept;
  final void Function(BlockDragData) onAccept;

  @override
  Widget build(BuildContext context) {
    return DragTarget<BlockDragData>(
      onWillAcceptWithDetails: (d) => onWillAccept(d.data),
      onAcceptWithDetails: (d) => onAccept(d.data),
      builder: (context, candidateData, rejectedData) {
        final hovering = candidateData.isNotEmpty;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          height: hovering ? 14 : 3,
          margin: hovering
              ? const EdgeInsets.symmetric(vertical: 3)
              : EdgeInsets.zero,
          decoration: hovering
              ? BoxDecoration(
                  color: ScratchPalette.motionFill.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: ScratchPalette.motionFill,
                    width: 2,
                  ),
                )
              : null,
        );
      },
    );
  }
}

class _StepBlockDispatcher extends StatelessWidget {
  const _StepBlockDispatcher({
    required this.vm,
    required this.step,
    required this.stepKey,
    required this.branchKey,
    required this.siblingIndex,
    required this.siblingCount,
    required this.eval,
    this.onRequestBlockTray,
  });

  final ProofAppViewModel vm;
  final StepNode step;
  final String stepKey;
  final String branchKey;
  final int siblingIndex;
  final int siblingCount;
  final EvalResponse? eval;
  final VoidCallback? onRequestBlockTray;

  bool _isMultiBranchCBlock(StepSnap? snap) {
    if (step.kind == 'induction' || step.kind == 'constructor') return true;
    if (step.kind == 'cases') {
      if (snap != null) return snap.childBranchKeys.length >= 2;
      return step.branches.length >= 2;
    }
    return false;
  }

  String _semanticBlockSummary() {
    if (step.kind == 'rw') {
      final dir = step.rev ? 'reverse ' : '';
      return 'Block ${siblingIndex + 1}: rw $dir${step.rule ?? ''}';
    }
    if (step.target.isNotEmpty) {
      return 'Block ${siblingIndex + 1}: ${step.kind} ${step.target}';
    }
    return 'Block ${siblingIndex + 1}: ${step.kind}';
  }

  Future<void> _pickCasesOrInductionTarget(BuildContext context) async {
    final snap = vm.activeSnapshot;
    final choices = <PickerChoice>[];
    if (step.kind == 'induction') {
      final natVars = snap.objects
          .where((o) => o.type == 'ℕ' || o.type == 'MyNat')
          .toList();
      final objs = natVars.isNotEmpty ? natVars : snap.objects;
      for (final o in objs) {
        choices.add(
          PickerChoice(
            value: o.name,
            label: o.name,
            detail: ': ${o.type}',
            accentColor: ScratchPalette.controlBorder,
          ),
        );
      }
    } else {
      for (final h in snap.assumptions) {
        choices.add(
          PickerChoice(
            value: h.name,
            label: h.name,
            detail: ': ${h.prop}',
            accentColor: ScratchPalette.purpleBorder,
          ),
        );
      }
      for (final o in snap.objects) {
        choices.add(
          PickerChoice(
            value: o.name,
            label: o.name,
            detail: ': ${o.type}',
            accentColor: ScratchPalette.purpleBorder,
          ),
        );
      }
    }
    if (choices.isEmpty) return;
    final picked = await AssumptionPickerDialog.show(
      context: context,
      title: step.kind == 'induction'
          ? 'Change induction variable'
          : 'Change cases target',
      choices: choices,
    );
    if (picked == null || picked.isEmpty) return;
    await vm.updateBlock(stepKey, (s) => s.copyWith(target: picked));
  }

  @override
  Widget build(BuildContext context) {
    final snap = eval?.stepSnapshots[stepKey];
    final hasError = eval?.errors.any((e) => e.stepKey == stepKey) ?? false;
    final isSelected = vm.focusedStepKey == stepKey;
    final lv = vm.activeLevel;
    final isAssumptionRule = step.kind == 'rw' &&
        step.rule != null &&
        !(lv?.allowedRules.contains(step.rule) ?? false);
    final colors = ScratchPalette.colorsForKind(
      step.kind,
      isAssumption: isAssumptionRule,
    );

    if (_isMultiBranchCBlock(snap)) {
      return CBlockWidget(
        vm: vm,
        step: step,
        stepKey: stepKey,
        branchKey: branchKey,
        siblingIndex: siblingIndex,
        siblingCount: siblingCount,
        snap: snap,
        eval: eval,
        fill: colors.fill,
        border: colors.border,
        fg: colors.fg,
        hasError: hasError,
        isSelected: isSelected,
        onPickTarget: () => unawaited(_pickCasesOrInductionTarget(context)),
        buildBranchChain: (childKey, childSteps) => _BranchChain(
          vm: vm,
          branchKey: childKey,
          steps: childSteps,
          eval: eval,
          onRequestBlockTray: onRequestBlockTray,
        ),
      );
    }

    return LinearBlockWidget(
      vm: vm,
      step: step,
      stepKey: stepKey,
      branchKey: branchKey,
      siblingIndex: siblingIndex,
      siblingCount: siblingCount,
      snap: snap,
      colors: colors,
      hasError: hasError,
      isSelected: isSelected,
      semanticLabel: _semanticBlockSummary(),
      onPickCasesOrInductionTarget: () =>
          unawaited(_pickCasesOrInductionTarget(context)),
    );
  }
}
