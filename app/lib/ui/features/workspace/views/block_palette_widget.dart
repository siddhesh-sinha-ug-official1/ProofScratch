import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../../domain/models/game_models.dart';
import '../../../../domain/models/step_node.dart';
import '../../../core/theme.dart';
import '../view_models/proof_app_view_model.dart';
import 'block_drag_data.dart';
import 'shared_widgets.dart';
import 'term_input_dialog.dart';

class BlockPaletteWidget extends StatefulWidget {
  const BlockPaletteWidget({
    super.key,
    required this.vm,
    this.onBlockSnapped,
  });

  final ProofAppViewModel vm;
  final VoidCallback? onBlockSnapped;

  @override
  State<BlockPaletteWidget> createState() => _BlockPaletteWidgetState();
}

class _BlockPaletteWidgetState extends State<BlockPaletteWidget> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _lastLevelKey = '';

  static const Set<TacticKind> _branchingKinds = {
    TacticKind.induction,
    TacticKind.cases,
    TacticKind.constructor,
  };

  static const Set<TacticKind> _logicKinds = {
    TacticKind.intro,
    TacticKind.apply,
    TacticKind.use,
    TacticKind.have,
    TacticKind.left,
    TacticKind.right,
    TacticKind.symm,
    TacticKind.simpAdd,
    TacticKind.contrapose,
  };

  @override
  void initState() {
    super.initState();
    _lastLevelKey = widget.vm.activeLevel?.storageKey ?? '';
    widget.vm.addListener(_onVmChanged);
  }

  @override
  void didUpdateWidget(covariant BlockPaletteWidget oldWidget) {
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
      if (_searchCtrl.text.isNotEmpty) {
        _searchCtrl.clear();
      }
    }
  }

  @override
  void dispose() {
    widget.vm.removeListener(_onVmChanged);
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _snap(StepNode node) async {
    await widget.vm.appendBlock(node);
    widget.onBlockSnapped?.call();
  }

  void _showNotice(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(msg),
          duration: const Duration(seconds: 2),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final vm = widget.vm;
    final lv = vm.activeLevel;
    if (lv == null) return const SizedBox.shrink();

    final tactics = lv.allowedTactics
        .map(TacticKind.tryParse)
        .whereType<TacticKind>()
        .toSet();
    final snap = vm.activeSnapshot;
    final rules = vm.ruleMap;
    final search = _searchCtrl.text.trim().toLowerCase();
    final targetHyp = lv.allowAtHyp ? vm.rewriteTarget : '';
    final atSuffix = targetHyp.isEmpty ? '' : ' at $targetHyp';

    final filteredRules = lv.allowedRules.where((id) {
      if (search.isEmpty) return true;
      final meta = rules[id];
      return id.toLowerCase().contains(search) ||
          (meta?.label.toLowerCase().contains(search) ?? false) ||
          (meta?.statement.toLowerCase().contains(search) ?? false);
    }).toList();

    final hasFinish = tactics.any(ScratchPalette.isFinishCapForKind);
    final hasBranching = tactics.any(_branchingKinds.contains);
    final hasLogic = tactics.any(_logicKinds.contains);

    final showSharedTarget = lv.allowAtHyp &&
        snap.assumptions.isNotEmpty &&
        tactics.any((t) => t.supportsAtHyp);

    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(right: BorderSide(color: ScratchPalette.borderLight)),
      ),
      child: Column(
        children: [
          // Pinned Palette Header + Shared Target / Search controls
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(
                      Icons.extension_rounded,
                      size: 18,
                      color: ScratchPalette.motionFill,
                    ),
                    SizedBox(width: 6),
                    Text(
                      'Block Tray',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w900,
                        color: ScratchPalette.inkDark,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                const Text(
                  'Tap or drag any block onto the proof canvas.',
                  style:
                      TextStyle(fontSize: 12, color: ScratchPalette.inkMuted),
                ),
                if (showSharedTarget) ...[
                  const SizedBox(height: 8),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: ScratchPalette.borderLight),
                    ),
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        const Text(
                          'Apply to:',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: ScratchPalette.inkMuted,
                          ),
                        ),
                        ChoiceChip(
                          label: const Text('Goal'),
                          selected: targetHyp.isEmpty,
                          onSelected: (_) => vm.setRewriteTarget(''),
                        ),
                        for (final h in snap.assumptions)
                          ChoiceChip(
                            label: Text('at ${h.name}'),
                            selected: targetHyp == h.name,
                            onSelected: (_) => vm.setRewriteTarget(h.name),
                          ),
                      ],
                    ),
                  ),
                ],
                if (tactics.contains(TacticKind.rw) &&
                    lv.allowedRules.length > 6) ...[
                  const SizedBox(height: 8),
                  TextField(
                    controller: _searchCtrl,
                    decoration: InputDecoration(
                      hintText:
                          'Filter ${lv.allowedRules.length} unlocked theorems...',
                      prefixIcon: const Icon(Icons.search, size: 17),
                      suffixIcon: _searchCtrl.text.isEmpty
                          ? null
                          : IconButton(
                              tooltip: 'Clear filter',
                              icon: const Icon(Icons.clear, size: 16),
                              onPressed: () => setState(_searchCtrl.clear),
                            ),
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                ],
              ],
            ),
          ),
          const Divider(height: 1),

          // Scrollable Categorized Blocks
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(14),
              children: [
                if (hasFinish) ...[
                  const SectionHeader('FINISH CAPS', ScratchPalette.finishFill),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      if (tactics.contains(TacticKind.rfl))
                        _tacticButton(
                          kind: 'rfl',
                          label: 'rfl',
                          subtitle: lv.packId == 'nng4' &&
                                  lv.worldId == 'tutorial' &&
                                  lv.id == 1 &&
                                  vm.steps.isEmpty
                              ? 'Start here — click or drag!'
                              : 'both sides match!',
                          highlight: lv.packId == 'nng4' &&
                              lv.worldId == 'tutorial' &&
                              lv.id == 1 &&
                              vm.steps.isEmpty,
                          dragNodeBuilder: () =>
                              StepNode(uid: TreeOps.nextUid(), kind: 'rfl'),
                          onTap: () => unawaited(
                            _snap(
                              StepNode(uid: TreeOps.nextUid(), kind: 'rfl'),
                            ),
                          ),
                        ),
                      if (tactics.contains(TacticKind.trivial))
                        _tacticButton(
                          kind: 'trivial',
                          label: 'trivial',
                          subtitle: 'close True goal',
                          dragNodeBuilder: () =>
                              StepNode(uid: TreeOps.nextUid(), kind: 'trivial'),
                          onTap: () => unawaited(
                            _snap(
                              StepNode(uid: TreeOps.nextUid(), kind: 'trivial'),
                            ),
                          ),
                        ),
                      if (tactics.contains(TacticKind.contradiction))
                        _tacticButton(
                          kind: 'contradiction',
                          label: 'contradiction',
                          subtitle: 'clash in assumptions',
                          dragNodeBuilder: () => StepNode(
                            uid: TreeOps.nextUid(),
                            kind: 'contradiction',
                          ),
                          onTap: () => unawaited(
                            _snap(
                              StepNode(
                                uid: TreeOps.nextUid(),
                                kind: 'contradiction',
                              ),
                            ),
                          ),
                        ),
                      if (tactics.contains(TacticKind.decide))
                        _tacticButton(
                          kind: 'decide',
                          label: 'decide',
                          subtitle: 'auto check truth',
                          dragNodeBuilder: () =>
                              StepNode(uid: TreeOps.nextUid(), kind: 'decide'),
                          onTap: () => unawaited(
                            _snap(
                              StepNode(uid: TreeOps.nextUid(), kind: 'decide'),
                            ),
                          ),
                        ),
                      if (tactics.contains(TacticKind.exact))
                        _tacticButton(
                          kind: 'exact',
                          label: 'exact [...]',
                          subtitle: 'finish with term',
                          onTap: () => unawaited(_openExact(context, vm, snap)),
                        ),
                    ],
                  ),
                  const SizedBox(height: 14),
                ],
                if (hasBranching) ...[
                  const SectionHeader(
                    'BRANCHING C-BLOCKS',
                    ScratchPalette.controlBorder,
                  ),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      if (tactics.contains(TacticKind.induction))
                        _tacticButton(
                          kind: 'induction',
                          label: 'induction [n]',
                          subtitle: 'base 0 + step succ d',
                          dragNodeBuilder: _defaultInductionTarget(snap) != null
                              ? () => StepNode(
                                    uid: TreeOps.nextUid(),
                                    kind: 'induction',
                                    target: _defaultInductionTarget(snap)!,
                                    branches: const [
                                      <StepNode>[],
                                      <StepNode>[],
                                    ],
                                  )
                              : null,
                          onTap: () => unawaited(_pickInduction(context, snap)),
                        ),
                      if (tactics.contains(TacticKind.cases))
                        _tacticButton(
                          kind: 'cases',
                          label: 'cases [h]',
                          subtitle: 'split or unpack',
                          onTap: () => unawaited(_pickCases(context, snap)),
                        ),
                      if (tactics.contains(TacticKind.constructor))
                        _tacticButton(
                          kind: 'constructor',
                          label: 'constructor',
                          subtitle: 'split ∧ / ↔ goal',
                          dragNodeBuilder: () => StepNode(
                            uid: TreeOps.nextUid(),
                            kind: 'constructor',
                            branches: const [<StepNode>[], <StepNode>[]],
                          ),
                          onTap: () => unawaited(
                            _snap(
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
                  const SizedBox(height: 14),
                ],
                if (hasLogic) ...[
                  const SectionHeader(
                    'LOGIC & PROOF MOVES',
                    ScratchPalette.logicFill,
                  ),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      if (tactics.contains(TacticKind.intro))
                        _tacticButton(
                          kind: 'intro',
                          label: 'intro [x]',
                          subtitle: 'assume → / ∀',
                          onTap: () => unawaited(_openIntro(context, vm)),
                        ),
                      if (tactics.contains(TacticKind.apply))
                        _tacticButton(
                          kind: 'apply',
                          label: 'apply [rule]',
                          subtitle: 'work backwards',
                          onTap: () => unawaited(_openApply(context, vm)),
                        ),
                      if (tactics.contains(TacticKind.use))
                        _tacticButton(
                          kind: 'use',
                          label: 'use [witness]',
                          subtitle: 'give ∃ / ≤ value',
                          onTap: () => unawaited(_openUse(context, vm)),
                        ),
                      if (tactics.contains(TacticKind.have))
                        _tacticButton(
                          kind: 'have',
                          label: 'have [h := ...]',
                          subtitle: 'add helper fact',
                          onTap: () => unawaited(_openHave(context, vm)),
                        ),
                      if (tactics.contains(TacticKind.left))
                        _tacticButton(
                          kind: 'left',
                          label: 'left',
                          subtitle: 'prove left of ∨',
                          dragNodeBuilder: () =>
                              StepNode(uid: TreeOps.nextUid(), kind: 'left'),
                          onTap: () => unawaited(
                            _snap(
                              StepNode(uid: TreeOps.nextUid(), kind: 'left'),
                            ),
                          ),
                        ),
                      if (tactics.contains(TacticKind.right))
                        _tacticButton(
                          kind: 'right',
                          label: 'right',
                          subtitle: 'prove right of ∨',
                          dragNodeBuilder: () =>
                              StepNode(uid: TreeOps.nextUid(), kind: 'right'),
                          onTap: () => unawaited(
                            _snap(
                              StepNode(uid: TreeOps.nextUid(), kind: 'right'),
                            ),
                          ),
                        ),
                      if (tactics.contains(TacticKind.symm))
                        _tacticButton(
                          kind: 'symm',
                          label: 'symm$atSuffix',
                          subtitle: 'flip a = b',
                          dragNodeBuilder: () => StepNode(
                            uid: TreeOps.nextUid(),
                            kind: 'symm',
                            target: targetHyp,
                          ),
                          onTap: () => unawaited(
                            _snap(
                              StepNode(
                                uid: TreeOps.nextUid(),
                                kind: 'symm',
                                target: targetHyp,
                              ),
                            ),
                          ),
                        ),
                      if (tactics.contains(TacticKind.simpAdd))
                        _tacticButton(
                          kind: 'simp_add',
                          label: 'simp_add$atSuffix',
                          subtitle: 'rearrange + terms',
                          dragNodeBuilder: () => StepNode(
                            uid: TreeOps.nextUid(),
                            kind: 'simp_add',
                            target: targetHyp,
                          ),
                          onTap: () => unawaited(
                            _snap(
                              StepNode(
                                uid: TreeOps.nextUid(),
                                kind: 'simp_add',
                                target: targetHyp,
                              ),
                            ),
                          ),
                        ),
                      if (tactics.contains(TacticKind.contrapose))
                        _tacticButton(
                          kind: 'contrapose',
                          label: 'contrapose$atSuffix',
                          subtitle: 'flip P → Q to ¬Q → ¬P',
                          dragNodeBuilder: () => StepNode(
                            uid: TreeOps.nextUid(),
                            kind: 'contrapose',
                            target: targetHyp,
                          ),
                          onTap: () => unawaited(
                            _snap(
                              StepNode(
                                uid: TreeOps.nextUid(),
                                kind: 'contrapose',
                                target: targetHyp,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 14),
                ],
                if (tactics.contains(TacticKind.rw)) ...[
                  const SectionHeader(
                    'REWRITE BLOCKS (rw)',
                    ScratchPalette.motionFill,
                  ),
                  if (lv.allowReverse || lv.allowOcc) ...[
                    Container(
                      padding: const EdgeInsets.all(8),
                      margin: const EdgeInsets.only(bottom: 10),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: ScratchPalette.borderLight),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (lv.allowReverse)
                            Wrap(
                              spacing: 6,
                              runSpacing: 4,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                const Text(
                                  'Direction:',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: ScratchPalette.inkMuted,
                                  ),
                                ),
                                ChoiceChip(
                                  label: const Text('→ Forward'),
                                  selected: !vm.rewriteReverse,
                                  onSelected: (_) =>
                                      vm.setRewriteReverse(false),
                                ),
                                ChoiceChip(
                                  label: const Text('← Reverse'),
                                  selected: vm.rewriteReverse,
                                  onSelected: (_) => vm.setRewriteReverse(true),
                                ),
                              ],
                            ),
                          if (lv.allowOcc) ...[
                            if (lv.allowReverse) const SizedBox(height: 6),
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
                  if (snap.assumptions.isNotEmpty) ...[
                    const Padding(
                      padding: EdgeInsets.only(bottom: 6),
                      child: Text(
                        'From Your Assumptions',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          color: ScratchPalette.assumptionBorder,
                        ),
                      ),
                    ),
                    for (final h in snap.assumptions)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: _RewriteRuleTile(
                          ruleId: h.name,
                          statement: h.prop,
                          reverse: vm.rewriteReverse && lv.allowReverse,
                          target: targetHyp,
                          occ: lv.allowOcc ? vm.rewriteOcc : 0,
                          disabled: targetHyp == h.name,
                          allowArgs: lv.allowArgs,
                          fill: ScratchPalette.assumptionFill,
                          border: ScratchPalette.assumptionBorder,
                          onSnap: () => unawaited(
                            _snap(
                              StepNode(
                                uid: TreeOps.nextUid(),
                                kind: 'rw',
                                rule: h.name,
                                rev: vm.rewriteReverse && lv.allowReverse,
                                target: targetHyp,
                                occ: lv.allowOcc ? vm.rewriteOcc : 0,
                              ),
                            ),
                          ),
                          onSnapWithArgs: () => unawaited(
                            _snapRwWithArgs(context, h.name, h.prop),
                          ),
                          onInspect: () => unawaited(
                            _showRulePreview(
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
                  if (lv.allowedRules.isNotEmpty) ...[
                    const Padding(
                      padding: EdgeInsets.only(bottom: 6),
                      child: Text(
                        'Unlocked Theorems',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          color: ScratchPalette.motionBorder,
                        ),
                      ),
                    ),
                    if (filteredRules.isEmpty && search.isNotEmpty)
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: ScratchPalette.borderLight),
                        ),
                        child: const Text(
                          'No matching theorems',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: ScratchPalette.inkMuted,
                          ),
                        ),
                      )
                    else
                      for (final ruleId in filteredRules)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: _RewriteRuleTile(
                            ruleId: ruleId,
                            statement: rules[ruleId]?.statement ?? '',
                            reverse: vm.rewriteReverse && lv.allowReverse,
                            target: targetHyp,
                            occ: lv.allowOcc ? vm.rewriteOcc : 0,
                            disabled: false,
                            allowArgs: lv.allowArgs,
                            fill: ScratchPalette.motionFill,
                            border: ScratchPalette.motionBorder,
                            onSnap: () => unawaited(
                              _snap(
                                StepNode(
                                  uid: TreeOps.nextUid(),
                                  kind: 'rw',
                                  rule: ruleId,
                                  rev: vm.rewriteReverse && lv.allowReverse,
                                  target: targetHyp,
                                  occ: lv.allowOcc ? vm.rewriteOcc : 0,
                                ),
                              ),
                            ),
                            onSnapWithArgs: () => unawaited(
                              _snapRwWithArgs(
                                context,
                                ruleId,
                                rules[ruleId]?.statement ?? '',
                              ),
                            ),
                            onInspect: () => unawaited(
                              _showRulePreview(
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
            ),
          ),
        ],
      ),
    );
  }

  String? _defaultInductionTarget(StateSnapshot snap) {
    final natVars = snap.objects
        .where((o) => o.type == 'ℕ' || o.type == 'MyNat')
        .map((o) => o.name)
        .toList();
    if (natVars.length == 1) return natVars.first;
    if (natVars.isEmpty && snap.objects.length == 1) {
      return snap.objects.first.name;
    }
    return null;
  }

  Widget _tacticButton({
    required String kind,
    required String label,
    required String subtitle,
    required VoidCallback onTap,
    StepNode Function()? dragNodeBuilder,
    bool highlight = false,
  }) {
    final c = ScratchPalette.colorsForKind(kind);
    Widget button = ScratchChipButton(
      label: label,
      subtitle: subtitle,
      color: c.fill,
      borderColor: highlight ? ScratchPalette.hatFill : c.border,
      foreground: c.fg,
      onTap: onTap,
    );
    if (highlight) {
      button = DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          boxShadow: [
            BoxShadow(
              color: ScratchPalette.hatFill.withValues(alpha: 0.55),
              blurRadius: 10,
              spreadRadius: 1,
            ),
          ],
        ),
        child: button,
      );
    }
    if (dragNodeBuilder == null) return button;
    final payload = PaletteBlockDragData(
      buildNode: dragNodeBuilder,
      label: label,
      fill: c.fill,
      border: c.border,
      fg: c.fg,
    );
    return Draggable<BlockDragData>(
      data: payload,
      maxSimultaneousDrags: 1,
      dragAnchorStrategy: pointerDragAnchorStrategy,
      feedback: DraggedBlockFeedback(data: payload),
      childWhenDragging: Opacity(opacity: 0.45, child: button),
      child: button,
    );
  }

  Future<void> _openExact(
    BuildContext context,
    ProofAppViewModel vm,
    StateSnapshot snap,
  ) async {
    final res = await showTermInputDialog(
      context: context,
      title: 'exact [term]',
      subtitle:
          'Pick an assumption or build a proof expression that exactly matches the Goal.',
      vm: vm,
      initialValue:
          snap.assumptions.isNotEmpty ? snap.assumptions.first.name : '',
    );
    if (res == null || res.parsedExpr == null) return;
    await _snap(
      StepNode(
        uid: TreeOps.nextUid(),
        kind: 'exact',
        expr: res.parsedExpr,
      ),
    );
  }

  Future<void> _openIntro(BuildContext context, ProofAppViewModel vm) async {
    final res = await showTermInputDialog(
      context: context,
      title: 'intro [name]',
      subtitle:
          'Leave blank to auto-name cleanly (e.g. x, ε, h), or type a custom variable name.',
      vm: vm,
      hintText: 'Leave blank for auto-name',
      allowEmpty: true,
      binderOnlyMode: true,
      includeRules: false,
      includeOperators: false,
    );
    if (res == null) return;
    await _snap(
      StepNode(
        uid: TreeOps.nextUid(),
        kind: 'intro',
        name: res.rawText,
      ),
    );
  }

  Future<void> _openApply(BuildContext context, ProofAppViewModel vm) async {
    final res = await showTermInputDialog(
      context: context,
      title: 'apply [rule or assumption]',
      subtitle:
          'Pick a theorem or assumption whose conclusion matches the Goal.',
      vm: vm,
    );
    if (res == null || res.parsedExpr == null) return;
    await _snap(
      StepNode(
        uid: TreeOps.nextUid(),
        kind: 'apply',
        expr: res.parsedExpr,
      ),
    );
  }

  Future<void> _openUse(BuildContext context, ProofAppViewModel vm) async {
    final res = await showTermInputDialog(
      context: context,
      title: 'use [witness]',
      subtitle:
          'Supply a witness value for the ∃ or ≤ goal (e.g. 0, k + 1, max c c1).',
      vm: vm,
    );
    if (res == null || res.parsedExpr == null) return;
    await _snap(
      StepNode(
        uid: TreeOps.nextUid(),
        kind: 'use',
        expr: res.parsedExpr,
      ),
    );
  }

  Future<void> _openHave(BuildContext context, ProofAppViewModel vm) async {
    final res = await showTermInputDialog(
      context: context,
      title: 'have [name := proof term]',
      subtitle:
          'Build a proof term to add as a new assumption (e.g. h a or add_comm a b — not a bare equation).',
      vm: vm,
      hintText: 'e.g. h a  or  mem_or_not_mem x A',
      showBinderNameField: true,
    );
    if (res == null || res.parsedExpr == null) return;
    await _snap(
      StepNode(
        uid: TreeOps.nextUid(),
        kind: 'have',
        name: res.binderName,
        expr: res.parsedExpr,
      ),
    );
  }

  Future<void> _snapRwWithArgs(
    BuildContext context,
    String ruleId,
    String statement,
  ) async {
    final lv = widget.vm.activeLevel;
    final res = await showTermInputDialog(
      context: context,
      title: 'rw [$ruleId  args...]',
      subtitle:
          'Pass space-separated arguments for $ruleId (wrap compound terms in parentheses, e.g. (b ^ d) a b).',
      statementBanner: statement.isNotEmpty ? '$ruleId : $statement' : null,
      vm: widget.vm,
      hintText: 'e.g. c  or  (a + b) c',
      multiArgMode: true,
      includeRules: false,
    );
    if (res == null || res.parsedArgs == null || res.parsedArgs!.isEmpty) {
      return;
    }
    await _snap(
      StepNode(
        uid: TreeOps.nextUid(),
        kind: 'rw',
        rule: ruleId,
        rev: widget.vm.rewriteReverse && (lv?.allowReverse ?? false),
        target: (lv?.allowAtHyp ?? false) ? widget.vm.rewriteTarget : '',
        occ: (lv?.allowOcc ?? false) ? widget.vm.rewriteOcc : 0,
        args: res.parsedArgs!,
      ),
    );
  }

  Future<void> _showRulePreview(
    BuildContext context, {
    required String title,
    required String subtitle,
    required String statement,
  }) {
    return showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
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
                  color: const Color(0xFFF8FAFC),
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
              const Text(
                '• Forward (→) replaces the left side of "=" with the right side.\n'
                '• Reverse (←) replaces the right side of "=" with the left side.',
                style:
                    TextStyle(fontSize: 12.5, color: ScratchPalette.inkMuted),
              ),
            ],
          ),
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Got it'),
          ),
        ],
      ),
    );
  }

  Future<void> _pickInduction(BuildContext context, StateSnapshot snap) async {
    final natVars = snap.objects
        .where((o) => o.type == 'ℕ' || o.type == 'MyNat')
        .map((o) => o.name)
        .toList();
    final choices =
        natVars.isNotEmpty ? natVars : snap.objects.map((o) => o.name).toList();
    if (choices.isEmpty) {
      _showNotice('No variable in scope yet — try snapping intro first!');
      return;
    }
    if (choices.length == 1) {
      await _snap(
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
    await _snap(
      StepNode(
        uid: TreeOps.nextUid(),
        kind: 'induction',
        target: picked,
        branches: const [<StepNode>[], <StepNode>[]],
      ),
    );
  }

  Future<void> _pickCases(BuildContext context, StateSnapshot snap) async {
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
      _showNotice('No variable or assumption in scope yet — try intro first!');
      return;
    }
    final picked = await AssumptionPickerDialog.show(
      context: context,
      title: 'Split or unpack which assumption or variable?',
      choices: choices,
    );
    if (picked == null || picked.isEmpty) return;
    await _snap(
      StepNode(
        uid: TreeOps.nextUid(),
        kind: 'cases',
        target: picked,
      ),
    );
  }
}

