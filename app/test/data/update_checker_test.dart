import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:proofscratch_app/data/services/update_checker.dart';

void main() {
  group('UpdateChecker.isNewerVersion', () {
    test('compares standard SemVer strings accurately', () {
      expect(UpdateChecker.isNewerVersion('1.3.0', '1.2.0'), isTrue);
      expect(UpdateChecker.isNewerVersion('v2.0.0', '1.9.9'), isTrue);
      expect(UpdateChecker.isNewerVersion('1.2.1', '1.2.0'), isTrue);
      expect(UpdateChecker.isNewerVersion('1.2.0', '1.2.0'), isFalse);
      expect(UpdateChecker.isNewerVersion('1.1.9', '1.2.0'), isFalse);
      expect(UpdateChecker.isNewerVersion('1.2.0', '1.2.0-beta.1'), isTrue);
      expect(UpdateChecker.isNewerVersion('1.2.0-beta.1', '1.2.0'), isFalse);
      expect(UpdateChecker.isNewerVersion('invalid', '1.2.0'), isFalse);
    });
  });

  group('UpdateChecker.checkForUpdates', () {
    test('detects newer release and prefers Windows .exe installer asset',
        () async {
      final client = MockClient((req) async {
        final payload = jsonEncode({
          'tag_name': 'v1.3.0',
          'html_url':
              'https://github.com/siddhesh-sinha-ug-official1/ProofScratch/releases/tag/v1.3.0',
          'body': 'Added new NNG4 bonus worlds.',
          'assets': [
            {
              'name': 'proofscratch-windows-x64.zip',
              'browser_download_url':
                  'https://example.com/proofscratch-windows-x64.zip',
            },
            {
              'name': 'proofscratch-windows-x64-setup.exe',
              'browser_download_url':
                  'https://example.com/proofscratch-windows-x64-setup.exe',
            },
            {
              'name': 'proofscratch-linux-x64.tar.gz',
              'browser_download_url':
                  'https://example.com/proofscratch-linux-x64.tar.gz',
            },
          ],
        });
        return http.Response.bytes(utf8.encode(payload), 200);
      });

      final res = await UpdateChecker.checkForUpdates(
        currentVersion: '1.2.0',
        client: client,
      );
      expect(res.status, UpdateStatus.updateAvailable);
      expect(res.hasUpdate, isTrue);
      expect(res.latestVersion, '1.3.0');
      expect(
        res.windowsInstallerUrl,
        'https://example.com/proofscratch-windows-x64-setup.exe',
      );
      expect(
        res.linuxArchiveUrl,
        'https://example.com/proofscratch-linux-x64.tar.gz',
      );
      expect(res.releaseNotes, contains('Added new NNG4 bonus worlds'));
    });

    test('reports upToDate when versions match', () async {
      final client = MockClient((_) async {
        return http.Response(
          jsonEncode({
            'tag_name': 'v1.2.0',
            'html_url': 'https://example.com/releases/v1.2.0',
            'assets': const <Object>[],
          }),
          200,
        );
      });
      final res = await UpdateChecker.checkForUpdates(
        currentVersion: '1.2.0',
        client: client,
      );
      expect(res.status, UpdateStatus.upToDate);
      expect(res.hasUpdate, isFalse);
    });

    test('handles 404 (no published release yet) and network errors', () async {
      final notFoundClient = MockClient((_) async => http.Response('{}', 404));
      final r404 = await UpdateChecker.checkForUpdates(
        currentVersion: '1.2.0',
        client: notFoundClient,
      );
      expect(r404.status, UpdateStatus.noReleases);

      final failClient =
          MockClient((_) async => throw http.ClientException('offline'));
      final rErr = await UpdateChecker.checkForUpdates(
        currentVersion: '1.2.0',
        client: failClient,
      );
      expect(rErr.status, UpdateStatus.error);
      expect(rErr.errorMessage, contains('Could not reach GitHub Releases'));
    });
  });
}
