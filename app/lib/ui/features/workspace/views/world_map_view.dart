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
      return const Center(child: Text('No game packs loaded.'));
    }

    final accent = ScratchPalette.accentForPack(pack.id);
    final accentInk = ScratchPalette.accentInkForPack(pack.id);
    final tiers = <int, List<WorldMeta>>{};
    for (final w in pack.worlds) {
      tiers.putIfAbsent(w.tier, () => []).add(w);
    }
    final sortedTiers = tiers.keys.toList()..sort();

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1120),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Overflow-safe Responsive Header
              Wrap(
                spacing: 12,
                runSpacing: 10,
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
                        icon: const Icon(Icons.arrow_back, size: 17),
                        label: const Text('All Games'),
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            ScratchPalette.packIconData(pack.id),
                            size: 24,
                            color: accentInk,
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              pack.title,
                              style: const TextStyle(
                                fontSize: 21,
                                fontWeight: FontWeight.w900,
                                color: ScratchPalette.inkDark,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  Wrap(
                    spacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Chip(
                        backgroundColor: accent.withValues(alpha: 0.14),
                        side: BorderSide.none,
                        label: Text(
                          '${vm.solvedInPack(pack)} / ${pack.totalLevels} Proved',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            color: accentInk,
                          ),
                        ),
                      ),
                      Tooltip(
                        message:
                            'Bypass prerequisite gates and jump to any world or level',
                        child: Semantics(
                          toggled: vm.sandboxMode,
                          label: 'Unlock All levels in sandbox mode',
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
              const SizedBox(height: 6),
              Text(
                pack.subtitle,
                style: const TextStyle(
                  fontSize: 14,
                  color: ScratchPalette.inkMuted,
                ),
              ),
              const SizedBox(height: 18),

              for (final tier in sortedTiers) ...[
                Padding(
                  padding: const EdgeInsets.only(bottom: 10, top: 6),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          tier == 0 ? 'START HERE' : 'TIER $tier',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w900,
                            color: accentInk,
                            letterSpacing: 0.6,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      const Expanded(child: Divider()),
                    ],
                  ),
                ),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final worlds = tiers[tier]!;
                    final cols = constraints.maxWidth >= 900
                        ? (worlds.length == 1 ? 1 : 2)
                        : 1;
                    return Wrap(
                      spacing: 14,
                      runSpacing: 14,
                      children: [
                        for (final w in worlds)
                          SizedBox(
                            width:
                                (constraints.maxWidth - 14 * (cols - 1)) / cols,
                            child: _WorldCard(
                              pack: pack,
                              world: w,
                              vm: vm,
                              accent: accent,
                            ),
                          ),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 14),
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
      color: unlocked ? Colors.white : const Color(0xFFF8FAFC),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: unlocked ? 0.14 : 0.08),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    ScratchPalette.worldIconData(world.id),
                    size: 20,
                    color: unlocked
                        ? ScratchPalette.accentInkForPack(pack.id)
                        : ScratchPalette.inkMuted,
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
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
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
                            color: ScratchPalette.inkMuted,
                          ),
                        ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: allDone
                        ? ScratchPalette.successBg
                        : const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    allDone
                        ? '★ Complete'
                        : '$solvedCount / ${world.levels.length}',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: allDone
                          ? ScratchPalette.successInk
                          : ScratchPalette.inkDark,
                    ),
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
                      final msg = !unlocked
                          ? 'Finish $reqNames first — or turn on Unlock All!'
                          : 'Prove L${lv.id - 1} first — or turn on Unlock All!';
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
            : const Color(0xFFE2E8F0));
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
          borderRadius: BorderRadius.circular(10),
          child: InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: unlocked ? onTap : onLockedTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (!unlocked)
                    const Icon(
                      Icons.lock_outline,
                      size: 13,
                      color: ScratchPalette.inkMuted,
                    )
                  else if (solved)
                    const Icon(
                      Icons.check_circle,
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
                    const SizedBox(width: 4),
                  Flexible(
                    child: Text(
                      'L${level.id} ${level.title}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: fg,
                        fontSize: 12.2,
                        fontWeight: FontWeight.w800,
                      ),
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
