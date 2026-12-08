import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../../domain/models/game_models.dart';
import '../../../../domain/models/step_node.dart';
import '../../../core/goal_diff.dart';
import '../../../core/theme.dart';
import '../view_models/proof_app_view_model.dart';
import 'shared_widgets.dart';

class GoalStateCard extends StatelessWidget {
  const GoalStateCard({
    super.key,
    required this.vm,
    required this.title,
    required this.badge,
    required this.currentGoal,
    required this.previousGoal,
    required this.extraGoals,
    required this.canQuickIntro,
    required this.canQuickConstructor,
  });

  final ProofAppViewModel vm;
  final String title;
  final String? badge;
  final String? currentGoal;
  final String? previousGoal;
  final List<String> extraGoals;
  final bool canQuickIntro;
  final bool canQuickConstructor;

  @override
  Widget build(BuildContext context) {
    return StateCard(
      title: title,
      accent: ScratchPalette.motionFill,
      badge: badge,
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
                        current: currentGoal!,
                        previous: previousGoal,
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
                                branches: const [<StepNode>[], <StepNode>[]],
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
    );
  }
}

class ObjectsStateCard extends StatelessWidget {
  const ObjectsStateCard({super.key, required this.objects});

  final List<ObjectItem> objects;

  @override
  Widget build(BuildContext context) {
    return StateCard(
      title: 'OBJECTS',
      accent: ScratchPalette.cyanFill,
      child: objects.isEmpty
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
                for (final obj in objects)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF0F9FF),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: ScratchPalette.cyanFill.withValues(alpha: 0.35),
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
    );
  }
}

class AssumptionsStateCard extends StatelessWidget {
  const AssumptionsStateCard({
    super.key,
    required this.vm,
    required this.level,
    required this.assumptions,
    required this.tactics,
    required this.sharedTarget,
    required this.sharedOcc,
  });

  final ProofAppViewModel vm;
  final LevelMeta level;
  final List<AssumptionItem> assumptions;
  final Set<String> tactics;
  final String sharedTarget;
  final int sharedOcc;

  @override
  Widget build(BuildContext context) {
    return StateCard(
      title: 'ASSUMPTIONS',
      accent: ScratchPalette.assumptionFill,
      child: assumptions.isEmpty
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
                for (final h in assumptions)
                  Builder(
                    builder: (_) {
                      final chipTarget =
                          sharedTarget == h.name ? '' : sharedTarget;
                      final occTag = sharedOcc > 0 ? ' #$sharedOcc' : '';
                      final atTag = chipTarget.isEmpty ? '' : ' at $chipTarget';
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
                          crossAxisAlignment: CrossAxisAlignment.start,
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
                                    label: 'rw [${h.name}]$occTag$atTag',
                                    color: ScratchPalette.assumptionFill,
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
                                    level.allowReverse)
                                  ScratchChipButton(
                                    label: 'rw [← ${h.name}]$occTag$atTag',
                                    color: ScratchPalette.assumptionBorder,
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
                                    color: ScratchPalette.finishFill,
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
                                    color: ScratchPalette.purpleFill,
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
    );
  }
}

class StateErrorBanner extends StatelessWidget {
  const StateErrorBanner({
    super.key,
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

class StateCard extends StatelessWidget {
  const StateCard({
    super.key,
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
