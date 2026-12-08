import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../../domain/models/step_node.dart';
import '../../../core/goal_diff.dart';
import '../../../core/theme.dart';
import '../view_models/proof_app_view_model.dart';
import 'shared_widgets.dart';

/// Strips balanced outermost parentheses `( ... )` when they enclose the entire
/// expression (e.g. `(P ∧ Q)` -> `P ∧ Q`, while `(A ∧ B) → C` stays unchanged).
String _stripOuterParens(String raw) {
  var s = raw.trim();
  while (s.length >= 2 && s.startsWith('(') && s.endsWith(')')) {
    var depth = 0;
    var wrapsAll = true;
    for (var i = 0; i < s.length; i++) {
      final ch = s[i];
      if (ch == '(' || ch == '[' || ch == '{') {
        depth++;
      } else if (ch == ')' || ch == ']' || ch == '}') {
        depth--;
      }
      if (depth == 0 && i < s.length - 1) {
        wrapsAll = false;
        break;
      }
    }
    if (!wrapsAll) break;
    s = s.substring(1, s.length - 1).trim();
  }
  return s;
}

/// Checks whether [token] appears at bracket depth 0 inside [expr].
bool _hasTopLevelToken(String expr, String token) {
  var depth = 0;
  for (var i = 0; i <= expr.length - token.length; i++) {
    final ch = expr[i];
    if (ch == '(' || ch == '[' || ch == '{') {
      depth++;
    } else if (ch == ')' || ch == ']' || ch == '}') {
      if (depth > 0) depth--;
    } else if (depth == 0 && expr.startsWith(token, i)) {
      return true;
    }
  }
  return false;
}

/// Pure balanced-parenthesis check for whether the `intro (auto)` quick chip
/// applies to [goal] (`→`, `∀`, `⊆`, leading `¬`, or top-level `≠`).
bool canQuickIntroForGoal(String goal) {
  final s = _stripOuterParens(goal);
  if (s.isEmpty) return false;
  if (s.startsWith('∀') || s.startsWith('¬')) return true;
  return _hasTopLevelToken(s, '→') ||
      _hasTopLevelToken(s, '⊆') ||
      _hasTopLevelToken(s, '≠');
}

