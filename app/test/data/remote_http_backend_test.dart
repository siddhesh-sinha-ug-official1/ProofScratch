import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:proofscratch_app/data/services/proof_backend.dart';
import 'package:proofscratch_app/data/services/remote_http_backend.dart';
import 'package:proofscratch_app/domain/models/backend_config.dart';
import 'package:proofscratch_app/domain/models/step_node.dart';

class _AbortAwareClient extends http.BaseClient {
  _AbortAwareClient(this._handler);

  final Future<http.Response> Function(
    http.BaseRequest req,
    Future<void>? abortTrigger,
  ) _handler;
  bool closed = false;
  int requestCount = 0;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    requestCount++;
    final trigger = request is http.Abortable ? request.abortTrigger : null;
    final res = await _handler(request, trigger);
    return http.StreamedResponse(
      Stream<List<int>>.value(res.bodyBytes),
      res.statusCode,
      headers: res.headers,
      request: request,
    );
  }

  @override
  void close() {
    closed = true;
    super.close();
  }
}

void main() {
  group('RemoteHttpBackend URL scheme & host policy', () {
    test('defaults loopback/LAN to http:// and public domains to https://', () {
      expect(
        RemoteHttpBackend.normalizeBaseUrl(''),
        'http://127.0.0.1:4317',
      );
      expect(
        RemoteHttpBackend.normalizeBaseUrl('127.0.0.2:4317'),
        'http://127.0.0.2:4317',
      );
      expect(
        RemoteHttpBackend.normalizeBaseUrl('192.168.1.42:4317/'),
        'http://192.168.1.42:4317',
      );
      expect(
        RemoteHttpBackend.normalizeBaseUrl('10.0.0.5:4317'),
        'http://10.0.0.5:4317',
      );
      expect(
        RemoteHttpBackend.normalizeBaseUrl('169.254.1.2:4317'),
        'http://169.254.1.2:4317',
      );
      expect(
        RemoteHttpBackend.normalizeBaseUrl('localhost:4317///'),
        'http://localhost:4317',
      );
      expect(
        RemoteHttpBackend.normalizeBaseUrl('[::1]:4317'),
        'http://[::1]:4317',
      );
      expect(
        RemoteHttpBackend.normalizeBaseUrl('[0:0:0:0:0:0:0:1]:4317'),
        'http://[0:0:0:0:0:0:0:1]:4317',
      );
      expect(
        RemoteHttpBackend.normalizeBaseUrl('[fd12:3456::1]:4317'),
        'http://[fd12:3456::1]:4317',
      );
      expect(
        RemoteHttpBackend.normalizeBaseUrl('[fe80::1]:4317'),
        'http://[fe80::1]:4317',
      );
      expect(
        RemoteHttpBackend.normalizeBaseUrl('proofscratch.example.org/'),
        'https://proofscratch.example.org',
      );
      expect(
        RemoteHttpBackend.normalizeBaseUrl('https://proofscratch.fly.dev///'),
        'https://proofscratch.fly.dev',
      );
    });

    test(
        'rejects bare colon schemes, invalid IPv4 octets, public http://, and non-http schemes',
        () {
      for (final bad in const [
        'http://example.com',
        'http://8.8.8.8:4317',
        'http://[2001:db8::1]:4317',
        'ftp://127.0.0.1:4317',
        'javascript:alert(1)',
        'javascript:80',
        'file:443',
        'http:4317',
        'https:443',
        'http://10.999.0.1:4317',
        'http://192.168.1.256:4317',
        '256.0.0.1:4317',
        '127.0.0.01:4317',
        'https://user:pass@example.com',
        'http://127.0.0.1:4317?foo=1',
      ]) {
        expect(
          () => RemoteHttpBackend.normalizeBaseUrl(bad),
          throwsFormatException,
          reason: bad,
        );
      }
    });

    test('LeanSetupConfig.isLocalhostRemote parses URI host accurately', () {
      LeanSetupConfig cfg(String url) => LeanSetupConfig(
            mode: BackendMode.remote,
            elanHome: '',
            toolchainName: '',
            leanProjectDir: '',
            remoteUrl: url,
          );

      expect(cfg('http://127.0.0.1:4317').isLocalhostRemote, isTrue);
      expect(cfg('http://127.0.0.2:4317').isLocalhostRemote, isTrue);
      expect(cfg('http://localhost:4317').isLocalhostRemote, isTrue);
      expect(cfg('http://[::1]:4317').isLocalhostRemote, isTrue);
      expect(cfg('http://[0:0:0:0:0:0:0:1]:4317').isLocalhostRemote, isTrue);

      expect(cfg('https://localhost.evil.com').isLocalhostRemote, isFalse);
      expect(cfg('https://evil.com/localhost').isLocalhostRemote, isFalse);
      expect(cfg('http://192.168.1.42:4317').isLocalhostRemote, isFalse);
    });
  });

  group('RemoteHttpBackend UTF-8, retry, AbortableRequest & dispose handling',
      () {
    test('decodes UTF-8 Lean math symbols even without charset header',
        () async {
      final payloadBytes = utf8.encode(
        jsonEncode(<String, dynamic>{
          'ok': true,
          'packId': 'real_analysis',
          'worldId': 'limits',
          'levelId': 1,
          'initial': <String, dynamic>{
            'objects': <dynamic>[],
            'assumptions': <dynamic>[],
            'goals': <String>['∀ (ε : ℝ), ε > 0 → ∃ N : ℕ, Aᶜ ∩ B = ∅'],
          },
          'branches': <String, dynamic>{},
          'stepSnapshots': <String, dynamic>{},
          'goals': <String>['∀ (ε : ℝ), ε > 0 → ∃ N : ℕ, Aᶜ ∩ B = ∅'],
          'errors': <dynamic>[],
          'sorryCount': 0,
          'kernelVerified': false,
          'leanSolved': false,
          'solved': false,
          'leanTheoremHeader': 'theorem L1 (ε : ℝ) : True := by',
          'leanProofLines': <String>[],
        }),
      );

      final client = MockClient((req) async {
        // Deliberately omit `; charset=utf-8` so resp.body would have used latin1!
        return http.Response.bytes(
          payloadBytes,
          200,
          headers: const {'content-type': 'application/json'},
        );
      });

      final backend = RemoteHttpBackend(
        baseUrl: 'http://127.0.0.1:4317',
        client: client,
      );
      addTearDown(backend.dispose);

      final res = await backend.evalTree(
        packId: 'real_analysis',
        worldId: 'limits',
        levelId: 1,
        steps: const [],
      );
      expect(res.goals.single, '∀ (ε : ℝ), ε > 0 → ∃ N : ℕ, Aᶜ ∩ B = ∅');
      expect(res.leanTheoremHeader, contains('ε : ℝ'));
    });

    test('retries checkHealth across multi-step cold-start 503s then succeeds',
        () async {
      var attempts = 0;
      final client = MockClient((req) async {
        attempts++;
        if (attempts <= 2) {
          return http.Response('<html>503 Booting</html>', 503);
        }
        return http.Response(
          jsonEncode({
            'ok': true,
            'pool': {'leanVersion': '4.33.1', 'poolSize': 1},
          }),
          200,
        );
      });

      final backend = RemoteHttpBackend(
        baseUrl: 'http://127.0.0.1:4317',
        client: client,
        healthRetryDelays: const [
          Duration(milliseconds: 1),
          Duration(milliseconds: 1),
          Duration(milliseconds: 1),
        ],
      );
      addTearDown(backend.dispose);

      final health = await backend.checkHealth();
      expect(health.ok, isTrue);
      expect(health.leanVersion, '4.33.1');
      expect(attempts, 3);
    });

    test('aborts checkHealth retry loop immediately on dispose()', () async {
      var attempts = 0;
      final client = MockClient((req) async {
        attempts++;
        return http.Response('<html>503 Booting</html>', 503);
      });

      final backend = RemoteHttpBackend(
        baseUrl: 'http://127.0.0.1:4317',
        client: client,
        healthRetryDelays: const [
          Duration(seconds: 5),
          Duration(seconds: 5),
        ],
      );

      final sw = Stopwatch()..start();
      final healthFuture = backend.checkHealth();
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await backend.dispose();
      final health = await healthFuture;
      sw.stop();

      expect(health.ok, isFalse);
      expect(attempts, 1);
      expect(sw.elapsedMilliseconds, lessThan(500));
    });

    test('does NOT retry checkHealth on 4xx or CORS/aborted ClientException',
        () async {
      var attempts = 0;
      final client403 = MockClient((req) async {
        attempts++;
        return http.Response('{"ok":false,"error":"Forbidden"}', 403);
      });

      final backend403 = RemoteHttpBackend(
        baseUrl: 'http://127.0.0.1:4317',
        client: client403,
      );
      addTearDown(backend403.dispose);

      final health403 = await backend403.checkHealth();
      expect(health403.ok, isFalse);
      expect(attempts, 1);

      var corsAttempts = 0;
      final corsClient = MockClient((req) async {
        corsAttempts++;
        throw http.ClientException('CORS request blocked', req.url);
      });
      final corsBackend = RemoteHttpBackend(
        baseUrl: 'http://127.0.0.1:4317',
        client: corsClient,
        healthRetryDelays: const [Duration(seconds: 5)],
      );
      addTearDown(corsBackend.dispose);

      final healthCors = await corsBackend.checkHealth();
      expect(healthCors.ok, isFalse);
      expect(corsAttempts, 1);
    });

    test(
        'aborts superseded evalTree via AbortableRequest without closing shared client',
        () async {
      var firstAborted = false;
      var callIndex = 0;
      final firstGate = Completer<http.Response>();

      final sharedClient = _AbortAwareClient((req, abortTrigger) async {
        final idx = ++callIndex;
        if (idx == 1 && req.url.path == '/api/eval') {
          if (abortTrigger != null) {
            unawaited(
              abortTrigger.then((_) {
                firstAborted = true;
                if (!firstGate.isCompleted) {
                  firstGate.completeError(
                    http.RequestAbortedException(req.url),
                  );
                }
              }),
            );
          }
          return firstGate.future;
        }
        return http.Response(
          jsonEncode(<String, dynamic>{
            'ok': true,
            'packId': 'nng4',
            'worldId': 'tutorial',
            'levelId': 2,
            'initial': <String, dynamic>{
              'objects': <dynamic>[],
              'assumptions': <dynamic>[],
              'goals': <dynamic>[],
            },
            'branches': <String, dynamic>{},
            'stepSnapshots': <String, dynamic>{},
            'goals': <dynamic>[],
            'errors': <dynamic>[],
            'sorryCount': 0,
            'kernelVerified': true,
            'leanSolved': true,
            'solved': true,
            'leanTheoremHeader': 'theorem L2 : True := by',
            'leanProofLines': <String>['  trivial'],
          }),
          200,
        );
      });

      final backend = RemoteHttpBackend(
        baseUrl: 'http://127.0.0.1:4317',
        client: sharedClient,
      );
      addTearDown(backend.dispose);

      final firstCall = backend.evalTree(
        packId: 'nng4',
        worldId: 'tutorial',
        levelId: 1,
        steps: const [StepNode(uid: 's_1', kind: 'rfl')],
      );
      final firstExpect =
          expectLater(firstCall, throwsA(isA<SupersededEvalException>()));
      await Future<void>.delayed(Duration.zero);

      final secondCall = backend.evalTree(
        packId: 'nng4',
        worldId: 'tutorial',
        levelId: 2,
        steps: const [StepNode(uid: 's_2', kind: 'trivial')],
      );

      await firstExpect;
      expect(firstAborted, isTrue);
      expect(sharedClient.closed, isFalse);

      final secondRes = await secondCall;
      expect(secondRes.levelId, 2);
      expect(secondRes.solved, isTrue);
      expect(sharedClient.requestCount, 2);
    });

    test(
        'surfaces clean error on non-JSON 502, malformed JSON schema, and ok:false',
        () async {
      final client = MockClient((req) async {
        if (req.url.path == '/api/packs') {
          return http.Response('<html>Bad Gateway</html>', 502);
        }
        return http.Response(
          jsonEncode({'ok': false, 'error': 'Invalid steps payload'}),
          200,
        );
      });

      final backend = RemoteHttpBackend(
        baseUrl: 'http://127.0.0.1:4317',
        client: client,
      );
      addTearDown(backend.dispose);

      await expectLater(
        backend.fetchPacks(),
        throwsA(
          isA<Exception>().having(
            (e) => e.toString(),
            'message',
            contains('HTTP 502'),
          ),
        ),
      );

      await expectLater(
        backend.evalTree(
          packId: 'nng4',
          worldId: 'tutorial',
          levelId: 1,
          steps: const [],
        ),
        throwsA(
          isA<Exception>().having(
            (e) => e.toString(),
            'message',
            contains('Invalid steps payload'),
          ),
        ),
      );

      final badSchemaBackend = RemoteHttpBackend(
        baseUrl: 'http://127.0.0.1:4317',
        client: MockClient(
          (_) async => http.Response(
            jsonEncode({'ok': true, 'levelId': 'not_an_int'}),
            200,
          ),
        ),
      );
      addTearDown(badSchemaBackend.dispose);

      await expectLater(
        badSchemaBackend.evalTree(
          packId: 'nng4',
          worldId: 'tutorial',
          levelId: 1,
          steps: const [],
        ),
        throwsFormatException,
      );
    });
  });
}
