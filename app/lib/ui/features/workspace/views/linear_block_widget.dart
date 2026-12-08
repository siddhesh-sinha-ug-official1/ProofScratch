import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../../domain/models/game_models.dart';
import '../../../../domain/models/step_node.dart';
import '../../../core/scratch_painter.dart';
import '../../../core/theme.dart';
import '../view_models/proof_app_view_model.dart';
import 'block_drag_data.dart';
import 'shared_widgets.dart';
import 'term_input_dialog.dart';

/// Renders a single snapped linear, rewrite, or finish-cap Scratch block with
/// whole-block drag-to-reorder, top/bottom half drop-insertion zones, inline
/// parameter editors scoped to pre-step state, and step-inspection selection.
class LinearBlockWidget extends StatefulWidget {
  const LinearBlockWidget({
    super.key,
    required this.vm,
    required this.step,
    required this.stepKey,
    required this.branchKey,
    required this.siblingIndex,
    required this.siblingCount,
    required this.snap,
    required this.colors,
    required this.hasError,
    required this.isSelected,
    required this.semanticLabel,
    required this.onPickCasesOrInductionTarget,
    required this.canAcceptDropAt,
    required this.onAcceptDropAt,
  });

  final ProofAppViewModel vm;
  final StepNode step;
  final String stepKey;
  final String branchKey;
  final int siblingIndex;
  final int siblingCount;
  final StepSnap? snap;
  final ({Color fill, Color border, Color fg}) colors;
  final bool hasError;
  final bool isSelected;
  final String semanticLabel;
  final VoidCallback onPickCasesOrInductionTarget;
  final bool Function(BlockDragData? data, int insertIndex) canAcceptDropAt;
  final void Function(BlockDragData data, int insertIndex) onAcceptDropAt;

  @override
  State<LinearBlockWidget> createState() => _LinearBlockWidgetState();
}

class _LinearBlockWidgetState extends State<LinearBlockWidget> {
  bool _hoverTop = false;
  bool _hoverBottom = false;

  StateSnapshot get _preStepSnapshot =>
      widget.vm.snapshotBeforeStep(widget.stepKey)?.state ??
      widget.vm.activeSnapshot;

  String _dragSummary() {
    final step = widget.step;
    if (step.kind == 'rw') {
      final arrow = step.rev ? '← ' : '';
      return 'rw [$arrow${step.rule ?? '?'}]';
    }
    if (step.target.isNotEmpty) return '${step.kind} ${step.target}';
    return step.kind;
  }