/// Pure balanced-parenthesis check for whether the `constructor` quick chip
/// applies to [goal] (top-level `∧` or `↔` ONLY when the goal does not start
/// with `∀` and has no top-level `→`).
bool canQuickConstructorForGoal(String goal) {
  final s = _stripOuterParens(goal);
  if (s.isEmpty) return false;
  if (s.startsWith('∀') || _hasTopLevelToken(s, '→')) return false;
  return _hasTopLevelToken(s, '∧') || _hasTopLevelToken(s, '↔');
}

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
                // Plain-English Level Mission Subtitle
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

                // 0ms Step-Cursor Time-Travel Banner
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

                // Kernel-Verified Solved Celebration Card
                if (eval != null && eval.solved && eval.kernelVerified) ...[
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

                // Mastery Nudge Card (Tutorial L4 reverse / L6 arg)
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

                // Level Unlock Banner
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

                // Active Goal Card (with live LCS Diff + ALL remaining goals + contextual chips)
                _StateCard(
                  title: inspected != null
                      ? 'GOAL AFTER STEP #${inspected.stepIndex + 1}'
                      : (branch != null && vm.focusedBranchKey.isNotEmpty
                          ? 'CURRENT GOAL · ${branch.label.toUpperCase()}'
                          : 'CURRENT GOAL'),
                  accent: ScratchPalette.motionFill,
                  badge: snap.goals.length > 1
                      ? '${snap.goals.length} goals'
                      : (eval?.leanSolved == true ? '0 goals ✓' : null),
                  child: currentGoal != null
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SelectableText.rich(
                              TextSpan(
                                children: [
                                  TextSpan(
                                    text: '⊢ ',
                                    style: mathMonoStyle.copyWith(
                                      fontSize: 16,
                                      color: ScratchPalette.motionFill,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                  ...buildGoalDiffSpans(
                                    current: currentGoal,
                                    previous: inspected == null
                                        ? branch?.prevGoal
                                        : null,
                                    baseStyle: mathMonoStyle.copyWith(
                                      fontSize: 15.5,
                                      color: ScratchPalette.inkDark,
                                      height: 1.4,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (extraGoals.isNotEmpty) ...[
                              const SizedBox(height: 8),
                              const Divider(height: 1),
                              const SizedBox(height: 6),
                              for (var i = 0; i < extraGoals.length; i++)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 4),
                                  child: SelectableText(
                                    'Goal ${i + 2}: ⊢ ${extraGoals[i]}',
                                    style: mathMonoStyle.copyWith(
                                      fontSize: 12.5,
                                      color: ScratchPalette.inkMuted,
                                    ),
                                  ),
                                ),
                            ],
                            if (canQuickIntro || canQuickConstructor) ...[
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: [
                                  if (canQuickIntro)
                                    ScratchChipButton(
                                      label: 'intro (auto)',
                                      color: ScratchPalette.logicFill,
                                      onTap: () => unawaited(
                                        vm.appendBlock(
                                          StepNode(
                                            uid: TreeOps.nextUid(),
                                            kind: 'intro',
                                          ),
                                        ),
                                      ),
                                    ),
                                  if (canQuickConstructor)
                                    ScratchChipButton(
                                      label: 'constructor',
                                      color: ScratchPalette.orangeFill,
                                      onTap: () => unawaited(
                                        vm.appendBlock(
                                          StepNode(
                                            uid: TreeOps.nextUid(),
                                            kind: 'constructor',
                                            branches: const [
                                              <StepNode>[],
                                              <StepNode>[],
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ],
                          ],
                        )
                      : const Text(
                          'All goals in this branch are proved! ✓',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                            color: ScratchPalette.successInk,
                          ),
                        ),
                ),

                // Network or Lean Error Card (with Retry action on transport/engine errors)
                if (vm.evalError != null) ...[
                  const SizedBox(height: 10),
                  _ErrorBanner(
                    title: vm.evalError!,
                    detail: '',
                    onRetry: vm.isEvaluating
                        ? null
                        : () => unawaited(vm.retryLastEvaluation()),
                  ),
                ] else if (displayErr != null) ...[
                  const SizedBox(height: 10),
                  _ErrorBanner(
                    title: isCrossBranchErr
                        ? 'Error in another branch (${eval?.branches[displayErr.branchKey]?.label ?? displayErr.branchKey}): ${displayErr.friendly}'
                        : displayErr.friendly,
                    detail: displayErr.leanMessage,
                  ),
                ],

                const SizedBox(height: 12),

                // Objects Card
                _StateCard(
                  title: 'OBJECTS',
                  accent: ScratchPalette.cyanFill,
                  child: snap.objects.isEmpty
                      ? const Text(
                          'None in scope',
                          style: TextStyle(
                            fontSize: 12.5,
                            color: ScratchPalette.inkMuted,
                          ),
                        )
                      : Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            for (final obj in snap.objects)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 9,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF0F9FF),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: ScratchPalette.cyanFill
                                        .withValues(alpha: 0.35),
                                  ),
                                ),
                                child: SelectableText(
                                  '${obj.name} : ${obj.type}',
                                  style: mathMonoStyle.copyWith(
                                    fontSize: 12.2,
                                    color: ScratchPalette.inkDark,
                                  ),
                                ),
                              ),
                          ],
                        ),
                ),

                const SizedBox(height: 12),

                // Assumptions Card with accessible 1-click quick actions
                _StateCard(
                  title: 'ASSUMPTIONS',
                  accent: ScratchPalette.assumptionFill,
                  child: snap.assumptions.isEmpty
                      ? const Text(
                          'No assumptions yet',
                          style: TextStyle(
                            fontSize: 12.5,
                            color: ScratchPalette.inkMuted,
                          ),
                        )
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (final h in snap.assumptions)
                              Builder(
                                builder: (_) {
                                  final chipTarget = sharedTarget == h.name
                                      ? ''
                                      : sharedTarget;
                                  final occTag =
                                      sharedOcc > 0 ? ' #$sharedOcc' : '';
                                  final atTag = chipTarget.isEmpty
                                      ? ''
                                      : ' at $chipTarget';
                                  return Container(
                                    margin: const EdgeInsets.only(bottom: 8),
                                    padding: const EdgeInsets.all(10),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFF0FDFA),
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(
                                        color: ScratchPalette.assumptionFill
                                            .withValues(alpha: 0.35),
                                      ),
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        SelectableText(
                                          '${h.name} : ${h.prop}',
                                          style: mathMonoStyle.copyWith(
                                            fontSize: 12.5,
                                            color: ScratchPalette.inkDark,
                                          ),
                                        ),
                                        const SizedBox(height: 8),
                                        Wrap(
                                          spacing: 6,
                                          runSpacing: 6,
                                          children: [
                                            if (tactics.contains('rw'))
                                              ScratchChipButton(
                                                label:
                                                    'rw [${h.name}]$occTag$atTag',
                                                color: ScratchPalette
                                                    .assumptionFill,
                                                onTap: () => unawaited(
                                                  vm.appendBlock(
                                                    StepNode(
                                                      uid: TreeOps.nextUid(),
                                                      kind: 'rw',
                                                      rule: h.name,
                                                      target: chipTarget,
                                                      occ: sharedOcc,
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            if (tactics.contains('rw') &&
                                                lv.allowReverse)
                                              ScratchChipButton(
                                                label:
                                                    'rw [← ${h.name}]$occTag$atTag',
                                                color: ScratchPalette
                                                    .assumptionBorder,
                                                onTap: () => unawaited(
                                                  vm.appendBlock(
                                                    StepNode(
                                                      uid: TreeOps.nextUid(),
                                                      kind: 'rw',
                                                      rule: h.name,
                                                      rev: true,
                                                      target: chipTarget,
                                                      occ: sharedOcc,
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            if (tactics.contains('apply'))
                                              ScratchChipButton(
                                                label: 'apply ${h.name}',
                                                color: ScratchPalette.logicFill,
                                                onTap: () => unawaited(
                                                  vm.appendBlock(
                                                    StepNode(
                                                      uid: TreeOps.nextUid(),
                                                      kind: 'apply',
                                                      expr: SafeAtom(h.name),
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            if (tactics.contains('exact'))
                                              ScratchChipButton(
                                                label: 'exact ${h.name}',
                                                color:
                                                    ScratchPalette.finishFill,
                                                onTap: () => unawaited(
                                                  vm.appendBlock(
                                                    StepNode(
                                                      uid: TreeOps.nextUid(),
                                                      kind: 'exact',
                                                      expr: SafeAtom(h.name),
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            if (tactics.contains('cases'))
                                              ScratchChipButton(
                                                label: 'cases ${h.name}',
                                                color:
                                                    ScratchPalette.purpleFill,
                                                onTap: () => unawaited(
                                                  vm.appendBlock(
                                                    StepNode(
                                                      uid: TreeOps.nextUid(),
                                                      kind: 'cases',
                                                      target: h.name,
                                                    ),
                                                  ),
                                                ),
                                              ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  );
                                },
                              ),
                          ],
                        ),
                ),

                const SizedBox(height: 12),

                // Collapsible Hint Box (local state — zero global rebuild!)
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
            ),
          ),
        ],
      ),
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({
    required this.title,
    required this.detail,
    this.onRetry,
  });

  final String title;
  final String detail;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: ScratchPalette.errorBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: ScratchPalette.errorBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(
                Icons.error_outline_rounded,
                size: 17,
                color: ScratchPalette.errorInk,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: SelectableText(
                  title,
                  style: const TextStyle(
                    fontSize: 12.8,
                    fontWeight: FontWeight.w800,
                    color: ScratchPalette.errorInk,
                  ),
                ),
              ),
            ],
          ),
          if (detail.isNotEmpty) ...[
            const SizedBox(height: 6),
            SelectableText(
              detail,
              style: mathMonoStyle.copyWith(
                fontSize: 11,
                color: ScratchPalette.errorInk.withValues(alpha: 0.85),
              ),
            ),
          ],
          if (onRetry != null) ...[
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: ScratchPalette.errorInk,
                  side: const BorderSide(color: ScratchPalette.errorBorder),
                  visualDensity: VisualDensity.compact,
                ),
                onPressed: onRetry,
                icon: const Icon(Icons.refresh_rounded, size: 15),
                label: const Text('Retry'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _StateCard extends StatelessWidget {
  const _StateCard({
    required this.title,
    required this.accent,
    required this.child,
    this.badge,
  });

  final String title;
  final Color accent;
  final Widget child;
  final String? badge;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFFAFBFD),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: ScratchPalette.borderLight),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration:
                    BoxDecoration(color: accent, shape: BoxShape.circle),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.5,
                    color: ScratchPalette.inkMuted,
                  ),
                ),
              ),
              if (badge != null)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    badge!,
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      color: accent,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          child,
        ],
      ),
    );
  }
}
