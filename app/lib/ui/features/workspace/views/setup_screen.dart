import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/app_config.dart';
import '../../../../domain/models/backend_config.dart';
import '../../../core/theme.dart';
import '../view_models/proof_app_view_model.dart';

class SetupScreen extends StatefulWidget {
  const SetupScreen({super.key, required this.vm});

  final ProofAppViewModel vm;

  @override
  State<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends State<SetupScreen> {
  late BackendMode _mode;
  late LeanSetupConfig _lastSyncedConfig;
  late final TextEditingController _elanCtrl;
  late final TextEditingController _toolchainCtrl;
  late final TextEditingController _projectCtrl;
  late final TextEditingController _remoteCtrl;
  final ScrollController _logScrollCtrl = ScrollController();
  bool _connecting = false;
  int _lastLogCount = 0;

  bool get _isMobile =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  @override
  void initState() {
    super.initState();
    final cfg = widget.vm.config;
    _lastSyncedConfig = cfg;
    _mode = cfg.mode;
    _elanCtrl = TextEditingController(text: cfg.elanHome);
    _toolchainCtrl = TextEditingController(
      text: friendlyToolchainName(cfg.toolchainName),
    );
    _projectCtrl = TextEditingController(text: cfg.leanProjectDir);
    _remoteCtrl = TextEditingController(text: cfg.remoteUrl);
    widget.vm.addListener(_onVmChanged);
  }

  @override
  void didUpdateWidget(covariant SetupScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.vm != widget.vm) {
      oldWidget.vm.removeListener(_onVmChanged);
      widget.vm.addListener(_onVmChanged);
    }
    _syncFromConfigIfExternalChange();
  }

  void _onVmChanged() {
    _syncFromConfigIfExternalChange();
  }

  void _syncFromConfigIfExternalChange() {
    final cfg = widget.vm.config;
    if (cfg.mode == _lastSyncedConfig.mode &&
        cfg.elanHome == _lastSyncedConfig.elanHome &&
        cfg.toolchainName == _lastSyncedConfig.toolchainName &&
        cfg.leanProjectDir == _lastSyncedConfig.leanProjectDir &&
        cfg.remoteUrl == _lastSyncedConfig.remoteUrl) {
      return;
    }
    _lastSyncedConfig = cfg;
    void applySync() {
      _mode = cfg.mode;
      _elanCtrl.text = cfg.elanHome;
      _toolchainCtrl.text = friendlyToolchainName(cfg.toolchainName);
      _projectCtrl.text = cfg.leanProjectDir;
      _remoteCtrl.text = cfg.remoteUrl;
    }

    if (mounted) {
      setState(applySync);
    } else {
      applySync();
    }
  }

  @override
  void dispose() {
    widget.vm.removeListener(_onVmChanged);
    _elanCtrl.dispose();
    _toolchainCtrl.dispose();
    _projectCtrl.dispose();
    _remoteCtrl.dispose();
    _logScrollCtrl.dispose();
    super.dispose();
  }

  LeanSetupConfig _draftConfig() {
    final remoteText = _remoteCtrl.text.trim();
    final sameAsOrigin = kIsWeb &&
        Uri.base.scheme.startsWith('http') &&
        Uri.base.origin == remoteText;
    return LeanSetupConfig(
      mode: _mode,
      elanHome: _elanCtrl.text.trim(),
      toolchainName: normalizeToolchainDirName(_toolchainCtrl.text),
      leanProjectDir: _projectCtrl.text.trim(),
      remoteUrl: remoteText,
      manualRemoteOverride: kIsWeb && !sameAsOrigin && remoteText.isNotEmpty,
    );
  }

  Future<void> _rescan({bool preserveTypedOverrides = false}) async {
    await widget.vm.refreshEnvironmentDetection(
      overrideElanHome: preserveTypedOverrides ? _elanCtrl.text.trim() : null,
      overrideProjectDir:
          preserveTypedOverrides ? _projectCtrl.text.trim() : null,
    );
    if (!mounted) return;
    final det = widget.vm.detectedEnv;
    setState(() {
      if (det.detectedElanHomes.isNotEmpty) {
        _elanCtrl.text = det.detectedElanHomes.first;
      }
      if (det.detectedToolchains.isNotEmpty) {
        _toolchainCtrl.text =
            friendlyToolchainName(det.detectedToolchains.first);
      }
      if (det.detectedProjectDir.isNotEmpty) {
        _projectCtrl.text = det.detectedProjectDir;
      }
    });
  }

  Future<void> _buildAndConnect() async {
    final ok = await widget.vm.buildLocalEngine(_draftConfig());
    if (!mounted) return;
    if (ok) {
      await _connect();
    }
  }

  Future<void> _connect() async {
    setState(() => _connecting = true);
    final nextCfg = _draftConfig();
    _lastSyncedConfig = nextCfg;
    await widget.vm.applyConfigAndConnect(nextCfg);
    if (mounted) setState(() => _connecting = false);
  }

