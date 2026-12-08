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

/// Parses a strict dotted-quad IPv4 literal (each octet 0..255, no leading zeros).
List<int>? parseStrictIpv4(String host) {
  final parts = host.split('.');
  if (parts.length != 4) return null;
  final octets = <int>[];
  for (final part in parts) {
    if (part.isEmpty || part.length > 3) return null;
    if (part.length > 1 && part.startsWith('0')) return null;
    final val = int.tryParse(part);
    if (val == null || val < 0 || val > 255) return null;
    octets.add(val);
  }
  return octets;
}

/// Returns `true` if [rawHost] is a loopback host (`localhost`, `*.localhost`,
/// `127.0.0.0/8`, `::1`, expanded IPv6 loopback, or IPv4-mapped loopback).
bool isLoopbackHost(String rawHost) {
  var host = rawHost.trim().toLowerCase();
  if (host.startsWith('[') && host.endsWith(']') && host.length > 2) {
    host = host.substring(1, host.length - 1);
  }
  final zoneIdx = host.indexOf('%');
  if (zoneIdx >= 0) host = host.substring(0, zoneIdx);
  if (host.isEmpty) return false;

  if (host == 'localhost' || host.endsWith('.localhost')) return true;

  final v4 = parseStrictIpv4(host);
  if (v4 != null) return v4[0] == 127;

  if (host.contains(':')) {
    try {
      final bytes = Uri.parseIPv6Address(host);
      var allZeroPrefix = true;
      for (var i = 0; i < 15; i++) {
        if (bytes[i] != 0) {
          allZeroPrefix = false;
          break;
        }
      }
      if (allZeroPrefix && bytes[15] == 1) return true;
      var isV4Mapped = true;
      for (var i = 0; i < 10; i++) {
        if (bytes[i] != 0) {
          isV4Mapped = false;
          break;
        }
      }
      if (isV4Mapped && bytes[10] == 0xff && bytes[11] == 0xff) {
        return bytes[12] == 127;
      }
    } on FormatException {
      return false;
    }
  }
  return false;
}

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
    final raw = remoteUrl.trim();
    if (raw.isEmpty) return false;
    final candidate = raw.contains('://') ? raw : 'http://$raw';
    final uri = Uri.tryParse(candidate);
    if (uri == null || uri.host.isEmpty) return false;
    return isLoopbackHost(uri.host);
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
