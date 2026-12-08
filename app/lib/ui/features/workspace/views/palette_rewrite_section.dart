import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../../domain/models/game_models.dart';
import '../../../../domain/models/step_node.dart';
import '../../../core/theme.dart';
import '../view_models/proof_app_view_model.dart';
import 'block_drag_data.dart';
import 'palette_tactic_dialogs.dart';
import 'shared_widgets.dart';

class PaletteRewriteSection extends StatelessWidget {
  const PaletteRewriteSection({
    super.key,
    required this.vm,
    required this.level,
    required this.filteredAssumptions,
    required this.rules,
    required this.filteredRules,
    required this.search,
    required this.targetHyp,
    required this.onSnap,
    this.compactMode = false,
  });

  final ProofAppViewModel vm;
  final LevelMeta level;
  final List<AssumptionItem> filteredAssumptions;
  final Map<String, RuleMeta> rules;
  final List<String> filteredRules;
  final String search;
  final String targetHyp;
  final bool compactMode;
  final SnapBlockCallback onSnap;

  @override
  Widget build(BuildContext context) {
    final noMatches = search.isNotEmpty &&
        filteredAssumptions.isEmpty &&
        filteredRules.isEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHeader(
          'REWRITE BLOCKS (rw)',
          ScratchPalette.motionFill,
        ),
        if (level.allowReverse || level.allowOcc) ...[
          Container(
            padding: const EdgeInsets.all(8),
            margin: const EdgeInsets.only(bottom: 10),
            decoration: BoxDecoration(
              color: ScratchPalette.surfaceMuted,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: ScratchPalette.borderLight),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (level.allowReverse)
                  SegmentedButton<bool>(
                    showSelectedIcon: false,
                    style: SegmentedButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 6,
                      ),
                      textStyle: const TextStyle(
                        fontFamily: 'DejaVuSans',
                        fontFamilyFallback: ['DejaVuSansMono'],
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    segments: const [
                      ButtonSegment<bool>(
                        value: false,
                        label: Text('→ Forward'),
                      ),
                      ButtonSegment<bool>(
                        value: true,
                        label: Text('← Reverse'),
                      ),
                    ],
                    selected: <bool>{vm.rewriteReverse},
                    onSelectionChanged: (selection) {
                      if (selection.isNotEmpty) {
                        vm.setRewriteReverse(selection.first);
                      }
                    },
                  ),
                if (level.allowOcc) ...[
                  if (level.allowReverse) const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      const Text(
                        'Occurrence:',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: ScratchPalette.inkMuted,
                        ),
                      ),
                      for (final occ in const [0, 1, 2, 3, 4])
                        ChoiceChip(
                          label: Text(occ == 0 ? 'Auto' : '#$occ'),
                          selected: vm.rewriteOcc == occ,
                          onSelected: (_) => vm.setRewriteOcc(occ),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
        if (noMatches)
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: ScratchPalette.surfaceMuted,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: ScratchPalette.borderLight),
            ),
            child: const Text(
              'No matching theorems or assumptions.',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: ScratchPalette.inkMuted,
              ),
            ),
          )
        else ...[
          if (filteredAssumptions.isNotEmpty) ...[
            const Padding(
              padding: EdgeInsets.only(bottom: 6),
              child: Text(
                'From Your Assumptions',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: ScratchPalette.assumptionBorder,
                ),
              ),
            ),
            for (final h in filteredAssumptions)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: RewriteRuleTile(
                  ruleId: h.name,
                  statement: h.prop,
                  reverse: vm.rewriteReverse && level.allowReverse,
                  target: targetHyp,
                  occ: level.allowOcc ? vm.rewriteOcc : 0,
                  disabled: targetHyp == h.name,
                  allowArgs: level.allowArgs,
                  compactMode: compactMode,
                  fill: ScratchPalette.assumptionFill,
                  border: ScratchPalette.assumptionBorder,
                  onSnap: () => unawaited(
                    onSnap(
                      StepNode(
                        uid: TreeOps.nextUid(),
                        kind: 'rw',
                        rule: h.name,
                        rev: vm.rewriteReverse && level.allowReverse,
                        target: targetHyp,
                        occ: level.allowOcc ? vm.rewriteOcc : 0,
                      ),
                    ),
                  ),
                  onSnapWithArgs: () => unawaited(
                    openRwWithArgsDialog(context, vm, h.name, h.prop, onSnap),
                  ),
                  onInspect: () => unawaited(
                    showRulePreviewDialog(
                      context,
                      title: h.name,
                      subtitle: 'In-scope assumption',
                      statement: '${h.name} : ${h.prop}',
                    ),
                  ),
                ),
              ),
            const SizedBox(height: 8),
          ],
          if (filteredRules.isNotEmpty) ...[
            const Padding(
              padding: EdgeInsets.only(bottom: 6),
              child: Text(
                'Unlocked Theorems',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: ScratchPalette.motionBorder,
                ),
              ),
            ),
            for (final ruleId in filteredRules)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: RewriteRuleTile(
                  ruleId: ruleId,
                  statement: rules[ruleId]?.statement ?? '',
                  reverse: vm.rewriteReverse && level.allowReverse,
                  target: targetHyp,
                  occ: level.allowOcc ? vm.rewriteOcc : 0,
                  disabled: false,
                  allowArgs: level.allowArgs,
                  compactMode: compactMode,
                  fill: ScratchPalette.motionFill,
                  border: ScratchPalette.motionBorder,
                  onSnap: () => unawaited(
                    onSnap(
                      StepNode(
                        uid: TreeOps.nextUid(),
                        kind: 'rw',
                        rule: ruleId,
                        rev: vm.rewriteReverse && level.allowReverse,
                        target: targetHyp,
                        occ: level.allowOcc ? vm.rewriteOcc : 0,
                      ),
                    ),
                  ),
                  onSnapWithArgs: () => unawaited(
                    openRwWithArgsDialog(
                      context,
                      vm,
                      ruleId,
                      rules[ruleId]?.statement ?? '',
                      onSnap,
                    ),
                  ),
                  onInspect: () => unawaited(
                    showRulePreviewDialog(
                      context,
                      title: rules[ruleId]?.label.isNotEmpty == true
                          ? '${rules[ruleId]!.label} ($ruleId)'
                          : ruleId,
                      subtitle: 'Unlocked Lean 4 theorem',
                      statement: rules[ruleId]?.statement ?? ruleId,
                    ),
                  ),
                ),
              ),
          ],
        ],
      ],
    );
  }
}

