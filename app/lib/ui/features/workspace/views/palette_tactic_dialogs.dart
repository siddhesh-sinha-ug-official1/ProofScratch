import 'package:material_ui/material_ui.dart';

import '../../../../domain/models/game_models.dart';
import '../../../../domain/models/step_node.dart';
import '../../../core/theme.dart';
import '../view_models/proof_app_view_model.dart';
import 'shared_widgets.dart';
import 'term_input_dialog.dart';

typedef SnapBlockCallback = Future<void> Function(StepNode node);
typedef PaletteNoticeCallback = void Function(String message);

Future<void> openExactDialog(
  BuildContext context,
  ProofAppViewModel vm,
  StateSnapshot snap,
  SnapBlockCallback onSnap,
) async {
  final res = await showTermInputDialog(
    context: context,
    title: 'exact [term]',
    subtitle:
        'Pick an assumption or build a proof expression that matches the Goal.',
    vm: vm,
    hintText: snap.assumptions.isNotEmpty
        ? 'e.g. ${snap.assumptions.first.name}'
        : 'e.g. h or add_comm a b',
  );
  if (res == null || res.parsedExpr == null) return;
  await onSnap(
    StepNode(
      uid: TreeOps.nextUid(),
      kind: 'exact',
      expr: res.parsedExpr,
    ),
  );
}

Future<void> openIntroDialog(
  BuildContext context,
  ProofAppViewModel vm,
  SnapBlockCallback onSnap,
) async {
  final res = await showTermInputDialog(
    context: context,
    title: 'intro [name]',
    subtitle:
        'Leave blank to auto-name (e.g. x, ε, h), or enter a custom variable name.',
    vm: vm,
    hintText: 'Leave blank for auto-name',
    allowEmpty: true,
    binderOnlyMode: true,
    includeRules: false,
    includeOperators: false,
  );
  if (res == null) return;
  await onSnap(
    StepNode(
      uid: TreeOps.nextUid(),
      kind: 'intro',
      name: res.rawText,
    ),
  );
}

Future<void> openApplyDialog(
  BuildContext context,
  ProofAppViewModel vm,
  SnapBlockCallback onSnap,
) async {
  final res = await showTermInputDialog(
    context: context,
    title: 'apply [rule or assumption]',
    subtitle: 'Pick a theorem or assumption whose conclusion matches the Goal.',
    vm: vm,
  );
  if (res == null || res.parsedExpr == null) return;
  await onSnap(
    StepNode(
      uid: TreeOps.nextUid(),
      kind: 'apply',
      expr: res.parsedExpr,
    ),
  );
}

Future<void> openUseDialog(
  BuildContext context,
  ProofAppViewModel vm,
  SnapBlockCallback onSnap,
) async {
  final res = await showTermInputDialog(
    context: context,
    title: 'use [witness]',
    subtitle:
        'Supply a witness value for the ∃ or ≤ goal (e.g. 0, k + 1, max c c1).',
    vm: vm,
  );
  if (res == null || res.parsedExpr == null) return;
  await onSnap(
    StepNode(
      uid: TreeOps.nextUid(),
      kind: 'use',
      expr: res.parsedExpr,
    ),
  );
}

Future<void> openHaveDialog(
  BuildContext context,
  ProofAppViewModel vm,
  SnapBlockCallback onSnap,
) async {
  final res = await showTermInputDialog(
    context: context,
    title: 'have [name := proof term]',
    subtitle:
        'Build a proof term to add as a new assumption (e.g. h a or add_comm a b, not a bare equation).',
    vm: vm,
    hintText: 'e.g. h a or mem_or_not_mem x A',
    showBinderNameField: true,
  );
  if (res == null || res.parsedExpr == null) return;
  await onSnap(
    StepNode(
      uid: TreeOps.nextUid(),
      kind: 'have',
      name: res.binderName,
      expr: res.parsedExpr,
    ),
  );
}

Future<void> openRwWithArgsDialog(
  BuildContext context,
  ProofAppViewModel vm,
  String ruleId,
  String statement,
  SnapBlockCallback onSnap,
) async {
  final lv = vm.activeLevel;
  final res = await showTermInputDialog(
    context: context,
    title: 'rw [$ruleId args...]',
    subtitle:
        'Pass space-separated arguments for $ruleId (wrap compound terms in parentheses, e.g. (b ^ d) a b).',
    statementBanner: statement.isNotEmpty ? '$ruleId : $statement' : null,
    vm: vm,
    hintText: 'e.g. c or (a + b) c',
    multiArgMode: true,
    includeRules: false,
  );
  if (res == null || res.parsedArgs == null || res.parsedArgs!.isEmpty) {
    return;
  }
  await onSnap(
    StepNode(
      uid: TreeOps.nextUid(),
      kind: 'rw',
      rule: ruleId,
      rev: vm.rewriteReverse && (lv?.allowReverse ?? false),
      target: (lv?.allowAtHyp ?? false) ? vm.rewriteTarget : '',
      occ: (lv?.allowOcc ?? false) ? vm.rewriteOcc : 0,
      args: res.parsedArgs!,
    ),
  );
}

