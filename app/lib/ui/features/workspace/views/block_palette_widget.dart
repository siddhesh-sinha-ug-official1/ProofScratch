import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../../domain/models/game_models.dart';
import '../../../../domain/models/step_node.dart';
import '../../../core/theme.dart';
import '../view_models/proof_app_view_model.dart';
import 'block_drag_data.dart';
import 'palette_rewrite_section.dart';
import 'palette_tactic_dialogs.dart';
import 'shared_widgets.dart';

class BlockPaletteWidget extends StatefulWidget {
  const BlockPaletteWidget({
    super.key,
    required this.vm,
    this.onBlockSnapped,
    this.compactMode = false,
  });

  final ProofAppViewModel vm;
  final VoidCallback? onBlockSnapped;
  final bool compactMode;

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
          borderRadius: BorderRadius.circular(11),
          boxShadow: [
            BoxShadow(
              color: ScratchPalette.hatFill.withValues(alpha: 0.45),
              blurRadius: 8,
              spreadRadius: 1,
            ),
          ],
        ),
        child: button,
      );
    }
    if (dragNodeBuilder == null || widget.compactMode) return button;
    final payload = PaletteBlockDragData(
      buildNode: dragNodeBuilder,
      label: label,
      fill: c.fill,
      border: c.border,
      fg: c.fg,
    );
    return Draggable<BlockDragData>(
      data: payload,
      affinity: Axis.horizontal,
      maxSimultaneousDrags: 1,
      dragAnchorStrategy: pointerDragAnchorStrategy,
      feedback: DraggedBlockFeedback(data: payload),
      childWhenDragging: Opacity(opacity: 0.45, child: button),
      child: button,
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

    final filteredAssumptions = snap.assumptions.where((h) {
      if (search.isEmpty) return true;
      return h.name.toLowerCase().contains(search) ||
          h.prop.toLowerCase().contains(search);
    }).toList();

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
    final showSearch = tactics.contains(TacticKind.rw) &&
        (lv.allowedRules.length + snap.assumptions.length > 6);
    final isTutorialStart = lv.packId == 'nng4' &&
        lv.worldId == 'tutorial' &&
        lv.id == 1 &&
        vm.steps.isEmpty;

    return Container(
      decoration: const BoxDecoration(
        color: ScratchPalette.panelBg,
        border: Border(right: BorderSide(color: ScratchPalette.borderLight)),
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(
                      Icons.extension_rounded,
                      size: 17,
                      color: ScratchPalette.brandInk,
                    ),
                    SizedBox(width: 6),
                    Text(
                      'Block Tray',
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: ScratchPalette.inkDark,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  widget.compactMode
                      ? 'Tap a block to add it.'
                      : 'Tap or drag a block onto the canvas.',
                  style: const TextStyle(
                    fontSize: 12,
                    color: ScratchPalette.inkMuted,
                  ),
                ),
                if (showSharedTarget) ...[
                  const SizedBox(height: 9),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: ScratchPalette.surfaceMuted,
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
                            fontWeight: FontWeight.w700,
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
                if (showSearch) ...[
                  const SizedBox(height: 9),
                  TextField(
                    controller: _searchCtrl,
                    decoration: InputDecoration(
                      hintText: 'Search theorems...',
                      prefixIcon: const Icon(Icons.search_rounded, size: 17),
                      suffixIcon: _searchCtrl.text.isEmpty
                          ? null
                          : IconButton(
                              tooltip: 'Clear search',
                              icon: const Icon(Icons.clear_rounded, size: 16),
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
                          subtitle: isTutorialStart
                              ? 'Start here'
                              : 'both sides match',
                          highlight: isTutorialStart,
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
                          onTap: () => unawaited(
                            openExactDialog(context, vm, snap, _snap),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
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
                          onTap: () => unawaited(
                            pickInductionTarget(
                              context,
                              snap,
                              _snap,
                              _showNotice,
                            ),
                          ),
                        ),
                      if (tactics.contains(TacticKind.cases))
                        _tacticButton(
                          kind: 'cases',
                          label: 'cases [h]',
                          subtitle: 'split or unpack',
                          onTap: () => unawaited(
                            pickCasesTarget(context, snap, _snap, _showNotice),
                          ),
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
                  const SizedBox(height: 16),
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
                          onTap: () => unawaited(
                            openIntroDialog(context, vm, _snap),
                          ),
                        ),
                      if (tactics.contains(TacticKind.apply))
                        _tacticButton(
                          kind: 'apply',
                          label: 'apply [rule]',
                          subtitle: 'work backwards',
                          onTap: () => unawaited(
                            openApplyDialog(context, vm, _snap),
                          ),
                        ),
                      if (tactics.contains(TacticKind.use))
                        _tacticButton(
                          kind: 'use',
                          label: 'use [witness]',
                          subtitle: 'give ∃ / ≤ value',
                          onTap: () => unawaited(
                            openUseDialog(context, vm, _snap),
                          ),
                        ),
                      if (tactics.contains(TacticKind.have))
                        _tacticButton(
                          kind: 'have',
                          label: 'have [h := ...]',
                          subtitle: 'add helper fact',
                          onTap: () => unawaited(
                            openHaveDialog(context, vm, _snap),
                          ),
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
                  const SizedBox(height: 16),
                ],
                if (tactics.contains(TacticKind.rw))
                  PaletteRewriteSection(
                    vm: vm,
                    level: lv,
                    filteredAssumptions: filteredAssumptions,
                    rules: rules,
                    filteredRules: filteredRules,
                    search: search,
                    targetHyp: targetHyp,
                    compactMode: widget.compactMode,
                    onSnap: _snap,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