  void _scrollLogsToBottomIfNeeded(int count) {
    if (count == _lastLogCount) return;
    _lastLogCount = count;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_logScrollCtrl.hasClients) {
        _logScrollCtrl.jumpTo(_logScrollCtrl.position.maxScrollExtent);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final vm = widget.vm;
    final det = vm.detectedEnv;
    final health = vm.health;
    final screenWidth = MediaQuery.sizeOf(context).width;
    final isCompact = screenWidth < 460;
    _scrollLogsToBottomIfNeeded(vm.buildLogs.length);

    final isConnecting = !health.ok && health.leanVersion == 'connecting';
    final bannerBg = health.ok
        ? ScratchPalette.successBg
        : (isConnecting ? ScratchPalette.warnBg : ScratchPalette.errorBg);
    final bannerBorder = health.ok
        ? ScratchPalette.successBorder
        : (isConnecting
            ? ScratchPalette.warnBorder
            : ScratchPalette.errorBorder);
    final bannerInk = health.ok
        ? ScratchPalette.successInk
        : (isConnecting ? ScratchPalette.warnInk : ScratchPalette.errorInk);
    final versionTag = health.ok ? health.leanVersion : kLeanExpectedVersion;

    return Center(
      child: SingleChildScrollView(
        padding: EdgeInsets.all(isCompact ? 12 : 20),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: Card(
            child: Padding(
              padding: EdgeInsets.all(isCompact ? 14 : 22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(
                    spacing: 12,
                    runSpacing: 10,
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 46,
                            height: 46,
                            decoration: BoxDecoration(
                              color: ScratchPalette.motionFill,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: const Center(
                              child: Icon(
                                Icons.extension_rounded,
                                size: 26,
                                color: Colors.white,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Connect Lean 4 Engine',
                                  style: TextStyle(
                                    fontSize: 21,
                                    fontWeight: FontWeight.w800,
                                    color: ScratchPalette.inkDark,
                                  ),
                                ),
                                Text(
                                  'Real Lean $versionTag kernel verification — zero sorry.',
                                  style: const TextStyle(
                                    fontSize: 13,
                                    color: ScratchPalette.inkMuted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      if (vm.packsResponse != null)
                        TextButton.icon(
                          onPressed: vm.openHub,
                          icon: const Icon(Icons.arrow_back, size: 18),
                          label: const Text('Back to Games'),
                        ),
                    ],
                  ),
                  const SizedBox(height: 18),

                  // Status Banner
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: bannerBg,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: bannerBorder),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          health.ok
                              ? Icons.verified_rounded
                              : (isConnecting
                                  ? Icons.info_outline_rounded
                                  : Icons.error_outline_rounded),
                          color: bannerInk,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                health.ok
                                    ? 'Connected · Lean ${health.leanVersion}'
                                    : 'Engine Status: ${health.leanVersion}',
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  color: bannerInk,
                                ),
                              ),
                              const SizedBox(height: 2),
                              SelectableText(
                                health.detail,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: bannerInk,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Always display platform environment summary
                  Text(
                    det.summary,
                    style: const TextStyle(
                      fontSize: 13,
                      color: ScratchPalette.inkMuted,
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Mode Selector (compact labels ensure zero overflow at 360px)
                  SegmentedButton<BackendMode>(
                    showSelectedIcon: !isCompact,
                    segments: [
                      ButtonSegment<BackendMode>(
                        value: BackendMode.local,
                        enabled: det.supportsLocal,
                        icon: isCompact
                            ? null
                            : const Icon(Icons.computer_rounded),
                        label: Text(
                          isCompact ? 'Local Lean 4' : 'Local Lean 4 (Desktop)',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      ButtonSegment<BackendMode>(
                        value: BackendMode.remote,
                        icon:
                            isCompact ? null : const Icon(Icons.cloud_outlined),
                        label: Text(
                          isCompact ? 'Remote / LAN' : 'Remote / LAN Server',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                    selected: {_mode},
                    onSelectionChanged: (sel) {
                      setState(() => _mode = sel.first);
                    },
                  ),
                  const SizedBox(height: 16),

                  if (_mode == BackendMode.local && det.supportsLocal) ...[
                    Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'Local Lean 4 Paths',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 14,
                            ),
                          ),
                        ),
                        OutlinedButton.icon(
                          onPressed: () => unawaited(_rescan()),
                          icon: const Icon(Icons.refresh, size: 16),
                          label: const Text('Auto-Detect'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      '1. ELAN_HOME (Lean 4 installation directory)',
                      style:
                          TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: _elanCtrl,
                      decoration: const InputDecoration(
                        hintText: r'e.g. %USERPROFILE%\.elan or ~/.elan',
                      ),
                      onSubmitted: (_) => unawaited(
                        _rescan(preserveTypedOverrides: true),
                      ),
                    ),
                    if (det.detectedElanHomes.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final home in det.detectedElanHomes)
                            ActionChip(
                              avatar:
                                  const Icon(Icons.folder_outlined, size: 16),
                              label: Text(home),
                              onPressed: () {
                                setState(() => _elanCtrl.text = home);
                                unawaited(
                                  widget.vm.refreshEnvironmentDetection(
                                    overrideElanHome: home,
                                    overrideProjectDir:
                                        _projectCtrl.text.trim(),
                                  ),
                                );
                              },
                            ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 14),
                    const Text(
                      '2. Lean 4 Toolchain',
                      style:
                          TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: _toolchainCtrl,
                      decoration: InputDecoration(
                        hintText: friendlyToolchainName(kDefaultToolchainDir),
                      ),
                    ),
                    if (det.detectedToolchains.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final tc in det.detectedToolchains)
                            ChoiceChip(
                              label: Text(friendlyToolchainName(tc)),
                              selected: normalizeToolchainDirName(
                                    _toolchainCtrl.text,
                                  ) ==
                                  tc,
                              onSelected: (_) => setState(
                                () => _toolchainCtrl.text =
                                    friendlyToolchainName(tc),
                              ),
                            ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 14),
                    const Text(
                      '3. ProofScratch Lean Engine Directory (contains lakefile.toml)',
                      style:
                          TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: _projectCtrl,
                      decoration: const InputDecoration(
                        hintText: 'Path to ProofScratch/lean',
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Icon(
                          det.engineBuilt
                              ? Icons.check_circle
                              : Icons.build_circle_outlined,
                          size: 18,
                          color: det.engineBuilt
                              ? ScratchPalette.finishFill
                              : ScratchPalette.orangeFill,
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            det.engineBuilt
                                ? 'proofscratch-engine binary is compiled and ready.'
                                : 'Not built yet — click Build Lean Engine (~20s).',
                            style: const TextStyle(fontSize: 13),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: OutlinedButton.icon(
                        onPressed: vm.isBuilding
                            ? null
                            : () => unawaited(_buildAndConnect()),
                        icon: vm.isBuilding
                            ? const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.build_rounded, size: 16),
                        label: Text(
                          vm.isBuilding ? 'Building...' : 'Build Lean Engine',
                        ),
                      ),
                    ),
                    if (vm.buildLogs.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Container(
                        height: 140,
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: const Color(0xFF0F172A),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: ListView.builder(
                          controller: _logScrollCtrl,
                          itemCount: vm.buildLogs.length,
                          itemBuilder: (_, i) => Text(
                            vm.buildLogs[i],
                            style: mathMonoStyle.copyWith(
                              fontSize: 11.5,
                              color: const Color(0xFFE2E8F0),
                            ),
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 14),
                    ExpansionTile(
                      tilePadding: EdgeInsets.zero,
                      title: const Text(
                        'Need to install Lean 4 first? (3-step guide)',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      children: [
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF8FAFC),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: ScratchPalette.borderLight,
                            ),
                          ),
                          child: SelectableText(
                            '1. Install elan (Lean version manager) from:\n'
                            '   https://github.com/leanprover/elan/releases\n\n'
                            '2. Open a new terminal and install Lean $kLeanExpectedVersion (zero Mathlib download):\n'
                            '   elan toolchain install ${friendlyToolchainName(kDefaultToolchainDir)}\n\n'
                            '3. Click "Auto-Detect" and "Build Lean Engine" above.',
                            style: mathMonoStyle.copyWith(
                              fontSize: 12,
                              color: ScratchPalette.inkDark,
                              height: 1.45,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ] else ...[
                    const Text(
                      'ProofScratch Server URL (Wi-Fi LAN IP, Localhost, or HTTPS Cloud)',
                      style:
                          TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: _remoteCtrl,
                      decoration: InputDecoration(
                        hintText: _isMobile
                            ? 'e.g. http://192.168.1.42:4317'
                            : 'http://127.0.0.1:4317',
                      ),
                      onSubmitted: (_) => unawaited(_connect()),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        if (!_isMobile)
                          ActionChip(
                            label: const Text('Localhost (127.0.0.1:4317)'),
                            onPressed: () => setState(
                              () => _remoteCtrl.text = 'http://127.0.0.1:4317',
                            ),
                          ),
                        if (kIsWeb &&
                            Uri.base.scheme.startsWith('http') &&
                            Uri.base.host.isNotEmpty)
                          ActionChip(
                            label: Text('Same Origin (${Uri.base.origin})'),
                            onPressed: () => setState(
                              () => _remoteCtrl.text = Uri.base.origin,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      r'Tip: Hosting on one computer for a classroom or study group? Run `.\start.ps1 -Lan` (Windows) or `./start.sh --lan` (macOS/Linux) to print your local Wi-Fi URL automatically.',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: ScratchPalette.inkMuted,
                      ),
                    ),
                  ],

                  const SizedBox(height: 22),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: ScratchPalette.finishFill,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      textStyle: const TextStyle(
                        fontFamily: 'DejaVuSans',
                        fontFamilyFallback: ['DejaVuSansMono'],
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    onPressed: _connecting ? null : () => unawaited(_connect()),
                    icon: _connecting
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.play_arrow_rounded),
                    label: Text(
                      _connecting
                          ? 'Connecting to Lean 4...'
                          : 'Test Connection & Launch $kAppName',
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
