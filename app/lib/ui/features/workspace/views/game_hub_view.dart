import 'dart:async';

import 'package:material_ui/material_ui.dart';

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

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 22),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1120),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Editorial Studio Header directly on warm paper
              Wrap(
                spacing: 20,
                runSpacing: 14,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.end,
                children: [
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 620),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Semantics(
                          header: true,
                          child: const Text(
                            'Courses',
                            style: TextStyle(
                              fontSize: 26,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.4,
                              color: ScratchPalette.inkDark,
                              height: 1.15,
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'Build proofs by snapping blocks. Every step is verified by Lean 4.',
                          style: TextStyle(
                            fontSize: 14,
                            color: ScratchPalette.inkMuted,
                            height: 1.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Wrap(
                    spacing: 18,
                    runSpacing: 10,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '$solved / $total proved',
                            style: mathMonoBoldStyle.copyWith(
                              fontSize: 12.5,
                              color: ScratchPalette.inkDark,
                            ),
                          ),
                          const SizedBox(height: 5),
                          SizedBox(
                            width: 116,
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(99),
                              child: LinearProgressIndicator(
                                value: pct,
                                minHeight: 5,
                                backgroundColor: ScratchPalette.surfaceMuted,
                                valueColor: const AlwaysStoppedAnimation(
                                  ScratchPalette.brandInk,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      Tooltip(
                        message:
                            'Unlock every world and level without completing prerequisites',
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
              const SizedBox(height: 18),
              const Divider(),
              const SizedBox(height: 20),

              if (packs.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 40),
                  child: Center(
                    child: Text(
                      'No courses available.',
                      style: TextStyle(color: ScratchPalette.inkMuted),
                    ),
                  ),
                )
              else
                LayoutBuilder(
                  builder: (context, constraints) {
                    final isWide = constraints.maxWidth >= 860;
                    if (!isWide) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (var i = 0; i < packs.length; i++) ...[
                            if (i > 0) const SizedBox(height: 12),
                            _CourseCard(
                              pack: packs[i],
                              solved: vm.solvedInPack(packs[i]),
                              featured: false,
                              onOpen: () => vm.openPack(packs[i].id),
                            ),
                          ],
                        ],
                      );
                    }

                    // Wide editorial layout: when count is odd (e.g. 5 courses),
                    // showcase the flagship first course full-width above a
                    // balanced 2-column grid with equal-height rows.
                    final hasFeatured = packs.length.isOdd;
                    final gridPacks = hasFeatured ? packs.sublist(1) : packs;

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (hasFeatured) ...[
                          _CourseCard(
                            pack: packs.first,
                            solved: vm.solvedInPack(packs.first),
                            featured: true,
                            onOpen: () => vm.openPack(packs.first.id),
                          ),
                          if (gridPacks.isNotEmpty) const SizedBox(height: 14),
                        ],
                        for (var i = 0; i < gridPacks.length; i += 2) ...[
                          if (i > 0) const SizedBox(height: 14),
                          IntrinsicHeight(
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Expanded(
                                  child: _CourseCard(
                                    pack: gridPacks[i],
                                    solved: vm.solvedInPack(gridPacks[i]),
                                    featured: false,
                                    onOpen: () => vm.openPack(gridPacks[i].id),
                                  ),
                                ),
                                const SizedBox(width: 14),
                                if (i + 1 < gridPacks.length)
                                  Expanded(
                                    child: _CourseCard(
                                      pack: gridPacks[i + 1],
                                      solved: vm.solvedInPack(gridPacks[i + 1]),
                                      featured: false,
                                      onOpen: () =>
                                          vm.openPack(gridPacks[i + 1].id),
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
            ],
          ),
        ),
      ),
    );
  }
}

class _CourseCard extends StatelessWidget {
  const _CourseCard({
    required this.pack,
    required this.solved,
    required this.featured,
    required this.onOpen,
  });

  final GamePack pack;
  final int solved;
  final bool featured;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final accent = ScratchPalette.accentForPack(pack.id);
    final accentInk = ScratchPalette.accentInkForPack(pack.id);
    final symbol = ScratchPalette.symbolForPack(pack.id);
    final total = pack.totalLevels;
    final pct = total == 0 ? 0.0 : (solved / total).clamp(0.0, 1.0);
    final emblemSize = featured ? 56.0 : 48.0;
    final emblemFontSize =
        symbol.length > 2 ? (featured ? 15.5 : 13.5) : (featured ? 26.0 : 22.0);

    return Semantics(
      container: true,
      button: true,
      label: '${pack.title}, $solved of $total levels proved',
      child: Material(
        color: ScratchPalette.panelBg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: ScratchPalette.borderLight),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onOpen,
          hoverColor: ScratchPalette.surfaceMuted.withValues(alpha: 0.65),
          child: Padding(
            padding: EdgeInsets.all(featured ? 20 : 18),
            child: featured
                ? _buildFeaturedBody(
                    accent: accent,
                    accentInk: accentInk,
                    symbol: symbol,
                    total: total,
                    pct: pct,
                    emblemSize: emblemSize,
                    emblemFontSize: emblemFontSize,
                  )
                : _buildGridBody(
                    accent: accent,
                    accentInk: accentInk,
                    symbol: symbol,
                    total: total,
                    pct: pct,
                    emblemSize: emblemSize,
                    emblemFontSize: emblemFontSize,
                  ),
          ),
        ),
      ),
    );
  }

  Widget _buildEmblem({
    required Color accent,
    required Color accentInk,
    required String symbol,
    required double size,
    required double fontSize,
  }) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: accent,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: accentInk, width: 1.5),
      ),
      child: Center(
        child: Text(
          symbol,
          style: TextStyle(
            fontFamily: 'DejaVuSans',
            fontFamilyFallback: const ['DejaVuSansMono'],
            fontSize: fontSize,
            fontWeight: FontWeight.w700,
            color: Colors.white,
            height: 1.0,
          ),
        ),
      ),
    );
  }

  Widget _buildFeaturedBody({
    required Color accent,
    required Color accentInk,
    required String symbol,
    required int total,
    required double pct,
    required double emblemSize,
    required double emblemFontSize,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        _buildEmblem(
          accent: accent,
          accentInk: accentInk,
          symbol: symbol,
          size: emblemSize,
          fontSize: emblemFontSize,
        ),
        const SizedBox(width: 18),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Row(
                children: [
                  Flexible(
                    child: Text(
                      pack.title,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.2,
                        color: ScratchPalette.inkDark,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    '${pack.worlds.length} worlds · $total levels',
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: ScratchPalette.inkSubtle,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 5),
              Text(
                pack.subtitle,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 13.5,
                  color: ScratchPalette.inkMuted,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 24),
        SizedBox(
          width: 136,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                '$solved/$total',
                style: mathMonoBoldStyle.copyWith(
                  fontSize: 12.5,
                  color: ScratchPalette.inkDark,
                ),
              ),
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(99),
                child: LinearProgressIndicator(
                  value: pct,
                  minHeight: 5,
                  backgroundColor: ScratchPalette.surfaceMuted,
                  valueColor: AlwaysStoppedAnimation(accent),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 14),
        const Icon(
          Icons.arrow_forward_rounded,
          size: 18,
          color: ScratchPalette.inkMuted,
        ),
      ],
    );
  }

  Widget _buildGridBody({
    required Color accent,
    required Color accentInk,
    required String symbol,
    required int total,
    required double pct,
    required double emblemSize,
    required double emblemFontSize,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildEmblem(
                  accent: accent,
                  accentInk: accentInk,
                  symbol: symbol,
                  size: emblemSize,
                  fontSize: emblemFontSize,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        pack.title,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.15,
                          color: ScratchPalette.inkDark,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${pack.worlds.length} worlds · $total levels',
                        style: const TextStyle(
                          fontSize: 12.2,
                          fontWeight: FontWeight.w600,
                          color: ScratchPalette.inkSubtle,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                const Padding(
                  padding: EdgeInsets.only(top: 3),
                  child: Icon(
                    Icons.arrow_forward_rounded,
                    size: 18,
                    color: ScratchPalette.inkMuted,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              pack.subtitle,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 13.2,
                color: ScratchPalette.inkMuted,
                height: 1.4,
              ),
            ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.only(top: 14),
          child: Row(
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(99),
                  child: LinearProgressIndicator(
                    value: pct,
                    minHeight: 5,
                    backgroundColor: ScratchPalette.surfaceMuted,
                    valueColor: AlwaysStoppedAnimation(accent),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Text(
                '$solved/$total',
                style: mathMonoBoldStyle.copyWith(
                  fontSize: 12,
                  color: ScratchPalette.inkMuted,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