class _RewriteRuleTile extends StatelessWidget {
  const _RewriteRuleTile({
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
  });

  final String ruleId;
  final String statement;
  final bool reverse;
  final String target;
  final int occ;
  final bool disabled;
  final bool allowArgs;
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
      child: Tooltip(
        message: disabled
            ? 'Cannot rewrite $ruleId inside itself'
            : (statement.isNotEmpty ? '$ruleId : $statement' : ruleId),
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
                  child: Semantics(
                    button: !disabled,
                    label: 'Snap rw $arrow$ruleId$occSuffix$atSuffix',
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
                              style: mathMonoStyle.copyWith(
                                color: Colors.white,
                                fontSize: 12.4,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            if (statement.isNotEmpty)
                              Text(
                                statement,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: mathMonoStyle.copyWith(
                                  color: Colors.white.withValues(alpha: 0.92),
                                  fontSize: 11,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                          ],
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
                    child: InkWell(
                      borderRadius: BorderRadius.circular(8),
                      onTap: onSnapWithArgs,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.24),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Text(
                          '+ arg',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );

    if (disabled) return tile;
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
      maxSimultaneousDrags: 1,
      dragAnchorStrategy: pointerDragAnchorStrategy,
      feedback: DraggedBlockFeedback(data: payload),
      childWhenDragging: Opacity(opacity: 0.45, child: tile),
      child: tile,
    );
  }
}
