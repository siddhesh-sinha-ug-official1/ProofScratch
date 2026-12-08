import 'dart:async';
import 'dart:ui' show AppExitResponse;

import 'package:material_ui/material_ui.dart';

import 'core/app_config.dart';
import 'ui/core/theme.dart';
import 'ui/features/workspace/view_models/proof_app_view_model.dart';
import 'ui/features/workspace/views/dialogs.dart';
import 'ui/features/workspace/views/game_hub_view.dart';
import 'ui/features/workspace/views/level_studio_view.dart';
import 'ui/features/workspace/views/setup_screen.dart';
import 'ui/features/workspace/views/world_map_view.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ProofScratchApp());
}

class ProofScratchApp extends StatefulWidget {
  const ProofScratchApp({super.key, this.viewModel});

  final ProofAppViewModel? viewModel;

  @override
  State<ProofScratchApp> createState() => _ProofScratchAppState();
}

class _ProofScratchAppState extends State<ProofScratchApp> {
  late final ProofAppViewModel _vm;
  late final bool _ownsVm;
  AppLifecycleListener? _lifecycleListener;

  @override
  void initState() {
    super.initState();
    _ownsVm = widget.viewModel == null;
    _vm = widget.viewModel ?? ProofAppViewModel();
    if (_ownsVm) {
      unawaited(_vm.initialize());
      _lifecycleListener = AppLifecycleListener(
        onExitRequested: () async {
          await _vm.disposeAsync();
          return AppExitResponse.exit;
        },
      );
    }
  }

  @override
  void dispose() {
    _lifecycleListener?.dispose();
    if (_ownsVm) _vm.dispose();
    super.dispose();
  }

  void _openCredits(BuildContext context) {
    unawaited(
      showCreditsDialog(
        context,
        packCount: _vm.packs.length,
        worldCount: _vm.totalWorlds,
        levelCount: _vm.totalLevels,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '$kAppName — Lean 4 Block Prover',
      debugShowCheckedModeBanner: false,
      theme: buildProofScratchTheme(),
      home: Builder(
        builder: (context) {
          final isNarrow = MediaQuery.sizeOf(context).width < 520;
          return Scaffold(
            appBar: AppBar(
              titleSpacing: 14,
              title: ValueListenableBuilder<AppChromeState>(
                valueListenable: _vm.chromeListenable,
                builder: (context, chrome, _) => InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: chrome.hasPacks ? _vm.openHub : null,
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.extension_rounded, size: 22),
                      SizedBox(width: 7),
                      Flexible(
                        child: Text(
                          kAppName,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontWeight: FontWeight.w900,
                            letterSpacing: -0.3,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                // Live Lean Engine Badge (scoped to chromeListenable — skips block-edit rebuilds)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: ValueListenableBuilder<AppChromeState>(
                    valueListenable: _vm.chromeListenable,
                    builder: (context, chrome, _) => Semantics(
                      button: true,
                      label: 'Lean 4 connection status: ${chrome.badgeLabel}',
                      child: InkWell(
                        borderRadius: BorderRadius.circular(999),
                        onTap: _vm.openSetup,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: ScratchPalette.darkPillScrim,
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.35),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 8,
                                height: 8,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: chrome.healthOk
                                      ? const Color(0xFF4ADE80)
                                      : const Color(0xFFFBBF24),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                isNarrow
                                    ? (chrome.healthOk ? 'Lean 4' : 'Setup')
                                    : chrome.badgeLabel,
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                if (!isNarrow) ...[
                  const SizedBox(width: 4),
                  IconButton(
                    tooltip: 'Notation & Shortcuts Guide',
                    icon: const Icon(Icons.help_outline_rounded),
                    onPressed: () => unawaited(showQuickHelpDialog(context)),
                  ),
                  IconButton(
                    tooltip: 'Report Bug',
                    icon: const Icon(Icons.bug_report_outlined),
                    onPressed: () =>
                        unawaited(showBugReportDialog(context, _vm)),
                  ),
                  IconButton(
                    tooltip: 'Credits & License',
                    icon: const Icon(Icons.info_outline_rounded),
                    onPressed: () => _openCredits(context),
                  ),
                ],
                PopupMenuButton<String>(
                  tooltip: 'More',
                  onSelected: (val) {
                    switch (val) {
                      case 'setup':
                        _vm.openSetup();
                      case 'help':
                        unawaited(showQuickHelpDialog(context));
                      case 'bug':
                        unawaited(showBugReportDialog(context, _vm));
                      case 'credits':
                        _openCredits(context);
                      case 'reset':
                        unawaited(showResetProgressDialog(context, _vm));
                    }
                  },
                  itemBuilder: (_) => [
                    const PopupMenuItem(
                      value: 'setup',
                      child: Text('Lean 4 Connection Setup'),
                    ),
                    if (isNarrow) ...const [
                      PopupMenuItem(
                        value: 'help',
                        child: Text('Notation & Shortcuts Guide'),
                      ),
                      PopupMenuItem(
                        value: 'bug',
                        child: Text('Report a Bug'),
                      ),
                      PopupMenuItem(
                        value: 'credits',
                        child: Text('Credits & License'),
                      ),
                    ],
                    const PopupMenuItem(
                      value: 'reset',
                      child: Text('Reset Solved Progress'),
                    ),
                  ],
                ),
                const SizedBox(width: 4),
              ],
            ),
            body: Column(
              children: [
                ValueListenableBuilder<String?>(
                  valueListenable: _vm.storageWarningListenable,
                  builder: (context, warning, _) {
                    if (warning == null) return const SizedBox.shrink();
                    return MaterialBanner(
                      backgroundColor: ScratchPalette.warnBg,
                      leading: const Icon(
                        Icons.warning_amber_rounded,
                        color: ScratchPalette.warnInk,
                      ),
                      content: Text(
                        warning,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: ScratchPalette.warnInk,
                        ),
                      ),
                      actions: [
                        TextButton(
                          onPressed: _vm.dismissStorageWarning,
                          child: const Text('Dismiss'),
                        ),
                      ],
                    );
                  },
                ),
                Expanded(
                  child: ValueListenableBuilder<AppScreen>(
                    valueListenable: _vm.screenListenable,
                    builder: (context, screen, _) => switch (screen) {
                      AppScreen.loading => const Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              CircularProgressIndicator(),
                              SizedBox(height: 14),
                              Text(
                                'Starting Lean 4 kernel...',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: ScratchPalette.inkMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                      AppScreen.setup => ListenableBuilder(
                          listenable: _vm,
                          builder: (_, __) => SetupScreen(vm: _vm),
                        ),
                      AppScreen.hub => ListenableBuilder(
                          listenable: _vm,
                          builder: (_, __) => GameHubView(vm: _vm),
                        ),
                      AppScreen.map => ListenableBuilder(
                          listenable: _vm,
                          builder: (_, __) => WorldMapView(vm: _vm),
                        ),
                      AppScreen.level => ListenableBuilder(
                          listenable: _vm,
                          builder: (_, __) => LevelStudioView(vm: _vm),
                        ),
                    },
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