Future<void> showRulePreviewDialog(
  BuildContext context, {
  required String title,
  required String subtitle,
  required String statement,
}) {
  final String directionHelp;
  if (statement.contains('↔')) {
    directionHelp =
        '• Forward (→) replaces the left side of "↔" with the right side.\n'
        '• Reverse (←) replaces the right side of "↔" with the left side.';
  } else if (statement.contains('=')) {
    directionHelp =
        '• Forward (→) replaces the left side of "=" with the right side.\n'
        '• Reverse (←) replaces the right side of "=" with the left side.';
  } else {
    directionHelp =
        '• Use Forward (→) or Reverse (←) when rewriting with an equality or equivalence.';
  }

  return showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
      content: SizedBox(
        width: 460,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              subtitle,
              style: const TextStyle(
                fontSize: 12.5,
                color: ScratchPalette.inkMuted,
              ),
            ),
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: ScratchPalette.surfaceMuted,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: ScratchPalette.borderLight),
              ),
              child: SelectableText(
                statement,
                style: mathMonoStyle.copyWith(
                  fontSize: 13.5,
                  color: ScratchPalette.inkDark,
                ),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              directionHelp,
              style: const TextStyle(
                fontSize: 12.5,
                color: ScratchPalette.inkMuted,
                height: 1.45,
              ),
            ),
          ],
        ),
      ),
      actions: [
        FilledButton(
          onPressed: () => Navigator.of(ctx).pop(),
          child: const Text('Close'),
        ),
      ],
    ),
  );
}

Future<void> pickInductionTarget(
  BuildContext context,
  StateSnapshot snap,
  SnapBlockCallback onSnap,
  PaletteNoticeCallback onNotice,
) async {
  final natVars = snap.objects
      .where((o) => o.type == 'ℕ' || o.type == 'MyNat')
      .map((o) => o.name)
      .toList();
  final choices =
      natVars.isNotEmpty ? natVars : snap.objects.map((o) => o.name).toList();
  if (choices.isEmpty) {
    onNotice('No variable in scope yet. Try adding intro first.');
    return;
  }
  if (choices.length == 1) {
    await onSnap(
      StepNode(
        uid: TreeOps.nextUid(),
        kind: 'induction',
        target: choices.first,
        branches: const [<StepNode>[], <StepNode>[]],
      ),
    );
    return;
  }
  final picked = await AssumptionPickerDialog.show(
    context: context,
    title: 'Induction on which variable?',
    choices: [
      for (final v in choices)
        PickerChoice(
          value: v,
          label: 'induction $v',
          detail: '(Base 0 + Step succ d)',
          accentColor: ScratchPalette.controlBorder,
        ),
    ],
  );
  if (picked == null || picked.isEmpty) return;
  await onSnap(
    StepNode(
      uid: TreeOps.nextUid(),
      kind: 'induction',
      target: picked,
      branches: const [<StepNode>[], <StepNode>[]],
    ),
  );
}

Future<void> pickCasesTarget(
  BuildContext context,
  StateSnapshot snap,
  SnapBlockCallback onSnap,
  PaletteNoticeCallback onNotice,
) async {
  final choices = [
    for (final h in snap.assumptions)
      PickerChoice(
        value: h.name,
        label: h.name,
        detail: ': ${h.prop}',
        accentColor: ScratchPalette.purpleBorder,
      ),
    for (final o in snap.objects)
      PickerChoice(
        value: o.name,
        label: o.name,
        detail: ': ${o.type}',
        accentColor: ScratchPalette.purpleBorder,
      ),
  ];
  if (choices.isEmpty) {
    onNotice('No variable or assumption in scope yet. Try adding intro first.');
    return;
  }
  final picked = await AssumptionPickerDialog.show(
    context: context,
    title: 'Split or unpack which assumption or variable?',
    choices: choices,
  );
  if (picked == null || picked.isEmpty) return;
  await onSnap(
    StepNode(
      uid: TreeOps.nextUid(),
      kind: 'cases',
      target: picked,
    ),
  );
}
