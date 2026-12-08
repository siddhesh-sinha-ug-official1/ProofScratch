import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../../core/app_config.dart';
import '../../../../domain/models/game_models.dart';
import '../../../core/theme.dart';
import '../view_models/proof_app_view_model.dart';

class GameHubView extends StatelessWidget {
  const GameHubView({super.key, required this.vm});

  final ProofAppViewModel vm;

  @override
  Widget build(BuildContext context) {
    final packs = vm.packs;
    final total = vm.totalLevels;
    final solved = vm.totalSolvedCount;
    final pct = total == 0 ? 0.0 : (solved / total).clamp(0.0, 1.0);
    final leanVersion = vm.packsResponse?.leanVersion ?? kLeanExpectedVersion;

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1180),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Hero Banner (WCAG AA contrast via darkPillScrim + pure white ink)
              Container(
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [
                      ScratchPalette.motionFill,
                      ScratchPalette.logicFill,
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                      color: ScratchPalette.motionFill.withValues(alpha: 0.25),
                      blurRadius: 18,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: Wrap(
                  spacing: 20,
                  runSpacing: 16,
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 640),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: ScratchPalette.darkPillScrim,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              'REAL LEAN $leanVersion KERNEL · ZERO SORRY',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.5,
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                          const Text(
                            'Snap blocks. Prove real theorems.',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 26,
                              fontWeight: FontWeight.w900,
                              height: 1.15,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Explore ${packs.length} Lean 4 games across $total interactive puzzle levels — from Peano arithmetic and Set Theory to Linear Algebra and ε-N Real Analysis.',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 14,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: ScratchPalette.darkPillScrim,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.32),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '$solved / $total',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 26,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          const Text(
                            'Theorems Proved',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 8),
                          SizedBox(
                            width: 170,
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(99),
                              child: LinearProgressIndicator(
                                value: pct,
                                minHeight: 8,
                                backgroundColor: Colors.white24,
                                valueColor: const AlwaysStoppedAnimation(
                                  Color(0xFFFFD84D),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              // Overflow-safe Header & Sandbox Switch Bar
              Wrap(
                spacing: 12,
                runSpacing: 8,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  const Text(
                    'Choose a Game World',
                    style: TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                      color: ScratchPalette.inkDark,
                    ),
                  ),
                  Tooltip(
                    message:
                        'Unlock every world and level immediately without completing prerequisites',
                    child: Semantics(
                      toggled: vm.sandboxMode,
                      label: 'Sandbox Unlock All mode',
                      child: Wrap(
                        spacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          const Text(
                            'Sandbox (Unlock All)',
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
              const SizedBox(height: 12),

              // Responsive Pack Grid
              LayoutBuilder(
                builder: (context, constraints) {
                  final crossAxisCount = constraints.maxWidth >= 960
                      ? 3
                      : (constraints.maxWidth >= 600 ? 2 : 1);
                  return Wrap(
                    spacing: 16,
                    runSpacing: 16,
                    children: [
                      for (final pack in packs)
                        SizedBox(
                          width: (constraints.maxWidth -
                                  16 * (crossAxisCount - 1)) /
                              crossAxisCount,
                          child: _GamePackCard(
                            pack: pack,
                            solved: vm.solvedInPack(pack),
                            onOpen: () => vm.openPack(pack.id),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _GamePackCard extends StatelessWidget {
  const _GamePackCard({
    required this.pack,
    required this.solved,
    required this.onOpen,
  });

  final GamePack pack;
  final int solved;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final accent = ScratchPalette.accentForPack(pack.id);
    final accentInk = ScratchPalette.accentInkForPack(pack.id);
    final iconData = ScratchPalette.packIconData(pack.id);
    final total = pack.totalLevels;
    final pct = total == 0 ? 0.0 : (solved / total).clamp(0.0, 1.0);

    return Tooltip(
      message: 'Open ${pack.title} world map ($solved of $total proved)',
      child: Semantics(
        container: true,
        button: true,
        label: '${pack.title}, $solved of $total levels proved',
        child: Card(
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onOpen,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(height: 7, color: accent),
                Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: accent.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Center(
                              child: Icon(
                                iconData,
                                size: 24,
                                color: accentInk,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  pack.title,
                                  style: const TextStyle(
                                    fontSize: 16.5,
                                    fontWeight: FontWeight.w800,
                                    color: ScratchPalette.inkDark,
                                  ),
                                ),
                                Text(
                                  '${pack.worlds.length} worlds · $total levels',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w800,
                                    color: accentInk,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(
                        pack.subtitle,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13.2,
                          color: ScratchPalette.inkMuted,
                          height: 1.4,
                        ),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(99),
                              child: LinearProgressIndicator(
                                value: pct,
                                minHeight: 7,
                                backgroundColor: const Color(0xFFE2E8F0),
                                valueColor: AlwaysStoppedAnimation(accent),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Text(
                            '$solved/$total',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: ScratchPalette.inkDark,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Align(
                        alignment: Alignment.centerRight,
                        child: FilledButton.tonalIcon(
                          style: FilledButton.styleFrom(
                            backgroundColor: accent.withValues(alpha: 0.14),
                            foregroundColor: accentInk,
                          ),
                          onPressed: onOpen,
                          icon: const Icon(Icons.explore_rounded, size: 18),
                          label: Text(
                            solved > 0
                                ? 'Continue World Map'
                                : 'Open World Map',
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
