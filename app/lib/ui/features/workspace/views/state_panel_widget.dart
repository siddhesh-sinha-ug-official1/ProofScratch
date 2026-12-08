import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../core/theme.dart';
import '../view_models/proof_app_view_model.dart';
import 'state_cards.dart';
import 'state_goal_helpers.dart';

export 'state_goal_helpers.dart';

class StatePanelWidget extends StatefulWidget {
  const StatePanelWidget({super.key, required this.vm});

  final ProofAppViewModel vm;

  @override
  State<StatePanelWidget> createState() => _StatePanelWidgetState();
}

class _StatePanelWidgetState extends State<StatePanelWidget> {
  bool _showHint = false;
  String _lastLevelKey = '';

  @override
  void initState() {
    super.initState();
    _lastLevelKey = widget.vm.activeLevel?.storageKey ?? '';
    widget.vm.addListener(_onVmChanged);
  }

  @override
  void didUpdateWidget(covariant StatePanelWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.vm != widget.vm) {
      oldWidget.vm.removeListener(_onVmChanged);
      widget.vm.addListener(_onVmChanged);
    }
    _syncLevelKey();
  }

  void _onVmChanged() {
    _syncLevelKey();
  }

  void _syncLevelKey() {
    final nextKey = widget.vm.activeLevel?.storageKey ?? '';
    if (_lastLevelKey != nextKey) {
      _lastLevelKey = nextKey;
      if (_showHint) {
        setState(() => _showHint = false);
      }
    }
  }

  @override
  void dispose() {
    widget.vm.removeListener(_onVmChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final vm = widget.vm;
    final lv = vm.activeLevel;
    if (lv == null) return const SizedBox.shrink();

    final eval = vm.evalState;
    final branch = vm.focusedBranch;
    final inspected = vm.inspectedStepSnap;
    final snap = vm.activeSnapshot;
    final tactics = lv.allowedTactics.toSet();
    final currentGoal = snap.goals.isNotEmpty ? snap.goals.first : null;
    final extraGoals =
        snap.goals.length > 1 ? snap.goals.sublist(1) : const <String>[];

    final ownErr = branch?.error;
    final otherErr = ownErr == null ? eval?.firstError : null;
    final displayErr = ownErr ?? otherErr;
    final isCrossBranchErr = ownErr == null && otherErr != null;
    final isLevelSolved = eval != null && eval.solved && eval.kernelVerified;
    final collapseEmptySolvedState = isLevelSolved &&
        inspected == null &&
        vm.evalError == null &&
        displayErr == null &&
        snap.goals.isEmpty &&
        snap.objects.isEmpty &&
        snap.assumptions.isEmpty;

    final canQuickIntro = currentGoal != null &&
        tactics.contains('intro') &&
        canQuickIntroForGoal(currentGoal);
    final canQuickConstructor = currentGoal != null &&
        tactics.contains('constructor') &&
        canQuickConstructorForGoal(currentGoal);

    final sharedTarget = lv.allowAtHyp ? vm.rewriteTarget : '';
    final sharedOcc = lv.allowOcc ? vm.rewriteOcc : 0;

    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(left: BorderSide(color: ScratchPalette.borderLight)),
      ),
      child: Column(
        children: [
          if (vm.isEvaluating)
            const LinearProgressIndicator(
              minHeight: 2.5,
              color: ScratchPalette.motionFill,
              backgroundColor: Color(0xFFE2E8F0),
            ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(14),
              children: [
                if (lv.subtitle.isNotEmpty) ...[
                  Text(
                    lv.subtitle,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: ScratchPalette.inkDark,
                      height: 1.35,
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
                if (inspected != null) ...[
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEEF2FF),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: ScratchPalette.logicFill.withValues(alpha: 0.4),
                      ),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.history_rounded,
                          size: 17,
                          color: ScratchPalette.logicFill,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Time-Travel: state after "${inspected.leanLine}"',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: ScratchPalette.logicBorder,
                            ),
                          ),
                        ),
                        TextButton(
                          style: TextButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                          ),
                          onPressed: () => vm.selectStep(null),
                          child: const Text('Live'),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
                if (isLevelSolved) ...[
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: ScratchPalette.successBg,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: ScratchPalette.successBorder,
                        width: 1.8,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Row(
                          children: [
                            Icon(
                              Icons.verified_rounded,
                              size: 24,
                              color: ScratchPalette.finishFill,
                            ),
                            SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Level Proved!',
                                style: TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w900,
                                  color: ScratchPalette.successInk,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'Verified by the real Lean 4 kernel (0 goals remaining, 0 sorry).',
                          style: TextStyle(
                            fontSize: 12.5,
                            color: ScratchPalette.successInk,
                          ),
                        ),
                        const SizedBox(height: 10),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: ScratchPalette.finishFill,
                            ),
                            onPressed: () => unawaited(vm.openNextLevel()),
                            icon: const Icon(
                              Icons.arrow_forward_rounded,
                              size: 18,
                            ),
                            label: const Text(
                              'Next Level',
                              style: TextStyle(fontWeight: FontWeight.w800),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                if (eval?.masteryNudge != null &&
                    eval!.masteryNudge!.trim().isNotEmpty) ...[
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: ScratchPalette.warnBg,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: ScratchPalette.warnBorder,
                        width: 1.5,
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(
                          Icons.lightbulb_outline_rounded,
                          size: 19,
                          color: ScratchPalette.warnInk,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            eval.masteryNudge!,
                            style: const TextStyle(
                              fontSize: 12.8,
                              fontWeight: FontWeight.w700,
                              color: ScratchPalette.warnInk,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                if (lv.unlockBanner.isNotEmpty) ...[
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
                    decoration: BoxDecoration(
                      color: ScratchPalette.motionFill.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color:
                            ScratchPalette.motionFill.withValues(alpha: 0.25),
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Padding(
                          padding: EdgeInsets.only(top: 1, right: 6),
                          child: Icon(
                            Icons.auto_awesome_rounded,
                            size: 16,
                            color: ScratchPalette.motionFill,
                          ),
                        ),
                        Expanded(
                          child: Text(
                            lv.unlockBanner,
                            style: const TextStyle(
                              fontSize: 12.2,
                              fontWeight: FontWeight.w700,
                              color: ScratchPalette.motionBorder,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                if (collapseEmptySolvedState)
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFAFBFD),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: ScratchPalette.borderLight),
                    ),
                    child: const Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.history_rounded,
                          size: 17,
                          color: ScratchPalette.inkMuted,
                        ),
                        SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'All goals closed. Click any block on the canvas to time-travel and inspect intermediate Lean states.',
                            style: TextStyle(
                              fontSize: 12.4,
                              color: ScratchPalette.inkMuted,
                              height: 1.4,
                            ),
                          ),
                        ),
                      ],
                    ),
                  )
                else ...[
                  GoalStateCard(
                    vm: vm,
                    title: inspected != null
                        ? 'GOAL AFTER STEP #${inspected.stepIndex + 1}'
                        : (branch != null && vm.focusedBranchKey.isNotEmpty
                            ? 'CURRENT GOAL · ${branch.label.toUpperCase()}'
                            : 'CURRENT GOAL'),
                    badge: snap.goals.length > 1
                        ? '${snap.goals.length} goals'
                        : (eval?.leanSolved == true ? '0 goals ✓' : null),
                    currentGoal: currentGoal,
                    previousGoal: inspected == null ? branch?.prevGoal : null,
                    extraGoals: extraGoals,
                    canQuickIntro: canQuickIntro,
                    canQuickConstructor: canQuickConstructor,
                  ),
                  if (vm.evalError != null) ...[
                    const SizedBox(height: 10),
                    StateErrorBanner(
                      title: vm.evalError!,
                      detail: '',
                      onRetry: vm.isEvaluating
                          ? null
                          : () => unawaited(vm.retryLastEvaluation()),
                    ),
                  ] else if (displayErr != null) ...[
                    const SizedBox(height: 10),
                    StateErrorBanner(
                      title: isCrossBranchErr
                          ? 'Error in another branch (${eval?.branches[displayErr.branchKey]?.label ?? displayErr.branchKey}): ${displayErr.friendly}'
                          : displayErr.friendly,
                      detail: displayErr.leanMessage,
                    ),
                  ],
                  const SizedBox(height: 12),
                  ObjectsStateCard(objects: snap.objects),
                  const SizedBox(height: 12),
                  AssumptionsStateCard(
                    vm: vm,
                    level: lv,
                    assumptions: snap.assumptions,
                    tactics: tactics,
                    sharedTarget: sharedTarget,
                    sharedOcc: sharedOcc,
                  ),
                  const SizedBox(height: 12),
                  if (lv.hint.isNotEmpty)
                    Card(
                      color: ScratchPalette.warnBg,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () => setState(() => _showHint = !_showHint),
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  const Icon(
                                    Icons.lightbulb_outline_rounded,
                                    size: 18,
                                    color: ScratchPalette.warnInk,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    _showHint ? 'Hide Hint' : 'Need a Hint?',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 13,
                                      color: ScratchPalette.warnInk,
                                    ),
                                  ),
                                ],
                              ),
                              if (_showHint) ...[
                                const SizedBox(height: 8),
                                SelectableText(
                                  lv.hint,
                                  style: const TextStyle(
                                    fontSize: 12.8,
                                    color: ScratchPalette.warnInk,
                                    height: 1.45,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
