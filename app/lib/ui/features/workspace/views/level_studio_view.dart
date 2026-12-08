import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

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
    widget.vm.addListener(_onVmChanged);
    HardwareKeyboard.instance.addHandler(_handleKeyEvent);
    _scheduleScrollActiveLevelTab();
  }

  @override
  void didUpdateWidget(covariant LevelStudioView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.vm != widget.vm) {
      oldWidget.vm.removeListener(_onVmChanged);
      widget.vm.addListener(_onVmChanged);
    }
    _scheduleScrollActiveLevelTab();
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_handleKeyEvent);
    widget.vm.removeListener(_onVmChanged);
    super.dispose();
  }

  void _onVmChanged() {
    _scheduleScrollActiveLevelTab();
  }

  bool _handleKeyEvent(KeyEvent event) {
    if (!mounted || event is! KeyDownEvent) return false;
    final route = ModalRoute.of(context);
    if (route != null && !route.isCurrent) return false;

    final focusCtx = FocusManager.instance.primaryFocus?.context;
    final inEditableText = focusCtx != null &&
        (focusCtx.widget is EditableText ||
            focusCtx.findAncestorWidgetOfExactType<EditableText>() != null);
    if (inEditableText) return false;

    final vm = widget.vm;
    final key = event.logicalKey;

    if (key == LogicalKeyboardKey.escape) {
      if (vm.focusedStepKey != null) {
        vm.selectStep(null);
        return true;
      }
      return false;
    }

    final kb = HardwareKeyboard.instance;
    final primaryMod = kb.isControlPressed || kb.isMetaPressed;
    if (!primaryMod || kb.isAltPressed) return false;

    if (key == LogicalKeyboardKey.keyZ) {
      if (kb.isShiftPressed) {
        if (vm.canRedo) {
          unawaited(vm.redo());
          return true;
        }
      } else {
        if (vm.canUndo) {
          unawaited(vm.undoLast());
          return true;
        }
      }
    } else if (key == LogicalKeyboardKey.keyY &&
        kb.isControlPressed &&
        !kb.isShiftPressed) {
      if (vm.canRedo) {
        unawaited(vm.redo());
        return true;
      }
    }
    return false;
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

    final eval = vm.evalState;
    final isSolved = eval != null && eval.solved && eval.kernelVerified;
    final errMsg = vm.evalError ??
        vm.focusedBranch?.error?.friendly ??
        eval?.firstError?.friendly;
    final isNarrow = MediaQuery.sizeOf(context).width < 520;

    return Column(
      children: [
        // Top World & Level Switcher Bar
        Container(
          padding: EdgeInsets.symmetric(
            horizontal: isNarrow ? 8 : 12,
            vertical: 7,
          ),
          decoration: const BoxDecoration(
            color: ScratchPalette.panelBg,
            border: Border(
              bottom: BorderSide(color: ScratchPalette.borderLight),
            ),
          ),
          child: Row(
            children: [
              Tooltip(
                message: 'World Map: ${world.title}',
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: EdgeInsets.symmetric(
                      horizontal: isNarrow ? 8 : 11,
                      vertical: 8,
                    ),
                  ),
                  onPressed: vm.openWorldMap,
                  icon: const Icon(Icons.arrow_back_rounded, size: 15),
                  label: Text(
                    isNarrow ? 'Map' : world.shortTitle,
                    style: const TextStyle(fontSize: 12.5),
                  ),
                ),
              ),
              const SizedBox(width: 8),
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
                              final prevLabel =
                                  vm.previousLevelLabel(world, item.id);
                              final msg = prevLabel != null
                                  ? 'Prove $prevLabel first, or turn on Unlock All on the World Map.'
                                  : 'Complete earlier levels first, or turn on Unlock All on the World Map.';
                              ScaffoldMessenger.of(context)
                                ..hideCurrentSnackBar()
                                ..showSnackBar(SnackBar(content: Text(msg)));
                            },
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '${vm.solvedInWorld(world)}/${world.levels.length}',
                style: mathMonoBoldStyle.copyWith(
                  fontSize: 12,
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
                final paletteWidth =
                    (constraints.maxWidth * 0.255).clamp(265.0, 305.0);
                final stateWidth =
                    (constraints.maxWidth * 0.285).clamp(295.0, 345.0);
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(
                      width: paletteWidth,
                      child: BlockPaletteWidget(vm: vm),
                    ),
                    Expanded(child: ProofStackWidget(vm: vm)),
                    SizedBox(
                      width: stateWidth,
                      child: StatePanelWidget(vm: vm),
                    ),
                  ],
                );
              }
              if (constraints.maxWidth >= 680) {
                return _TabletStudioSplit(
                  vm: vm,
                  isSolved: isSolved,
                  errMsg: errMsg,
                );
              }
              return _MobileStudioTabs(
                vm: vm,
                isSolved: isSolved,
                errMsg: errMsg,
              );
            },
          ),
        ),
      ],
    );
  }
}

class _TabletStudioSplit extends StatefulWidget {
  const _TabletStudioSplit({
    required this.vm,
    required this.isSolved,
    required this.errMsg,
  });

