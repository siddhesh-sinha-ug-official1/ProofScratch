import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:proofscratch_app/data/services/remote_http_backend.dart';
import 'package:proofscratch_app/domain/models/step_node.dart';

class _TrackingClient extends http.BaseClient {
  _TrackingClient(this._handler);

  final Future<http.Response> Function(http.Request req) _handler;
  bool closed = false;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final req = request as http.Request;
    final res = await _handler(req);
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
  group('RemoteHttpBackend URL scheme policy', () {
    test('defaults loopback/LAN to http:// and public domains to https://', () {
      expect(
        RemoteHttpBackend.normalizeBaseUrl(''),
        'http://127.0.0.1:4317',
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
        RemoteHttpBackend.normalizeBaseUrl('localhost:4317///'),
        'http://localhost:4317',
      );
      expect(
        RemoteHttpBackend.normalizeBaseUrl('[::1]:4317'),
        'http://[::1]:4317',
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
        'rejects explicit cleartext http:// on public domains and non-http schemes',
        () {
      expect(
        () => RemoteHttpBackend.normalizeBaseUrl('http://example.com'),
        throwsFormatException,
      );
      expect(
        () => RemoteHttpBackend.normalizeBaseUrl('http://8.8.8.8:4317'),
        throwsFormatException,
      );
      expect(
        () => RemoteHttpBackend.normalizeBaseUrl('ftp://127.0.0.1:4317'),
        throwsFormatException,
      );
      expect(
        () => RemoteHttpBackend.normalizeBaseUrl('javascript:alert(1)'),
        throwsFormatException,
      );
      expect(
        () =>
            RemoteHttpBackend.normalizeBaseUrl('https://user:pass@example.com'),
        throwsFormatException,
      );
      expect(
        () => RemoteHttpBackend.normalizeBaseUrl('http://127.0.0.1:4317?foo=1'),
        throwsFormatException,
      );
    });
  });

  group('RemoteHttpBackend retry, single-flight cancellation & error handling',
      () {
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

    test('does NOT retry checkHealth on 4xx client errors', () async {
      var attempts = 0;
      final client = MockClient((req) async {
        attempts++;
        return http.Response('{"ok":false,"error":"Forbidden"}', 403);
      });

      final backend = RemoteHttpBackend(
        baseUrl: 'http://127.0.0.1:4317',
        client: client,
      );
      addTearDown(backend.dispose);

      final health = await backend.checkHealth();
      expect(health.ok, isFalse);
      expect(attempts, 1);
    });

    test('cancels previous per-eval client on superseded evalTree call',
        () async {
      final created = <_TrackingClient>[];
      final firstGate = Completer<http.Response>();

      final backend = RemoteHttpBackend(
        baseUrl: 'http://127.0.0.1:4317',
        evalClientFactory: () {
          final index = created.length;
          final c = _TrackingClient((req) async {
            if (index == 0) {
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
          created.add(c);
          return c;
        },
      );
      addTearDown(backend.dispose);

      final firstCall = backend.evalTree(
        packId: 'nng4',
        worldId: 'tutorial',
        levelId: 1,
        steps: const [StepNode(uid: 's_1', kind: 'rfl')],
      );
      await Future<void>.delayed(Duration.zero);

      final secondCall = backend.evalTree(
        packId: 'nng4',
        worldId: 'tutorial',
        levelId: 2,
        steps: const [StepNode(uid: 's_2', kind: 'trivial')],
      );

      expect(created.length, 2);
      expect(created[0].closed, isTrue);

      final secondRes = await secondCall;
      expect(secondRes.levelId, 2);
      expect(secondRes.solved, isTrue);

      // Complete first gate cleanly so no dangling completer remains
      firstGate.complete(http.Response('{"ok":false,"error":"aborted"}', 503));
      await expectLater(firstCall, throwsA(isA<Exception>()));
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

      // Strict typed JSON rejection on malformed EvalResponse payload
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
