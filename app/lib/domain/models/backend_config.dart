import '../../core/app_config.dart';

enum BackendMode { local, remote }

/// Normalizes user-friendly toolchain input (`leanprover/lean4:v4.33.1`) into
/// elan's directory naming convention (`leanprover--lean4---v4.33.1`).
String normalizeToolchainDirName(String raw) {
  final t = raw.trim();
  if (t.isEmpty) return '';
  if (t.contains('/') || t.contains(':')) {
    return t.replaceAll('/', '--').replaceAll(':', '---');
  }
  return t;
}

/// Converts elan's directory name (`leanprover--lean4---v4.33.1`) into
/// human-readable toolchain syntax (`leanprover/lean4:v4.33.1`).
String friendlyToolchainName(String raw) =>
    raw.trim().replaceAll('---', ':').replaceAll('--', '/');

class LeanSetupConfig {
  const LeanSetupConfig({
    required this.mode,
    required this.elanHome,
    required this.toolchainName,
    required this.leanProjectDir,
    required this.remoteUrl,
    this.manualRemoteOverride = false,
  });

  final BackendMode mode;
  final String elanHome;
  final String toolchainName;
  final String leanProjectDir;
  final String remoteUrl;
  final bool manualRemoteOverride;

  bool get isLocalhostRemote {
    final lower = remoteUrl.trim().toLowerCase();
    return lower.contains('127.0.0.1') || lower.contains('localhost');
  }

  LeanSetupConfig copyWith({
    BackendMode? mode,
    String? elanHome,
    String? toolchainName,
    String? leanProjectDir,
    String? remoteUrl,
    bool? manualRemoteOverride,
  }) =>
      LeanSetupConfig(
        mode: mode ?? this.mode,
        elanHome: elanHome ?? this.elanHome,
        toolchainName: toolchainName ?? this.toolchainName,
        leanProjectDir: leanProjectDir ?? this.leanProjectDir,
        remoteUrl: remoteUrl ?? this.remoteUrl,
        manualRemoteOverride: manualRemoteOverride ?? this.manualRemoteOverride,
      );

  Map<String, dynamic> toJson() => {
        'mode': mode.name,
        'elanHome': elanHome,
        'toolchainName': toolchainName,
        'leanProjectDir': leanProjectDir,
        'remoteUrl': remoteUrl,
        'manualRemoteOverride': manualRemoteOverride,
      };

  factory LeanSetupConfig.fromJson(Map<String, dynamic> json) =>
      LeanSetupConfig(
        mode: json['mode'] == 'remote' ? BackendMode.remote : BackendMode.local,
        elanHome: (json['elanHome'] ?? '').toString(),
        toolchainName:
            (json['toolchainName'] ?? kDefaultToolchainDir).toString(),
        leanProjectDir: (json['leanProjectDir'] ?? '').toString(),
        remoteUrl: (json['remoteUrl'] ?? 'http://127.0.0.1:4317').toString(),
        manualRemoteOverride: json['manualRemoteOverride'] == true,
      );
}

class DetectedLeanEnv {
  const DetectedLeanEnv({
    required this.supportsLocal,
    required this.detectedElanHomes,
    required this.detectedToolchains,
    required this.detectedProjectDir,
    required this.engineBuilt,
    required this.summary,
    this.hasBundledSysroot = false,
  });

  final bool supportsLocal;
  final List<String> detectedElanHomes;
  final List<String> detectedToolchains;
  final String detectedProjectDir;
  final bool engineBuilt;
  final String summary;
  final bool hasBundledSysroot;
}

class BackendHealth {
  const BackendHealth({
    required this.ok,
    required this.leanVersion,
    required this.detail,
  });

  final bool ok;
  final String leanVersion;
  final String detail;
}
