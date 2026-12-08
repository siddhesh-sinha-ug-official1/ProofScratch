import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../../domain/models/game_models.dart';
import '../../../core/theme.dart';
import '../view_models/proof_app_view_model.dart';

class WorldMapView extends StatelessWidget {
  const WorldMapView({super.key, required this.vm});

  final ProofAppViewModel vm;

  @override
  Widget build(BuildContext context) {
    final pack = vm.activePack;
    if (pack == null) {
      return const Center(child: Text('No courses loaded.'));
    }

    final accent = ScratchPalette.accentForPack(pack.id);
    final accentInk = ScratchPalette.accentInkForPack(pack.id);
    final symbol = ScratchPalette.symbolForPack(pack.id);
    final tiers = <int, List<WorldMeta>>{};
    for (final w in pack.worlds) {
      tiers.putIfAbsent(w.tier, () => []).add(w);
    }
    final sortedTiers = tiers.keys.toList()..sort();

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1120),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Editorial Header
              Wrap(
                spacing: 14,
                runSpacing: 12,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Wrap(
                    spacing: 12,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      OutlinedButton.icon(
                        onPressed: vm.openHub,
                        icon: const Icon(Icons.arrow_back_rounded, size: 16),
                        label: const Text('All Games'),
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              color: accent,
                              borderRadius: BorderRadius.circular(9),
                              border: Border.all(
                                color: accentInk,
                                width: 1.4,
                              ),
                            ),
                            child: Center(
                              child: Text(
                                symbol,
                                style: TextStyle(
                                  fontFamily: 'DejaVuSans',
                                  fontFamilyFallback: const ['DejaVuSansMono'],
                                  fontSize: symbol.length > 2 ? 12 : 18,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                  height: 1.0,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Flexible(
                            child: Semantics(
                              header: true,
                              child: Text(
                                pack.title,
                                style: const TextStyle(
                                  fontSize: 21,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: -0.3,
                                  color: ScratchPalette.inkDark,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  Wrap(
                    spacing: 14,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: ScratchPalette.surfaceMuted,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(color: ScratchPalette.borderLight),
                        ),
                        child: Text(
                          '${vm.solvedInPack(pack)} / ${pack.totalLevels} proved',
                          style: mathMonoBoldStyle.copyWith(
                            fontSize: 12,
                            color: ScratchPalette.inkDark,
                          ),
                        ),
                      ),
                      Tooltip(
                        message:
                            'Bypass prerequisite gates and open any world or level',
                        child: Semantics(
                          toggled: vm.sandboxMode,
                          label: 'Unlock All levels',
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Text(
                                'Unlock All',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: ScratchPalette.inkMuted,
                                ),
                              ),
                              const SizedBox(width: 4),
                              Switch(
                                value: vm.sandboxMode,
                                onChanged: (v) =>
                                    unawaited(vm.toggleSandboxMode(v)),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                pack.subtitle,
                style: const TextStyle(
                  fontSize: 13.8,
                  color: ScratchPalette.inkMuted,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 20),

              for (final tier in sortedTiers) ...[
                Padding(
                  padding: const EdgeInsets.only(bottom: 12, top: 4),
                  child: Row(
                    children: [
                      Text(
                        tier == 0 ? 'Fundamentals' : 'Tier $tier',
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.2,
                          color: ScratchPalette.inkMuted,
                        ),
                      ),
                      const SizedBox(width: 12),
                      const Expanded(child: Divider()),
                    ],
                  ),
                ),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final worlds = tiers[tier]!;
                    final twoCol =
                        constraints.maxWidth >= 860 && worlds.length > 1;
                    if (!twoCol) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (var i = 0; i < worlds.length; i++) ...[
                            if (i > 0) const SizedBox(height: 14),
                            _WorldCard(
                              pack: pack,
                              world: worlds[i],
                              vm: vm,
                              accent: accent,
                            ),
                          ],
                        ],
                      );
                    }

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (var i = 0; i < worlds.length; i += 2) ...[
                          if (i > 0) const SizedBox(height: 14),
                          IntrinsicHeight(
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Expanded(
                                  child: _WorldCard(
                                    pack: pack,
                                    world: worlds[i],
                                    vm: vm,
                                    accent: accent,
                                  ),
                                ),
                                const SizedBox(width: 14),
                                if (i + 1 < worlds.length)
                                  Expanded(
                                    child: _WorldCard(
                                      pack: pack,
                                      world: worlds[i + 1],
                                      vm: vm,
                                      accent: accent,
                                    ),
                                  )
                                else
                                  const Expanded(child: SizedBox.shrink()),
                              ],
                            ),
                          ),
                        ],
                      ],
                    );
                  },
                ),
                const SizedBox(height: 18),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _WorldCard extends StatelessWidget {
  const _WorldCard({
    required this.pack,
    required this.world,
    required this.vm,
    required this.accent,
  });

  final GamePack pack;
  final WorldMeta world;
  final ProofAppViewModel vm;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final unlocked = vm.isWorldUnlocked(pack, world);
    final solvedCount = vm.solvedInWorld(world);
    final allDone =
        world.levels.isNotEmpty && solvedCount == world.levels.length;
    final reqNames = world.requires.map(pack.worldTitleForId).join(', ');

    return Card(
      color: unlocked
          ? ScratchPalette.panelBg
          : ScratchPalette.surfaceMuted.withValues(alpha: 0.72),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: unlocked
                        ? accent.withValues(alpha: 0.08)
                        : ScratchPalette.surfaceMuted,
                    borderRadius: BorderRadius.circular(9),
                    border: Border.all(
                      color: unlocked
                          ? accent.withValues(alpha: 0.22)
                          : ScratchPalette.borderLight,
                    ),
                  ),
                  child: Icon(
                    ScratchPalette.worldIconData(world.id),
                    size: 19,
                    color: unlocked
                        ? ScratchPalette.accentInkForPack(pack.id)
                        : ScratchPalette.inkSubtle,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        world.title,
                        style: TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w700,
                          color: unlocked
                              ? ScratchPalette.inkDark
                              : ScratchPalette.inkMuted,
                        ),
                      ),
                      if (reqNames.isNotEmpty)
                        Text(
                          'Requires: $reqNames',
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: ScratchPalette.inkSubtle,
                          ),
                        ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: allDone
                        ? ScratchPalette.successBg
                        : ScratchPalette.surfaceMuted,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: allDone
                          ? ScratchPalette.successBorder
                          : ScratchPalette.borderLight,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (allDone) ...[
                        const Icon(
                          Icons.check_rounded,
                          size: 13,
                          color: ScratchPalette.successInk,
                        ),
                        const SizedBox(width: 3),
                      ],
                      Text(
                        allDone
                            ? 'Complete'
                            : '$solvedCount / ${world.levels.length}',
                        style: mathMonoBoldStyle.copyWith(
                          fontSize: 11.5,
                          color: allDone
                              ? ScratchPalette.successInk
                              : ScratchPalette.inkMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              world.description,
              style: const TextStyle(
                fontSize: 13,
                color: ScratchPalette.inkMuted,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final lv in world.levels)
                  _LevelPill(
                    level: lv,
                    unlocked: unlocked && vm.isLevelUnlocked(world, lv.id),
                    solved: vm.solvedKeys.contains(lv.storageKey),
                    accent: accent,
                    onTap: () => unawaited(
                      vm.openLevel(
                        packId: pack.id,
                        worldId: world.id,
                        levelId: lv.id,
                      ),
                    ),
                    onLockedTap: () {
                      final prevLabel = vm.previousLevelLabel(world, lv.id);
                      final msg = !unlocked
                          ? 'Finish $reqNames first, or enable Unlock All.'
                          : (prevLabel != null
                              ? 'Prove $prevLabel first, or enable Unlock All.'
                              : 'Complete earlier levels first, or enable Unlock All.');
                      ScaffoldMessenger.of(context)
                        ..hideCurrentSnackBar()
                        ..showSnackBar(SnackBar(content: Text(msg)));
                    },
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _LevelPill extends StatelessWidget {
  const _LevelPill({
    required this.level,
    required this.unlocked,
    required this.solved,
    required this.accent,
    required this.onTap,
    required this.onLockedTap,
  });

  final LevelMeta level;
  final bool unlocked;
  final bool solved;
  final Color accent;
  final VoidCallback onTap;
  final VoidCallback onLockedTap;

  @override
  Widget build(BuildContext context) {
    final bg = solved
        ? ScratchPalette.finishFill
        : (unlocked
            ? (level.isBoss ? ScratchPalette.orangeFill : accent)
            : ScratchPalette.surfaceMuted);
    final fg = unlocked || solved ? Colors.white : ScratchPalette.inkMuted;
    final stateLabel = solved
        ? 'proved'
        : (unlocked ? (level.isBoss ? 'boss level' : 'unlocked') : 'locked');

    return Tooltip(
      message: 'L${level.id}: ${level.title}\n${level.subtitle}',
      child: Semantics(
        container: true,
        button: true,
        label: 'Level ${level.id} ${level.title}, $stateLabel',
        child: Material(
          color: bg,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(9),
            side: !unlocked && !solved
                ? const BorderSide(color: ScratchPalette.borderLight)
                : BorderSide.none,
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: unlocked ? onTap : onLockedTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 34),
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (!unlocked)
                      const Icon(
                        Icons.lock_outline_rounded,
                        size: 13.5,
                        color: ScratchPalette.inkSubtle,
                      )
                    else if (solved)
                      const Icon(
                        Icons.check_circle_rounded,
                        size: 14,
                        color: Colors.white,
                      )
                    else if (level.isBoss)
                      const Icon(
                        Icons.workspace_premium_rounded,
                        size: 14,
                        color: Colors.white,
                      ),
                    if (!unlocked || solved || level.isBoss)
                      const SizedBox(width: 5),
                    Flexible(
                      child: Text(
                        'L${level.id} ${level.title}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: fg,
                          fontSize: 12.2,
                          fontWeight: FontWeight.w700,
                        ),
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