class RewriteRuleTile extends StatelessWidget {
  const RewriteRuleTile({
    super.key,
    required this.ruleId,
    required this.statement,
    required this.reverse,
    required this.target,
    required this.occ,
    required this.disabled,
    required this.allowArgs,
    required this.fill,
    required this.border,
    required this.onSnap,
    required this.onSnapWithArgs,
    required this.onInspect,
    this.compactMode = false,
  });

  final String ruleId;
  final String statement;
  final bool reverse;
  final String target;
  final int occ;
  final bool disabled;
  final bool allowArgs;
  final bool compactMode;
  final Color fill;
  final Color border;
  final VoidCallback onSnap;
  final VoidCallback onSnapWithArgs;
  final VoidCallback onInspect;

  @override
  Widget build(BuildContext context) {
    final arrow = reverse ? '← ' : '';
    final occSuffix = occ > 0 ? ' #$occ' : '';
    final atSuffix = target.isEmpty ? '' : ' at $target';
    final displayLabel = 'rw [$arrow$ruleId]$occSuffix$atSuffix';

    final tile = Opacity(
      opacity: disabled ? 0.45 : 1.0,
      child: Material(
        color: fill,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: border, width: 1.5),
          ),
          child: Row(
            children: [
              Expanded(
                child: Tooltip(
                  message: disabled
                      ? 'Cannot rewrite $ruleId inside itself'
                      : (statement.isNotEmpty
                          ? '$ruleId : $statement'
                          : ruleId),
                  child: Semantics(
                    button: !disabled,
                    label: 'Add rw $arrow$ruleId$occSuffix$atSuffix',
                    child: InkWell(
                      borderRadius: const BorderRadius.only(
                        topLeft: Radius.circular(9),
                        bottomLeft: Radius.circular(9),
                      ),
                      onTap: disabled ? null : onSnap,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(10, 8, 6, 8),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              displayLabel,
                              style: mathMonoBoldStyle.copyWith(
                                color: Colors.white,
                                fontSize: 12.2,
                              ),
                            ),
                            if (statement.isNotEmpty) ...[
                              const SizedBox(height: 1),
                              Text(
                                statement,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: mathMonoStyle.copyWith(
                                  color: Colors.white.withValues(alpha: 0.9),
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              if (statement.isNotEmpty)
                IconButton(
                  tooltip: 'Inspect full theorem',
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(
                    Icons.info_outline_rounded,
                    size: 16,
                    color: Colors.white,
                  ),
                  onPressed: onInspect,
                ),
              if (allowArgs && !disabled)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: Tooltip(
                    message: 'Pass explicit arguments to $ruleId',
                    child: Semantics(
                      button: true,
                      label: 'Add arguments for $ruleId',
                      child: InkWell(
                        borderRadius: BorderRadius.circular(8),
                        onTap: onSnapWithArgs,
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(
                            minWidth: 36,
                            minHeight: 32,
                          ),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 6,
                            ),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.22),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Text(
                              '+ arg',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );

    if (disabled || compactMode) return tile;
    final payload = PaletteBlockDragData(
      buildNode: () => StepNode(
        uid: TreeOps.nextUid(),
        kind: 'rw',
        rule: ruleId,
        rev: reverse,
        target: target,
        occ: occ,
      ),
      label: displayLabel,
      fill: fill,
      border: border,
      fg: Colors.white,
    );
    return Draggable<BlockDragData>(
      data: payload,
      affinity: Axis.horizontal,
      maxSimultaneousDrags: 1,
      dragAnchorStrategy: pointerDragAnchorStrategy,
      feedback: DraggedBlockFeedback(data: payload),
      childWhenDragging: Opacity(opacity: 0.45, child: tile),
      child: tile,
    );
  }
}
