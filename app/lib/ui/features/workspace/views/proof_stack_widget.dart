import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../domain/models/game_models.dart';
import '../../../../domain/models/step_node.dart';
import '../../../core/scratch_painter.dart';
import '../../../core/theme.dart';
import '../view_models/proof_app_view_model.dart';
import 'dialogs.dart';
import 'shared_widgets.dart';
import 'term_input_dialog.dart';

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
            // Full-width Workspace Action Toolbar
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 8,
              ),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.95),
                border: const Border(
                  bottom: BorderSide(color: ScratchPalette.borderLight),
                ),
              ),
              child: Wrap(
                spacing: 8,
                runSpacing: 6,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      OutlinedButton.icon(
                        onPressed:
                            vm.canUndo ? () => unawaited(vm.undoLast()) : null,
                        icon: const Icon(Icons.undo_rounded, size: 16),
                        label: const Text('Undo'),
                      ),
                      OutlinedButton.icon(
                        onPressed:
                            vm.canRedo ? () => unawaited(vm.redo()) : null,
                        icon: const Icon(Icons.redo_rounded, size: 16),
                        label: const Text('Redo'),
                      ),
                      OutlinedButton.icon(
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
                        icon: const Icon(Icons.restart_alt_rounded, size: 16),
                        label: const Text('Retry'),
                      ),
                    ],
                  ),
                  Wrap(
                    spacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      TextButton.icon(
                        onPressed: () => unawaited(
                          showPeekLeanDialog(context, vm),
                        ),
                        icon: const Icon(Icons.code_rounded, size: 17),
                        label: const Text('Peek Lean'),
                      ),
                      TextButton.icon(
                        onPressed: () => unawaited(
                          showQuickHelpDialog(context),
                        ),
                        icon: const Icon(Icons.help_outline_rounded, size: 17),
                        label: const Text('Guide'),
                      ),
                      TextButton.icon(
                        onPressed: () => unawaited(
                          showBugReportDialog(context, vm),
                        ),
                        icon: const Icon(Icons.bug_report_outlined, size: 17),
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
                        // Scratch Hat Block ("when proving ...")
                        ScratchBlockFrame(
                          shape: ScratchShape.hat,
                          fillColor: ScratchPalette.hatFill,
                          borderColor: ScratchPalette.hatBorder,
                          foregroundColor: ScratchPalette.darkGoldInk,
                          child: Row(
                            children: [
                              const Text('🏁 ', style: TextStyle(fontSize: 16)),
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

                        // Root Proof Block Chain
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

  @override
  Widget build(BuildContext context) {
    final isFocused =
        vm.focusedBranchKey == branchKey && vm.focusedStepKey == null;
    final branchState = eval?.branches[branchKey];
    final isSolved = branchState?.solved == true;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < steps.length; i++) ...[
          _StepBlockItem(
            vm: vm,
            step: steps[i],
            stepKey: TreeOps.joinStepKey(branchKey, i),
            siblingIndex: i,
            siblingCount: steps.length,
            eval: eval,
            onRequestBlockTray: onRequestBlockTray,
          ),
          // Glowing insertion hairline when this step is selected for mid-stack insert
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
        if (!isSolved)
          Semantics(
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
                  duration: const Duration(milliseconds: 160),
                  margin: const EdgeInsets.only(top: 8, bottom: 6),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: isFocused
                        ? ScratchPalette.motionFill.withValues(alpha: 0.12)
                        : Colors.white.withValues(alpha: 0.7),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: isFocused
                          ? ScratchPalette.motionFill
                          : ScratchPalette.borderLight,
                      width: isFocused ? 2.0 : 1.2,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        isFocused
                            ? Icons.add_circle_rounded
                            : Icons.radio_button_unchecked,
                        size: 16,
                        color: isFocused
                            ? ScratchPalette.motionFill
                            : ScratchPalette.inkMuted,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          isFocused
                              ? 'Active snap target — tap a block in the Block Tray!'
                              : 'Tap here to snap blocks into this branch',
                          style: TextStyle(
                            fontSize: 12.2,
                            fontWeight:
                                isFocused ? FontWeight.w800 : FontWeight.w600,
                            color: isFocused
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

class _StepBlockItem extends StatelessWidget {
  const _StepBlockItem({
    required this.vm,
    required this.step,
    required this.stepKey,
    required this.siblingIndex,
    required this.siblingCount,
    required this.eval,
    this.onRequestBlockTray,
  });

  final ProofAppViewModel vm;
  final StepNode step;
  final String stepKey;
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
      return _CBlockWidget(
        vm: vm,
        step: step,
        stepKey: stepKey,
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
        onRequestBlockTray: onRequestBlockTray,
      );
    }

    final isCap = ScratchPalette.isFinishCapForKind(step.tacticKind);

    return Semantics(
      button: true,
      selected: isSelected,
      label: _semanticBlockSummary(),
      child: ScratchBlockFrame(
        shape: isCap ? ScratchShape.cap : ScratchShape.stack,
        fillColor: colors.fill,
        borderColor: colors.border,
        foregroundColor: colors.fg,
        isError: hasError,
        isSelected: isSelected,
        child: InkWell(
          borderRadius: BorderRadius.circular(6),
          onTap: () => vm.selectStep(stepKey),
          child: Row(
            children: [
              Expanded(child: _buildBlockContent(context, lv, snap, colors.fg)),
              if (isSelected && siblingCount > 1) ...[
                _SmallBlockAction(
                  tooltip: 'Move block up',
                  icon: Icons.arrow_upward_rounded,
                  fg: colors.fg,
                  onTap: siblingIndex > 0
                      ? () => unawaited(vm.moveBlock(stepKey, -1))
                      : null,
                ),
                _SmallBlockAction(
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
                  padding: EdgeInsets.only(right: 4),
                  child: Icon(
                    Icons.error_rounded,
                    size: 18,
                    color: Color(0xFFFEE2E2),
                  ),
                ),
              _SmallBlockAction(
                tooltip: 'Remove block',
                icon: Icons.close_rounded,
                fg: colors.fg,
                onTap: () => unawaited(vm.removeBlock(stepKey)),
              ),
            ],
          ),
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
              child: _PillSlot(
                text: step.rev ? '←' : '→',
                tooltip: 'Tap to flip rewrite direction',
              ),
            ),
          _PillSlot(text: step.rule ?? '?'),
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
              child: _PillSlot(
                text: argText.isEmpty ? '+ arg' : argText,
                faint: argText.isEmpty,
                tooltip: 'Tap to edit arguments',
              ),
            ),
          if (step.occ > 0 || (lv?.allowOcc ?? false))
            InkWell(
              onTap: () => unawaited(_pickInlineOcc(context)),
              child: _PillSlot(
                text: step.occ == 0 ? '+ #occ' : '#${step.occ}',
                faint: step.occ == 0,
                tooltip: 'Tap to choose occurrence index',
              ),
            ),
          if (step.target.isNotEmpty || (lv?.allowAtHyp ?? false))
            InkWell(
              onTap: () => unawaited(_pickInlineTarget(context)),
              child: _PillSlot(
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
            onTap: () => unawaited(_pickCasesOrInductionTarget(context)),
            child: _PillSlot(
              text: step.target.isEmpty ? '?' : step.target,
              tooltip: 'Tap to change cases target',
            ),
          ),
          if (unpackNote.isNotEmpty) _PillSlot(text: unpackNote, faint: true),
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
            child: _PillSlot(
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
            child: _PillSlot(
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
            child: _PillSlot(
              text: step.name.isEmpty ? '(auto)' : step.name,
              tooltip: 'Tap to rename',
            ),
          ),
        if (supportsAtHyp && step.target.isNotEmpty)
          InkWell(
            onTap: () => unawaited(_pickInlineTarget(context)),
            child: _PillSlot(
              text: 'at ${step.target}',
              tooltip: 'Tap to change target',
            ),
          )
        else if (supportsAtHyp)
          InkWell(
            onTap: () => unawaited(_pickInlineTarget(context)),
            child: const _PillSlot(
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
}

class _CBlockWidget extends StatelessWidget {
  const _CBlockWidget({
    required this.vm,
    required this.step,
    required this.stepKey,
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
    this.onRequestBlockTray,
  });

  final ProofAppViewModel vm;
  final StepNode step;
  final String stepKey;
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
  final VoidCallback? onRequestBlockTray;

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

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Top C-block Header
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
            child: InkWell(
              borderRadius: BorderRadius.circular(6),
              onTap: () => vm.selectStep(stepKey),
              child: Row(
                children: [
                  Expanded(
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
                                child: _PillSlot(
                                  text: step.target.isEmpty ? '?' : step.target,
                                  tooltip: 'Tap to change ${step.kind} target',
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
                  if (isSelected && siblingCount > 1) ...[
                    _SmallBlockAction(
                      tooltip: 'Move block up',
                      icon: Icons.arrow_upward_rounded,
                      fg: fg,
                      onTap: siblingIndex > 0
                          ? () => unawaited(vm.moveBlock(stepKey, -1))
                          : null,
                    ),
                    _SmallBlockAction(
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
                      padding: const EdgeInsets.only(right: 4),
                      child: Icon(Icons.error_rounded, size: 18, color: fg),
                    ),
                  _SmallBlockAction(
                    tooltip: 'Remove block',
                    icon: Icons.close_rounded,
                    fg: fg,
                    onTap: () => unawaited(vm.removeBlock(stepKey)),
                  ),
                ],
              ),
            ),
          ),
        ),

        // O(1) Single-Pass Spine + Indented Branch Mouths (no IntrinsicHeight!)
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
                      onRequestBlockTray: onRequestBlockTray,
                    ),
                ],
              ),
            ),
          ],
        ),

        // Bottom C-block Foot with Flush Interlocking Bump + Error/Selection Border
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
    this.onRequestBlockTray,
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
  final VoidCallback? onRequestBlockTray;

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
        // 6px top clearance on branch 0 ensures cHeader puzzle bump is never clipped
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
            child: _BranchChain(
              vm: vm,
              branchKey: childKey,
              steps: branchSteps,
              eval: eval,
              onRequestBlockTray: onRequestBlockTray,
            ),
          ),
      ],
    );
  }
}

class _SmallBlockAction extends StatelessWidget {
  const _SmallBlockAction({
    required this.tooltip,
    required this.icon,
    required this.fg,
    required this.onTap,
  });

  final String tooltip;
  final IconData icon;
  final Color fg;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: onTap != null,
        label: tooltip,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(999),
          child: Padding(
            padding: const EdgeInsets.all(4),
            child: Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                color:
                    Colors.black.withValues(alpha: onTap == null ? 0.08 : 0.2),
                shape: BoxShape.circle,
              ),
              child: Icon(
                icon,
                size: 14,
                color: fg.withValues(alpha: onTap == null ? 0.45 : 1.0),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PillSlot extends StatelessWidget {
  const _PillSlot({
    required this.text,
    this.faint = false,
    this.tooltip,
  });

  final String text;
  final bool faint;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final pill = Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
      decoration: BoxDecoration(
        color: faint
            ? Colors.black.withValues(alpha: 0.2)
            : Colors.white.withValues(alpha: 0.95),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        text,
        style: mathMonoStyle.copyWith(
          fontSize: 12,
          color: faint ? Colors.white : ScratchPalette.inkDark,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
    return tooltip == null ? pill : Tooltip(message: tooltip!, child: pill);
  }
}