  final ProofAppViewModel vm;
  final bool isSolved;
  final String? errMsg;

  @override
  State<_TabletStudioSplit> createState() => _TabletStudioSplitState();
}

class _TabletStudioSplitState extends State<_TabletStudioSplit>
    with SingleTickerProviderStateMixin {
  late final TabController _tabCtrl;

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final vm = widget.vm;
    final compactGoal = vm.activeSnapshot.goals.isNotEmpty
        ? '⊢ ${vm.activeSnapshot.goals.first}'
        : 'All goals proved';

    return Column(
      children: [
        if (widget.isSolved)
          _CompactSolvedBanner(vm: vm)
        else
          Semantics(
            button: true,
            label: 'Open Lean State tab',
            child: Material(
              color: widget.errMsg != null
                  ? ScratchPalette.errorBg
                  : const Color(0xFFEBF2FA),
              child: InkWell(
                onTap: () => _tabCtrl.animateTo(1),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  decoration: const BoxDecoration(
                    border: Border(
                      bottom: BorderSide(color: ScratchPalette.borderLight),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        widget.errMsg != null
                            ? Icons.error_outline_rounded
                            : Icons.flag_outlined,
                        size: 16,
                        color: widget.errMsg != null
                            ? ScratchPalette.errorInk
                            : ScratchPalette.brandInk,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          widget.errMsg ?? compactGoal,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: mathMonoStyle.copyWith(
                            fontSize: 13,
                            color: widget.errMsg != null
                                ? ScratchPalette.errorInk
                                : ScratchPalette.inkDark,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      const Icon(
                        Icons.chevron_right_rounded,
                        size: 16,
                        color: ScratchPalette.inkMuted,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                width: 280,
                child: BlockPaletteWidget(vm: vm),
              ),
              Expanded(
                child: Column(
                  children: [
                    Material(
                      color: ScratchPalette.panelBg,
                      child: TabBar(
                        controller: _tabCtrl,
                        tabs: [
                          Tab(
                            text: vm.totalBlockCount > 0
                                ? 'Proof (${vm.totalBlockCount})'
                                : 'Proof Blocks',
                          ),
                          Tab(
                            text: widget.errMsg != null
                                ? 'Lean State (!)'
                                : 'Lean State',
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: TabBarView(
                        controller: _tabCtrl,
                        children: [
                          ProofStackWidget(vm: vm),
                          StatePanelWidget(vm: vm),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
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
        : 'All goals proved';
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
              decoration: BoxDecoration(
                color: widget.errMsg != null
                    ? ScratchPalette.errorBg
                    : const Color(0xFFEBF2FA),
                border: const Border(
                  bottom: BorderSide(color: ScratchPalette.borderLight),
                ),
              ),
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
                                  fontWeight: FontWeight.w700,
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
                                    : ScratchPalette.inkDark,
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
          color: ScratchPalette.panelBg,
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
                compactMode: true,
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
    final isLast = vm.isLastLevelInWorld;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: const BoxDecoration(
        color: ScratchPalette.successBg,
        border: Border(
          bottom: BorderSide(color: ScratchPalette.successBorder),
        ),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.check_circle_rounded,
            size: 19,
            color: ScratchPalette.finishFill,
          ),
          const SizedBox(width: 8),
          const Expanded(
            child: Text(
              'Level Proved',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 13.5,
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
            icon: Icon(
              isLast ? Icons.map_outlined : Icons.arrow_forward_rounded,
              size: 16,
            ),
            label: Text(isLast ? 'Back to World Map' : 'Next Level'),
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
        ? ScratchPalette.brandInk
        : (solved ? ScratchPalette.successBg : ScratchPalette.surfaceMuted);
    final fg = selected
        ? ScratchPalette.panelBg
        : (solved
            ? ScratchPalette.successInk
            : (unlocked ? ScratchPalette.inkDark : ScratchPalette.inkSubtle));

    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        selected: selected,
        label:
            '$tooltip${solved ? ', proved' : ''}${unlocked ? '' : ', locked'}',
        child: Material(
          color: bg,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(999),
            side: BorderSide(
              color: selected
                  ? ScratchPalette.brandInk
                  : (solved
                      ? ScratchPalette.successBorder
                      : ScratchPalette.borderLight),
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: unlocked ? onTap : onLockedTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 34),
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (!unlocked) ...[
                      Icon(Icons.lock_outline_rounded, size: 12.5, color: fg),
                      const SizedBox(width: 4),
                    ] else if (solved) ...[
                      Icon(
                        Icons.check_circle_rounded,
                        size: 13.5,
                        color: selected
                            ? ScratchPalette.panelBg
                            : ScratchPalette.finishFill,
                      ),
                      const SizedBox(width: 4),
                    ] else if (isBoss) ...[
                      Icon(
                        Icons.workspace_premium_rounded,
                        size: 13.5,
                        color: selected
                            ? ScratchPalette.panelBg
                            : ScratchPalette.orangeFill,
                      ),
                      const SizedBox(width: 4),
                    ],
                    Text(
                      label,
                      style: mathMonoBoldStyle.copyWith(
                        fontSize: 12,
                        color: fg,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
