import 'dart:async';
import 'dart:ui' show AppExitResponse;

import 'package:flutter/foundation.dart'
    show LicenseEntryWithLineBreaks, LicenseRegistry;
import 'package:flutter/services.dart' show AssetBundle, rootBundle;
import 'package:material_ui/material_ui.dart';

import 'core/app_config.dart';
import 'ui/core/theme.dart';
import 'ui/features/workspace/view_models/proof_app_view_model.dart';
import 'ui/features/workspace/views/dialogs.dart';
import 'ui/features/workspace/views/game_hub_view.dart';
import 'ui/features/workspace/views/level_studio_view.dart';
import 'ui/features/workspace/views/setup_screen.dart';
import 'ui/features/workspace/views/world_map_view.dart';

bool _bundledLicensesRegistered = false;

void registerBundledLicenses({AssetBundle? bundle}) {
  if (_bundledLicensesRegistered) return;
  _bundledLicensesRegistered = true;
  final effectiveBundle = bundle ?? rootBundle;
  LicenseRegistry.addLicense(() async* {
    final text = await effectiveBundle.loadString(
      'assets/fonts/DEJAVU_LICENSE.txt',
    );
    yield LicenseEntryWithLineBreaks(const <String>['dejavu_fonts'], text);
  });
}

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  registerBundledLicenses();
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
          await _vm.shutdownBackends();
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
      title: kAppName,
      debugShowCheckedModeBanner: false,
      theme: buildProofScratchTheme(),
      home: Builder(
        builder: (context) {
          final isNarrow = MediaQuery.sizeOf(context).width < 520;
          return Scaffold(
            appBar: AppBar(
              toolbarHeight: 54,
              titleSpacing: 14,
              title: ValueListenableBuilder<AppChromeState>(
                valueListenable: _vm.chromeListenable,
                builder: (context, chrome, _) => Tooltip(
                  message: chrome.hasPacks ? 'Return to All Games' : kAppName,
                  child: Semantics(
                    button: chrome.hasPacks,
                    label: '$kAppName, return to All Games',
                    child: InkWell(
                      borderRadius: BorderRadius.circular(8),
                      onTap: chrome.hasPacks ? _vm.openHub : null,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 4,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 30,
                              height: 30,
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.18),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.35),
                                ),
                              ),
                              child: const Icon(
                                Icons.extension_rounded,
                                size: 18,
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(width: 9),
                            const Flexible(
                              child: Text(
                                kAppName,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: -0.3,
                                  color: Colors.white,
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
              actions: [
                // Live Lean connection pill (scoped to chromeListenable)
                Center(
                  child: ValueListenableBuilder<AppChromeState>(
                    valueListenable: _vm.chromeListenable,
                    builder: (context, chrome, _) => Tooltip(
                      message: 'Lean 4 Connection Setup',
                      child: Semantics(
                        button: true,
                        label: 'Lean 4 connection status: ${chrome.badgeLabel}',
                        child: Material(
                          color: ScratchPalette.darkPillScrim,
                          borderRadius: BorderRadius.circular(999),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(999),
                            onTap: _vm.openSetup,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.32),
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
                                      fontWeight: FontWeight.w700,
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
                  ),
                ),
                const SizedBox(width: 4),
                IconButton(
                  tooltip: 'Guide',
                  icon: const Icon(Icons.help_outline_rounded, size: 21),
                  onPressed: () => unawaited(showQuickHelpDialog(context)),
                ),
                PopupMenuButton<String>(
                  tooltip: 'More',
                  icon: const Icon(Icons.more_vert_rounded, size: 21),
                  onSelected: (val) {
                    switch (val) {
                      case 'setup':
                        _vm.openSetup();
                      case 'updates':
                        unawaited(showUpdateDialog(context));
                      case 'bug':
                        unawaited(showBugReportDialog(context, _vm));
                      case 'credits':
                        _openCredits(context);
                      case 'reset':
                        unawaited(showResetProgressDialog(context, _vm));
                    }
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(
                      value: 'setup',
                      child: Text('Connection Setup'),
                    ),
                    PopupMenuItem(
                      value: 'updates',
                      child: Text('Check for Updates'),
                    ),
                    PopupMenuItem(
                      value: 'bug',
                      child: Text('Report a Bug'),
                    ),
                    PopupMenuItem(
                      value: 'credits',
                      child: Text('Credits & License'),
                    ),
                    PopupMenuDivider(),
                    PopupMenuItem(
                      value: 'reset',
                      child: Text('Reset Solved Progress'),
                    ),
                  ],
                ),
                const SizedBox(width: 6),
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
                          fontWeight: FontWeight.w600,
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
                                'Starting Lean 4...',
                                style: TextStyle(
                                  fontWeight: FontWeight.w600,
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
