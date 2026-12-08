import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../../core/theme.dart';
import '../view_models/proof_app_view_model.dart';
import 'block_palette_widget.dart';
import 'proof_stack_widget.dart';
import 'state_panel_widget.dart';

class LevelStudioView extends StatefulWidget {
  const LevelStudioView({super.key, required this.vm});

  final ProofAppViewModel vm;

  @override
  State<LevelStudioView> createState() => _LevelStudioViewState();
}

class _LevelStudioViewState extends State<LevelStudioView> {
  final Map<String, GlobalKey> _levelTabKeys = <String, GlobalKey>{};
  String _lastScrolledLevelKey = '';

  @override
  void initState() {
    super.initState();
    _scheduleScrollActiveLevelTab();
  }

  @override
  void didUpdateWidget(covariant LevelStudioView oldWidget) {
    super.didUpdateWidget(oldWidget);
    _scheduleScrollActiveLevelTab();
  }

  void _scheduleScrollActiveLevelTab() {
    final key = widget.vm.activeLevel?.storageKey ?? '';
    if (key.isEmpty || key == _lastScrolledLevelKey) return;
    _lastScrolledLevelKey = key;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final tabCtx = _levelTabKeys[key]?.currentContext;
      if (tabCtx != null) {
        unawaited(
          Scrollable.ensureVisible(
            tabCtx,
            alignment: 0.4,
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOut,
          ),
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final vm = widget.vm;
    final pack = vm.activePack;
    final world = vm.activeWorld;
    final lv = vm.activeLevel;
    if (pack == null || world == null || lv == null) {
      return const Center(child: Text('Select a level to begin.'));
    }

    _scheduleScrollActiveLevelTab();

    final eval = vm.evalState;
    final isSolved = eval != null && eval.solved && eval.kernelVerified;
    final errMsg = vm.evalError ??
        vm.focusedBranch?.error?.friendly ??
        eval?.firstError?.friendly;

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.keyZ, control: true): () {
          if (vm.canUndo) unawaited(vm.undoLast());
        },
        const SingleActivator(LogicalKeyboardKey.keyZ, meta: true): () {
          if (vm.canUndo) unawaited(vm.undoLast());
        },
        const SingleActivator(LogicalKeyboardKey.keyY, control: true): () {
          if (vm.canRedo) unawaited(vm.redo());
        },
        const SingleActivator(
          LogicalKeyboardKey.keyZ,
          control: true,
          shift: true,
        ): () {
          if (vm.canRedo) unawaited(vm.redo());
        },
        const SingleActivator(
          LogicalKeyboardKey.keyZ,
          meta: true,
          shift: true,
        ): () {
          if (vm.canRedo) unawaited(vm.redo());
        },
      },
      child: Focus(
        autofocus: true,
        child: Column(
          children: [
            // Top World & Level Switcher Bar
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: const BoxDecoration(
                color: Colors.white,
                border: Border(
                  bottom: BorderSide(color: ScratchPalette.borderLight),
                ),
              ),
              child: Row(
                children: [
                  OutlinedButton.icon(
                    onPressed: vm.openWorldMap,
                    icon: const Icon(Icons.map_outlined, size: 16),
                    label: Text(world.shortTitle),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          for (final item in world.levels)
                            Padding(
                              key: _levelTabKeys.putIfAbsent(
                                item.storageKey,
                                GlobalKey.new,
                              ),
                              padding: const EdgeInsets.only(right: 6),
                              child: _LevelTabPill(
                                label: 'L${item.id}',
                                isBoss: item.isBoss,
                                tooltip: 'L${item.id}: ${item.title}',
                                selected: item.id == lv.id,
                                solved: vm.solvedKeys.contains(item.storageKey),
                                unlocked: vm.isLevelUnlocked(world, item.id),
                                onTap: () => unawaited(
                                  vm.openLevel(
                                    packId: pack.id,
                                    worldId: world.id,
                                    levelId: item.id,
                                  ),
                                ),
                                onLockedTap: () {
                                  ScaffoldMessenger.of(context)
                                    ..hideCurrentSnackBar()
                                    ..showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          'Prove L${item.id - 1} first — or enable Sandbox (Unlock All) on the World Map!',
                                        ),
                                      ),
                                    );
                                },
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '${vm.solvedInWorld(world)}/${world.levels.length} ★',
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 12.5,
                      color: ScratchPalette.inkMuted,
                    ),
                  ),
                ],
              ),
            ),

            // Adaptive Studio Layout (Desktop 3-col / Tablet 2-col / Mobile Tabs)
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  if (constraints.maxWidth >= 1020) {
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        SizedBox(width: 325, child: BlockPaletteWidget(vm: vm)),
                        Expanded(child: ProofStackWidget(vm: vm)),
                        SizedBox(width: 355, child: StatePanelWidget(vm: vm)),
                      ],
                    );
                  }
                  if (constraints.maxWidth >= 680) {
                    final compactGoal = vm.activeSnapshot.goals.isNotEmpty
                        ? '⊢ ${vm.activeSnapshot.goals.first}'
                        : '✓ All goals proved!';
                    return Column(
                      children: [
                        if (isSolved)
                          _CompactSolvedBanner(vm: vm)
                        else
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 7,
                            ),
                            decoration: BoxDecoration(
                              color: errMsg != null
                                  ? ScratchPalette.errorBg
                                  : const Color(0xFFEFF6FF),
                              border: const Border(
                                bottom: BorderSide(
                                  color: ScratchPalette.borderLight,
                                ),
                              ),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  errMsg != null
                                      ? Icons.error_outline_rounded
                                      : Icons.flag_circle_outlined,
                                  size: 16,
                                  color: errMsg != null
                                      ? ScratchPalette.errorInk
                                      : ScratchPalette.motionBorder,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    errMsg ?? compactGoal,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: mathMonoStyle.copyWith(
                                      fontSize: 13,
                                      color: errMsg != null
                                          ? ScratchPalette.errorInk
                                          : ScratchPalette.motionBorder,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        Expanded(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              SizedBox(
                                width: 290,
                                child: BlockPaletteWidget(vm: vm),
                              ),
                              Expanded(
                                child: DefaultTabController(
                                  length: 2,
                                  child: Column(
                                    children: [
                                      Material(
                                        color: Colors.white,
                                        child: TabBar(
                                          tabs: [
                                            Tab(
                                              text: vm.totalBlockCount > 0
                                                  ? 'Proof (${vm.totalBlockCount})'
                                                  : 'Proof Blocks',
                                            ),
                                            Tab(
                                              text: errMsg != null
                                                  ? 'Lean State (!)'
                                                  : 'Lean State',
                                            ),
                                          ],
                                        ),
                                      ),
                                      Expanded(
                                        child: TabBarView(
                                          children: [
                                            ProofStackWidget(vm: vm),
                                            StatePanelWidget(vm: vm),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    );
                  }

                  // Compact / Phone Layout: Live Status Strip + Solved/Error cues + 3 badged tabs
                  return _MobileStudioTabs(
                    vm: vm,
                    isSolved: isSolved,
                    errMsg: errMsg,
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MobileStudioTabs extends StatefulWidget {
  const _MobileStudioTabs({
    required this.vm,
    required this.isSolved,
    required this.errMsg,
  });

  final ProofAppViewModel vm;
  final bool isSolved;
  final String? errMsg;

  @override
  State<_MobileStudioTabs> createState() => _MobileStudioTabsState();
}

class _MobileStudioTabsState extends State<_MobileStudioTabs>
    with SingleTickerProviderStateMixin {
  late final TabController _tabCtrl;

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final vm = widget.vm;
    final miniGoal = vm.activeSnapshot.goals.isNotEmpty
        ? '⊢ ${vm.activeSnapshot.goals.first}'
        : '✓ All goals proved!';
    final branchLabel =
        vm.focusedBranchKey.isNotEmpty ? vm.focusedBranch?.label : null;

    return Column(
      children: [
        if (widget.isSolved)
          _CompactSolvedBanner(vm: vm)
        else
          Semantics(
            liveRegion: true,
            label: widget.errMsg != null
                ? 'Lean error: ${widget.errMsg}'
                : 'Current goal: $miniGoal',
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              color: widget.errMsg != null
                  ? ScratchPalette.errorBg
                  : const Color(0xFFEFF6FF),
              child: Row(
                children: [
                  Expanded(
                    child: Semantics(
                      button: true,
                      label: 'Open Lean State panel',
                      child: InkWell(
                        onTap: () => _tabCtrl.animateTo(2),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (branchLabel != null)
                              Text(
                                branchLabel,
                                style: const TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w800,
                                  color: ScratchPalette.warnInk,
                                ),
                              ),
                            Text(
                              widget.errMsg ?? miniGoal,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: mathMonoStyle.copyWith(
                                fontSize: 12.5,
                                color: widget.errMsg != null
                                    ? ScratchPalette.errorInk
                                    : ScratchPalette.motionBorder,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Undo',
                    visualDensity: VisualDensity.compact,
                    onPressed:
                        vm.canUndo ? () => unawaited(vm.undoLast()) : null,
                    icon: const Icon(Icons.undo_rounded, size: 19),
                  ),
                ],
              ),
            ),
          ),
        Material(
          color: Colors.white,
          child: TabBar(
            controller: _tabCtrl,
            tabs: [
              const Tab(text: 'Blocks'),
              Tab(
                text: vm.totalBlockCount > 0
                    ? 'Proof (${vm.totalBlockCount})'
                    : 'Proof',
              ),
              Tab(
                text: widget.errMsg != null ? 'State (!)' : 'State',
              ),
            ],
          ),
        ),
        Expanded(
          child: TabBarView(
            controller: _tabCtrl,
            children: [
              BlockPaletteWidget(
                vm: vm,
                onBlockSnapped: () {
                  if (!mounted) return;
                  final hasError = vm.evalError != null ||
                      vm.focusedBranch?.error != null ||
                      vm.evalState?.firstError != null;
                  if (hasError) return;
                  ScaffoldMessenger.of(context)
                    ..hideCurrentSnackBar()
                    ..showSnackBar(
                      const SnackBar(
                        content: Text('Block snapped into proof!'),
                        duration: Duration(milliseconds: 900),
                      ),
                    );
                },
              ),
              ProofStackWidget(
                vm: vm,
                onRequestBlockTray: () => _tabCtrl.animateTo(0),
              ),
              StatePanelWidget(vm: vm),
            ],
          ),
        ),
      ],
    );
  }
}

class _CompactSolvedBanner extends StatelessWidget {
  const _CompactSolvedBanner({required this.vm});

  final ProofAppViewModel vm;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      color: ScratchPalette.successBg,
      child: Row(
        children: [
          const Icon(
            Icons.verified_rounded,
            size: 20,
            color: ScratchPalette.finishFill,
          ),
          const SizedBox(width: 8),
          const Expanded(
            child: Text(
              'Level Proved in Lean 4 (0 sorry)!',
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 13,
                color: ScratchPalette.successInk,
              ),
            ),
          ),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: ScratchPalette.finishFill,
              visualDensity: VisualDensity.compact,
            ),
            onPressed: () => unawaited(vm.openNextLevel()),
            icon: const Icon(Icons.arrow_forward_rounded, size: 16),
            label: const Text('Next'),
          ),
        ],
      ),
    );
  }
}

class _LevelTabPill extends StatelessWidget {
  const _LevelTabPill({
    required this.label,
    required this.isBoss,
    required this.tooltip,
    required this.selected,
    required this.solved,
    required this.unlocked,
    required this.onTap,
    required this.onLockedTap,
  });

  final String label;
  final bool isBoss;
  final String tooltip;
  final bool selected;
  final bool solved;
  final bool unlocked;
  final VoidCallback onTap;
  final VoidCallback onLockedTap;

  @override
  Widget build(BuildContext context) {
    final bg = selected
        ? ScratchPalette.motionFill
        : (solved
            ? ScratchPalette.finishFill.withValues(alpha: 0.16)
            : const Color(0xFFF1F5F9));
    final fg = selected
        ? Colors.white
        : (solved
            ? ScratchPalette.successInk
            : (unlocked ? ScratchPalette.inkDark : ScratchPalette.inkMuted));

    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        selected: selected,
        label:
            '$tooltip${solved ? ', proved' : ''}${unlocked ? '' : ', locked'}',
        child: Material(
          color: bg,
          borderRadius: BorderRadius.circular(999),
          child: InkWell(
            borderRadius: BorderRadius.circular(999),
            onTap: unlocked ? onTap : onLockedTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (!unlocked) ...[
                    const Icon(Icons.lock_outline, size: 12),
                    const SizedBox(width: 4),
                  ] else if (solved) ...[
                    Icon(
                      Icons.check_circle,
                      size: 13,
                      color:
                          selected ? Colors.white : ScratchPalette.finishFill,
                    ),
                    const SizedBox(width: 4),
                  ] else if (isBoss) ...[
                    Icon(
                      Icons.workspace_premium_rounded,
                      size: 13,
                      color:
                          selected ? Colors.white : ScratchPalette.orangeFill,
                    ),
                    const SizedBox(width: 4),
                  ],
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: fg,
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
