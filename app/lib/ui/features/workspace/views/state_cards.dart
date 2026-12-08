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
    final diff = currentGoal != null
        ? computeGoalDiff(current: currentGoal!, previous: previousGoal)
        : null;
    final showSimplified = diff != null && diff.wasPureSimplification;

    return StateCard(
      title: title,
      accent: ScratchPalette.brandInk,
      badge: badge,
      trailing: showSimplified
          ? Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(
                color: ScratchPalette.warnBg,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: ScratchPalette.warnBorder),
              ),
              child: const Text(
                'Simplified',
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  color: ScratchPalette.warnInk,
                ),
              ),
            )
          : null,
      child: currentGoal != null
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: double.infinity,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: ScratchPalette.surfaceMuted,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: ScratchPalette.borderLight),
                  ),
                  child: SelectableText.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: '⊢ ',
                          style: mathMonoBoldStyle.copyWith(
                            fontSize: 15.5,
                            color: ScratchPalette.brandInk,
                          ),
                        ),
                        ...buildGoalDiffSpans(
                          current: currentGoal!,
                          previous: previousGoal,
                          baseStyle: mathMonoStyle.copyWith(
                            fontSize: 15,
                            color: ScratchPalette.inkDark,
                            height: 1.45,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (extraGoals.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  for (var i = 0; i < extraGoals.length; i++)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: SelectableText(
                        'Goal ${i + 2}: ⊢ ${extraGoals[i]}',
                        style: mathMonoStyle.copyWith(
                          fontSize: 12.2,
                          color: ScratchPalette.inkMuted,
                        ),
                      ),
                    ),
                ],
                if (canQuickIntro || canQuickConstructor) ...[
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      if (canQuickIntro)
                        ScratchChipButton(
                          label: 'intro (auto)',
                          color: ScratchPalette.logicFill,
                          borderColor: ScratchPalette.logicBorder,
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
                          borderColor: ScratchPalette.orangeBorder,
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
              'All goals in this branch are proved.',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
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
                color: ScratchPalette.inkSubtle,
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
                      color: ScratchPalette.surfaceMuted,
                      borderRadius: BorderRadius.circular(7),
                      border: Border.all(color: ScratchPalette.borderLight),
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
                color: ScratchPalette.inkSubtle,
              ),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < assumptions.length; i++) ...[
                  if (i > 0)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 10),
                      child: Divider(),
                    ),
                  Builder(
                    builder: (_) {
                      final h = assumptions[i];
                      final chipTarget =
                          sharedTarget == h.name ? '' : sharedTarget;
                      final occTag = sharedOcc > 0 ? ' #$sharedOcc' : '';
                      final atTag = chipTarget.isEmpty ? '' : ' at $chipTarget';
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SelectableText.rich(
                            TextSpan(
                              children: [
                                TextSpan(
                                  text: h.name,
                                  style: mathMonoBoldStyle.copyWith(
                                    fontSize: 12.5,
                                    color: ScratchPalette.assumptionBorder,
                                  ),
                                ),
                                TextSpan(
                                  text: ' : ${h.prop}',
                                  style: mathMonoStyle.copyWith(
                                    fontSize: 12.5,
                                    color: ScratchPalette.inkDark,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 7),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              if (tactics.contains('rw'))
                                _AssumptionActionChip(
                                  label: 'rw$occTag$atTag',
                                  semanticLabel: 'rw ${h.name}$occTag$atTag',
                                  accent: ScratchPalette.assumptionFill,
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
                              if (tactics.contains('rw') && level.allowReverse)
                                _AssumptionActionChip(
                                  label: '← rw$occTag$atTag',
                                  semanticLabel:
                                      'rw reverse ${h.name}$occTag$atTag',
                                  accent: ScratchPalette.assumptionBorder,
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
                                _AssumptionActionChip(
                                  label: 'apply',
                                  semanticLabel: 'apply ${h.name}',
                                  accent: ScratchPalette.logicFill,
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
                                _AssumptionActionChip(
                                  label: 'exact',
                                  semanticLabel: 'exact ${h.name}',
                                  accent: ScratchPalette.finishFill,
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
                                _AssumptionActionChip(
                                  label: 'cases',
                                  semanticLabel: 'cases ${h.name}',
                                  accent: ScratchPalette.purpleFill,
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
                      );
                    },
                  ),
                ],
              ],
            ),
    );
  }
}

class _AssumptionActionChip extends StatelessWidget {
  const _AssumptionActionChip({
    required this.label,
    required this.semanticLabel,
    required this.accent,
    required this.onTap,
  });

  final String label;
  final String semanticLabel;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: semanticLabel,
      child: Material(
        color: ScratchPalette.panelBg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(7),
          side: const BorderSide(color: ScratchPalette.borderStrong),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          hoverColor: ScratchPalette.surfaceMuted,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 30),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8.5, vertical: 5),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: accent,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 5),
                  Text(
                    label,
                    style: mathMonoBoldStyle.copyWith(
                      fontSize: 11.5,
                      color: ScratchPalette.inkDark,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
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
        borderRadius: BorderRadius.circular(10),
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
                size: 16,
                color: ScratchPalette.errorInk,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: SelectableText(
                  title,
                  style: const TextStyle(
                    fontSize: 12.6,
                    fontWeight: FontWeight.w700,
                    color: ScratchPalette.errorInk,
                    height: 1.35,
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
                fontSize: 11.2,
                color: ScratchPalette.errorInk.withValues(alpha: 0.88),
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
                  backgroundColor: ScratchPalette.panelBg,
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

/// Flat editorial state section separated by hairlines in [StatePanelWidget].
class StateCard extends StatelessWidget {
  const StateCard({
    super.key,
    required this.title,
    required this.accent,
    required this.child,
    this.badge,
    this.trailing,
  });

  final String title;
  final Color accent;
  final Widget child;
  final String? badge;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 7.5,
              height: 7.5,
              decoration: BoxDecoration(color: accent, shape: BoxShape.circle),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                title,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.55,
                  color: ScratchPalette.inkSubtle,
                ),
              ),
            ),
            if (trailing != null) ...[
              trailing!,
              if (badge != null) const SizedBox(width: 6),
            ],
            if (badge != null)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 7,
                  vertical: 2,
                ),
                decoration: BoxDecoration(
                  color: ScratchPalette.surfaceMuted,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: ScratchPalette.borderLight),
                ),
                child: Text(
                  badge!,
                  style: mathMonoBoldStyle.copyWith(
                    fontSize: 10.5,
                    color: ScratchPalette.inkMuted,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        child,
      ],
    );
  }
}