  @override
  Widget build(BuildContext context) {
    final vm = widget.vm;
    final step = widget.step;
    final stepKey = widget.stepKey;
    final colors = widget.colors;
    final lv = vm.activeLevel;
    final isCap = ScratchPalette.isFinishCapForKind(step.tacticKind);

    final dragPayload = StackBlockDragData(
      stepKey: stepKey,
      branchKey: widget.branchKey,
      index: widget.siblingIndex,
      label: _dragSummary(),
      fill: colors.fill,
      border: colors.border,
      fg: colors.fg,
    );

    final blockFrame = ScratchBlockFrame(
      shape: isCap ? ScratchShape.cap : ScratchShape.stack,
      fillColor: colors.fill,
      borderColor: colors.border,
      foregroundColor: colors.fg,
      isError: widget.hasError,
      isSelected: widget.isSelected,
      child: Row(
        children: [
          Padding(
            padding: const EdgeInsets.only(right: 5),
            child: Icon(
              Icons.drag_indicator_rounded,
              size: 16,
              color: colors.fg.withValues(alpha: 0.72),
            ),
          ),
          Expanded(
            child: InkWell(
              borderRadius: BorderRadius.circular(6),
              onTap: () => vm.selectStep(stepKey),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: _buildBlockContent(context, lv, widget.snap, colors.fg),
              ),
            ),
          ),
          if (widget.isSelected && widget.siblingCount > 1) ...[
            SmallBlockAction(
              tooltip: 'Move block up',
              icon: Icons.arrow_upward_rounded,
              fg: colors.fg,
              onTap: widget.siblingIndex > 0
                  ? () => unawaited(vm.moveBlock(stepKey, -1))
                  : null,
            ),
            SmallBlockAction(
              tooltip: 'Move block down',
              icon: Icons.arrow_downward_rounded,
              fg: colors.fg,
              onTap: widget.siblingIndex < widget.siblingCount - 1
                  ? () => unawaited(vm.moveBlock(stepKey, 1))
                  : null,
            ),
          ],
          if (widget.hasError)
            const Padding(
              padding: EdgeInsets.only(right: 2),
              child: Icon(
                Icons.error_rounded,
                size: 18,
                color: Color(0xFFFEE2E2),
              ),
            ),
          SmallBlockAction(
            tooltip: 'Remove block',
            icon: Icons.close_rounded,
            fg: colors.fg,
            onTap: () => unawaited(vm.removeBlock(stepKey)),
          ),
        ],
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DropInsertionIndicator(visible: _hoverTop),
        Stack(
          children: [
            Semantics(
              button: true,
              selected: widget.isSelected,
              label: widget.semanticLabel,
              child: Draggable<BlockDragData>(
                data: dragPayload,
                maxSimultaneousDrags: 1,
                dragAnchorStrategy: pointerDragAnchorStrategy,
                feedback: DraggedBlockFeedback(data: dragPayload),
                childWhenDragging: Opacity(opacity: 0.35, child: blockFrame),
                child: blockFrame,
              ),
            ),
            Positioned.fill(
              child: Column(
                children: [
                  Expanded(
                    child: DragTarget<BlockDragData>(
                      onWillAcceptWithDetails: (d) {
                        final ok =
                            widget.canAcceptDropAt(d.data, widget.siblingIndex);
                        if (ok && !_hoverTop) setState(() => _hoverTop = true);
                        return ok;
                      },
                      onLeave: (_) {
                        if (_hoverTop) setState(() => _hoverTop = false);
                      },
                      onAcceptWithDetails: (d) {
                        if (_hoverTop) setState(() => _hoverTop = false);
                        widget.onAcceptDropAt(d.data, widget.siblingIndex);
                      },
                      builder: (_, __, ___) => const SizedBox.expand(),
                    ),
                  ),
                  Expanded(
                    child: DragTarget<BlockDragData>(
                      onWillAcceptWithDetails: (d) {
                        final ok = widget.canAcceptDropAt(
                          d.data,
                          widget.siblingIndex + 1,
                        );
                        if (ok && !_hoverBottom) {
                          setState(() => _hoverBottom = true);
                        }
                        return ok;
                      },
                      onLeave: (_) {
                        if (_hoverBottom) setState(() => _hoverBottom = false);
                      },
                      onAcceptWithDetails: (d) {
                        if (_hoverBottom) setState(() => _hoverBottom = false);
                        widget.onAcceptDropAt(d.data, widget.siblingIndex + 1);
                      },
                      builder: (_, __, ___) => const SizedBox.expand(),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        DropInsertionIndicator(visible: _hoverBottom),
      ],
    );
  }

  Widget _buildBlockContent(
    BuildContext context,
    LevelMeta? lv,
    StepSnap? snap,
    Color fg,
  ) {
    final vm = widget.vm;
    final step = widget.step;
    final stepKey = widget.stepKey;

    if (step.kind == 'rw') {
      final argText =
          step.args.map((a) => a.format(parenthesize: true)).join(' ');
      final ruleStmt = vm.ruleMap[step.rule]?.statement ?? '';
      return Wrap(
        spacing: 6,
        runSpacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(
            'rw',
            style: mathMonoBoldStyle.copyWith(color: fg, fontSize: 13.5),
          ),
          if (lv?.allowReverse ?? false)
            InkWell(
              borderRadius: BorderRadius.circular(999),
              onTap: () => unawaited(
                vm.updateBlock(stepKey, (s) => s.copyWith(rev: !s.rev)),
              ),
              child: BlockPillSlot(
                text: step.rev ? '←' : '→',
                tooltip: 'Tap to flip rewrite direction',
              ),
            ),
          BlockPillSlot(text: step.rule ?? '?', editable: false),
          if (argText.isNotEmpty || (lv?.allowArgs ?? false))
            InkWell(
              borderRadius: BorderRadius.circular(999),
              onTap: () async {
                final res = await showTermInputDialog(
                  context: context,
                  title: 'Edit arguments for ${step.rule}',
                  subtitle:
                      'Space-separated arguments (leave blank to let Lean infer automatically).',
                  statementBanner:
                      ruleStmt.isNotEmpty ? '${step.rule} : $ruleStmt' : null,
                  vm: vm,
                  snapshot: _preStepSnapshot,
                  initialValue: argText,
                  submitLabel: 'Update Block',
                  allowEmpty: true,
                  multiArgMode: true,
                  includeRules: false,
                );
                if (res == null || res.parsedArgs == null) return;
                await vm.updateBlock(
                  stepKey,
                  (s) => s.copyWith(args: res.parsedArgs!),
                );
              },
              child: BlockPillSlot(
                text: argText.isEmpty ? '+ arg' : argText,
                faint: argText.isEmpty,
                tooltip: 'Tap to edit arguments',
              ),
            ),
          if (step.occ > 0 || (lv?.allowOcc ?? false))
            InkWell(
              borderRadius: BorderRadius.circular(999),
              onTap: () => unawaited(_pickInlineOcc(context)),
              child: BlockPillSlot(
                text: step.occ == 0 ? '+ #occ' : '#${step.occ}',
                faint: step.occ == 0,
                tooltip: 'Tap to choose occurrence index',
              ),
            ),
          if (step.target.isNotEmpty || (lv?.allowAtHyp ?? false))
            InkWell(
              borderRadius: BorderRadius.circular(999),
              onTap: () => unawaited(_pickInlineTarget(context)),
              child: BlockPillSlot(
                text: step.target.isEmpty ? '+ at h' : 'at ${step.target}',
                faint: step.target.isEmpty,
                tooltip: 'Tap to change target (Goal or assumption)',
              ),
            ),
        ],
      );
    }

    if (step.kind == 'cases') {
      final unpackNote = (snap?.comment ?? '').trim();
      return Wrap(
        spacing: 6,
        runSpacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(
            'cases',
            style: mathMonoBoldStyle.copyWith(color: fg, fontSize: 13.5),
          ),
          InkWell(
            borderRadius: BorderRadius.circular(999),
            onTap: widget.onPickCasesOrInductionTarget,
            child: BlockPillSlot(
              text: step.target.isEmpty ? '?' : step.target,
              tooltip: 'Tap to change cases target',
            ),
          ),
          if (unpackNote.isNotEmpty)
            BlockPillSlot(text: unpackNote, editable: false),
        ],
      );
    }

    final supportsAtHyp =
        (step.tacticKind?.supportsAtHyp ?? false) && (lv?.allowAtHyp ?? false);

    return Wrap(
      spacing: 6,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(
          step.kind,
          style: mathMonoBoldStyle.copyWith(color: fg, fontSize: 13.5),
        ),
        if (step.kind == 'exact' || step.kind == 'apply' || step.kind == 'use')
          InkWell(
            borderRadius: BorderRadius.circular(999),
            onTap: () async {
              final res = await showTermInputDialog(
                context: context,
                title: 'Edit ${step.kind} term',
                subtitle: 'Update the expression inside ${step.kind}.',
                vm: vm,
                snapshot: _preStepSnapshot,
                initialValue: step.expr?.format() ?? '',
                submitLabel: 'Update Block',
              );
              if (res == null || res.parsedExpr == null) return;
              await vm.updateBlock(
                stepKey,
                (s) => s.copyWith(expr: res.parsedExpr),
              );
            },
            child: BlockPillSlot(
              text: step.expr?.format() ?? '?',
              tooltip: 'Tap to edit term',
            ),
          )
        else if (step.kind == 'have')
          InkWell(
            borderRadius: BorderRadius.circular(999),
            onTap: () async {
              final res = await showTermInputDialog(
                context: context,
                title: 'Edit have block',
                subtitle: 'Update the fact name and proof term.',
                vm: vm,
                snapshot: _preStepSnapshot,
                initialValue: step.expr?.format() ?? '',
                submitLabel: 'Update Block',
                showBinderNameField: true,
                initialBinderName: step.name,
              );
              if (res == null || res.parsedExpr == null) return;
              await vm.updateBlock(
                stepKey,
                (s) => s.copyWith(name: res.binderName, expr: res.parsedExpr),
              );
            },
            child: BlockPillSlot(
              text:
                  '${step.name.isEmpty ? 'auto' : step.name} := ${step.expr?.format() ?? '?'}',
              tooltip: 'Tap to edit have',
            ),
          )
        else if (step.kind == 'intro')
          InkWell(
            borderRadius: BorderRadius.circular(999),
            onTap: () async {
              final res = await showTermInputDialog(
                context: context,
                title: 'Rename intro variable',
                subtitle: 'Leave blank for Lean auto-naming.',
                vm: vm,
                snapshot: _preStepSnapshot,
                initialValue: step.name,
                submitLabel: 'Update Block',
                allowEmpty: true,
                binderOnlyMode: true,
                includeRules: false,
                includeOperators: false,
              );
              if (res == null) return;
              await vm.updateBlock(
                stepKey,
                (s) => s.copyWith(name: res.rawText),
              );
            },
            child: BlockPillSlot(
              text: step.name.isEmpty ? '(auto)' : step.name,
              tooltip: 'Tap to rename',
            ),
          ),
        if (supportsAtHyp && step.target.isNotEmpty)
          InkWell(
            borderRadius: BorderRadius.circular(999),
            onTap: () => unawaited(_pickInlineTarget(context)),
            child: BlockPillSlot(
              text: 'at ${step.target}',
              tooltip: 'Tap to change target',
            ),
          )
        else if (supportsAtHyp)
          InkWell(
            borderRadius: BorderRadius.circular(999),
            onTap: () => unawaited(_pickInlineTarget(context)),
            child: const BlockPillSlot(
              text: '+ at h',
              faint: true,
              tooltip: 'Tap to apply at an assumption',
            ),
          ),
      ],
    );
  }

  Future<void> _pickInlineOcc(BuildContext context) async {
    final picked = await AssumptionPickerDialog.show(
      context: context,
      title: 'Rewrite which occurrence?',
      choices: const [
        PickerChoice(value: '0', label: 'Auto', detail: '(first match)'),
        PickerChoice(value: '1', label: '#1', detail: '(1st occurrence)'),
        PickerChoice(value: '2', label: '#2', detail: '(2nd occurrence)'),
        PickerChoice(value: '3', label: '#3', detail: '(3rd occurrence)'),
        PickerChoice(value: '4', label: '#4', detail: '(4th occurrence)'),
      ],
    );
    if (picked == null) return;
    final parsed = int.tryParse(picked);
    if (parsed == null) return;
    await widget.vm.updateBlock(widget.stepKey, (s) => s.copyWith(occ: parsed));
  }

  Future<void> _pickInlineTarget(BuildContext context) async {
    final assumptions = _preStepSnapshot.assumptions;
    final picked = await AssumptionPickerDialog.show(
      context: context,
      title: 'Apply block to Goal or an Assumption?',
      choices: [
        const PickerChoice(value: '', label: 'Goal (default)'),
        for (final h in assumptions)
          if (widget.step.kind != 'rw' || widget.step.rule != h.name)
            PickerChoice(
              value: h.name,
              label: 'at ${h.name}',
              detail: '(${h.prop})',
              accentColor: ScratchPalette.assumptionBorder,
            ),
      ],
    );
    if (picked == null) return;
    await widget.vm.updateBlock(
      widget.stepKey,
      (s) => s.copyWith(target: picked),
    );
  }
}
