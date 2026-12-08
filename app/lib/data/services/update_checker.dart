import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../core/app_config.dart';

enum UpdateStatus { upToDate, updateAvailable, noReleases, error }

class UpdateCheckResult {
  const UpdateCheckResult({
    required this.status,
    required this.currentVersion,
    this.latestVersion,
    this.releaseUrl,
    this.windowsInstallerUrl,
    this.linuxArchiveUrl,
    this.releaseNotes,
    this.errorMessage,
  });

  final UpdateStatus status;
  final String currentVersion;
  final String? latestVersion;
  final String? releaseUrl;
  final String? windowsInstallerUrl;
  final String? linuxArchiveUrl;
  final String? releaseNotes;
  final String? errorMessage;

  bool get hasUpdate => status == UpdateStatus.updateAvailable;
}

/// Checks GitHub Releases on explicit user request (never runs automatically
/// in the background so ProofScratch stays offline-first).
class UpdateChecker {
  const UpdateChecker._();

  /// Returns `true` if [latest] is strictly newer than [current] under SemVer.
  static bool isNewerVersion(String latest, String current) {
    final a = _parseVersion(latest);
    final b = _parseVersion(current);
    if (a == null || b == null) return false;
    for (var i = 0; i < 3; i++) {
      if (a.core[i] != b.core[i]) return a.core[i] > b.core[i];
    }
    // Stable release beats prerelease of the same core version.
    if (a.prerelease.isEmpty && b.prerelease.isNotEmpty) return true;
    if (a.prerelease.isNotEmpty && b.prerelease.isEmpty) return false;
    return a.prerelease.compareTo(b.prerelease) > 0;
  }

  static ({List<int> core, String prerelease})? _parseVersion(String raw) {
    var s = raw.trim();
    if (s.startsWith('v') || s.startsWith('V')) {
      s = s.substring(1);
    }
    final plusIdx = s.indexOf('+');
    if (plusIdx >= 0) s = s.substring(0, plusIdx);

    var prerelease = '';
    final dashIdx = s.indexOf('-');
    if (dashIdx >= 0) {
      prerelease = s.substring(dashIdx + 1);
      s = s.substring(0, dashIdx);
    }

    final parts = s.split('.');
    if (parts.isEmpty || parts.length > 3) return null;
    final nums = <int>[0, 0, 0];
    for (var i = 0; i < parts.length; i++) {
      final parsed = int.tryParse(parts[i]);
      if (parsed == null || parsed < 0) return null;
      nums[i] = parsed;
    }
    return (core: nums, prerelease: prerelease);
  }

  static Future<UpdateCheckResult> checkForUpdates({
    String currentVersion = kAppVersion,
    Uri? endpoint,
    http.Client? client,
    Duration timeout = const Duration(seconds: 8),
  }) async {
    final ownsClient = client == null;
    final httpClient = client ?? http.Client();
    final target = endpoint ?? Uri.parse(kLatestReleaseApiUrl);

    try {
      final resp = await httpClient.get(
        target,
        headers: const {
          'Accept': 'application/vnd.github+json',
          'User-Agent': '$kAppName/$kAppVersion',
        },
      ).timeout(timeout);

      if (resp.statusCode == 404) {
        return UpdateCheckResult(
          status: UpdateStatus.noReleases,
          currentVersion: currentVersion,
          releaseUrl: kReleasesUrl,
        );
      }
      if (resp.statusCode == 403 || resp.statusCode == 429) {
        return UpdateCheckResult(
          status: UpdateStatus.error,
          currentVersion: currentVersion,
          releaseUrl: kReleasesUrl,
          errorMessage:
              'GitHub API rate limit reached. Open the Releases page directly to check for new versions.',
        );
      }
      if (resp.statusCode < 200 || resp.statusCode >= 300) {
        return UpdateCheckResult(
          status: UpdateStatus.error,
          currentVersion: currentVersion,
          releaseUrl: kReleasesUrl,
          errorMessage: 'Update check returned HTTP ${resp.statusCode}.',
        );
      }

      final decoded = jsonDecode(utf8.decode(resp.bodyBytes));
      if (decoded is! Map<String, dynamic>) {
        return UpdateCheckResult(
          status: UpdateStatus.error,
          currentVersion: currentVersion,
          releaseUrl: kReleasesUrl,
          errorMessage: 'Unexpected release metadata format.',
        );
      }

      final tagRaw = (decoded['tag_name'] as String? ?? '').trim();
      if (tagRaw.isEmpty) {
        return UpdateCheckResult(
          status: UpdateStatus.noReleases,
          currentVersion: currentVersion,
          releaseUrl: kReleasesUrl,
        );
      }
      final latestVersion = tagRaw.startsWith('v') || tagRaw.startsWith('V')
          ? tagRaw.substring(1)
          : tagRaw;
      final releaseUrl =
          (decoded['html_url'] as String? ?? '').trim().isNotEmpty
              ? (decoded['html_url'] as String).trim()
              : kLatestReleaseUrl;

      String? winSetupUrl;
      String? winZipUrl;
      String? linuxUrl;
      final assets = decoded['assets'];
      if (assets is List) {
        for (final item in assets) {
          if (item is! Map) continue;
          final name = (item['name'] as String? ?? '').toLowerCase();
          final dl = (item['browser_download_url'] as String? ?? '').trim();
          if (dl.isEmpty) continue;
          if (name.endsWith('setup.exe') || name.endsWith('.exe')) {
            winSetupUrl = dl;
          } else if (name.contains('windows') && name.endsWith('.zip')) {
            winZipUrl ??= dl;
          } else if (name.contains('linux') && name.endsWith('.tar.gz')) {
            linuxUrl ??= dl;
          }
        }
      }

      final notesRaw = (decoded['body'] as String? ?? '').trim();
      final notes = notesRaw.length > 600
          ? '${notesRaw.substring(0, 600).trimRight()}...'
          : notesRaw;

      final newer = isNewerVersion(latestVersion, currentVersion);
      return UpdateCheckResult(
        status: newer ? UpdateStatus.updateAvailable : UpdateStatus.upToDate,
        currentVersion: currentVersion,
        latestVersion: latestVersion,
        releaseUrl: releaseUrl,
        windowsInstallerUrl: winSetupUrl ?? winZipUrl,
        linuxArchiveUrl: linuxUrl,
        releaseNotes: notes.isEmpty ? null : notes,
      );
    } on TimeoutException {
      return UpdateCheckResult(
        status: UpdateStatus.error,
        currentVersion: currentVersion,
        releaseUrl: kReleasesUrl,
        errorMessage: 'Timed out while checking GitHub Releases.',
      );
    } catch (e) {
      return UpdateCheckResult(
        status: UpdateStatus.error,
        currentVersion: currentVersion,
        releaseUrl: kReleasesUrl,
        errorMessage:
            'Could not reach GitHub Releases (${formatUserError(e)}).',
      );
    } finally {
      if (ownsClient) httpClient.close();
    }
  }
}
