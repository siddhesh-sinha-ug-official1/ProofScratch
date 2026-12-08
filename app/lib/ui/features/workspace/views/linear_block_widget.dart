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
/// inline pill editors, step-cursor selection, drag-to-reorder handle, and
/// accessible action controls.
class LinearBlockWidget extends StatelessWidget {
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

  String _dragSummary() {
    if (step.kind == 'rw') {
      final arrow = step.rev ? '← ' : '';
      return 'rw [$arrow${step.rule ?? '?'}]';
    }
    if (step.target.isNotEmpty) return '${step.kind} ${step.target}';
    return step.kind;
  }

  @override
  Widget build(BuildContext context) {
    final lv = vm.activeLevel;
    final isCap = ScratchPalette.isFinishCapForKind(step.tacticKind);
    final dragPayload = StackBlockDragData(
      stepKey: stepKey,
      branchKey: branchKey,
      index: siblingIndex,
      label: _dragSummary(),
      fill: colors.fill,
      border: colors.border,
      fg: colors.fg,
    );

    return Semantics(
      button: true,
      selected: isSelected,
      label: semanticLabel,
      child: ScratchBlockFrame(
        shape: isCap ? ScratchShape.cap : ScratchShape.stack,
        fillColor: colors.fill,
        borderColor: colors.border,
        foregroundColor: colors.fg,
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
                    color: colors.fg.withValues(alpha: 0.72),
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
                  child: _buildBlockContent(context, lv, snap, colors.fg),
                ),
              ),
            ),
            if (isSelected && siblingCount > 1) ...[
              SmallBlockAction(
                tooltip: 'Move block up',
                icon: Icons.arrow_upward_rounded,
                fg: colors.fg,
                onTap: siblingIndex > 0
                    ? () => unawaited(vm.moveBlock(stepKey, -1))
                    : null,
              ),
              SmallBlockAction(
                tooltip: 'Move block down',
                icon: Icons.arrow_downward_rounded,
                fg: colors.fg,
                onTap: siblingIndex < siblingCount - 1
                    ? () => unawaited(vm.moveBlock(stepKey, 1))
                    : null,
              ),
            ],
            if (hasError)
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
      ),
    );
  }

  Widget _buildBlockContent(
    BuildContext context,
    LevelMeta? lv,
    StepSnap? snap,
    Color fg,
  ) {
    if (step.kind == 'rw') {
      final argText =
          step.args.map((a) => a.format(parenthesize: true)).join(' ');
      final ruleStmt = vm.ruleMap[step.rule]?.statement ?? '';
      return Wrap(
        spacing: 6,
        runSpacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text('rw', style: TextStyle(fontWeight: FontWeight.w900, color: fg)),
          if (lv?.allowReverse ?? false)
            InkWell(
              onTap: () => unawaited(
                vm.updateBlock(stepKey, (s) => s.copyWith(rev: !s.rev)),
              ),
              child: BlockPillSlot(
                text: step.rev ? '←' : '→',
                tooltip: 'Tap to flip rewrite direction',
              ),
            ),
          BlockPillSlot(text: step.rule ?? '?'),
          if (argText.isNotEmpty || (lv?.allowArgs ?? false))
            InkWell(
              onTap: () async {
                final res = await showTermInputDialog(
                  context: context,
                  title: 'Edit arguments for ${step.rule}',
                  subtitle:
                      'Space-separated arguments (leave blank to let Lean infer automatically).',
                  statementBanner:
                      ruleStmt.isNotEmpty ? '${step.rule} : $ruleStmt' : null,
                  vm: vm,
                  initialValue: argText,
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
              onTap: () => unawaited(_pickInlineOcc(context)),
              child: BlockPillSlot(
                text: step.occ == 0 ? '+ #occ' : '#${step.occ}',
                faint: step.occ == 0,
                tooltip: 'Tap to choose occurrence index',
              ),
            ),
          if (step.target.isNotEmpty || (lv?.allowAtHyp ?? false))
            InkWell(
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
            style: mathMonoStyle.copyWith(
              color: fg,
              fontWeight: FontWeight.w900,
            ),
          ),
          InkWell(
            onTap: onPickCasesOrInductionTarget,
            child: BlockPillSlot(
              text: step.target.isEmpty ? '?' : step.target,
              tooltip: 'Tap to change cases target',
            ),
          ),
          if (unpackNote.isNotEmpty)
            BlockPillSlot(text: unpackNote, faint: true),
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
          style: mathMonoStyle.copyWith(color: fg, fontWeight: FontWeight.w900),
        ),
        if (step.kind == 'exact' || step.kind == 'apply' || step.kind == 'use')
          InkWell(
            onTap: () async {
              final res = await showTermInputDialog(
                context: context,
                title: 'Edit ${step.kind} term',
                subtitle: 'Update the expression inside ${step.kind}.',
                vm: vm,
                initialValue: step.expr?.format() ?? '',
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
            onTap: () async {
              final res = await showTermInputDialog(
                context: context,
                title: 'Edit have block',
                subtitle: 'Update the fact name and proof term.',
                vm: vm,
                initialValue: step.expr?.format() ?? '',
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
            onTap: () async {
              final res = await showTermInputDialog(
                context: context,
                title: 'Rename intro variable',
                subtitle: 'Leave blank for Lean auto-naming.',
                vm: vm,
                initialValue: step.name,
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
            onTap: () => unawaited(_pickInlineTarget(context)),
            child: BlockPillSlot(
              text: 'at ${step.target}',
              tooltip: 'Tap to change target',
            ),
          )
        else if (supportsAtHyp)
          InkWell(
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
    await vm.updateBlock(stepKey, (s) => s.copyWith(occ: parsed));
  }

  Future<void> _pickInlineTarget(BuildContext context) async {
    final assumptions = vm.activeSnapshot.assumptions;
    final picked = await AssumptionPickerDialog.show(
      context: context,
      title: 'Apply block to Goal or an Assumption?',
      choices: [
        const PickerChoice(value: '', label: 'Goal (default)'),
        for (final h in assumptions)
          if (step.kind != 'rw' || step.rule != h.name)
            PickerChoice(
              value: h.name,
              label: 'at ${h.name}',
              detail: '(${h.prop})',
              accentColor: ScratchPalette.assumptionBorder,
            ),
      ],
    );
    if (picked == null) return;
    await vm.updateBlock(stepKey, (s) => s.copyWith(target: picked));
  }
}
