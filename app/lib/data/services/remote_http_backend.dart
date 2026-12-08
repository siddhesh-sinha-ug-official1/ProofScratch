import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../domain/models/backend_config.dart';
import '../../domain/models/game_models.dart';
import '../../domain/models/step_node.dart';
import 'proof_backend.dart';

class RemoteHttpBackend implements ProofBackend {
  RemoteHttpBackend({
    required String baseUrl,
    http.Client? client,
    http.Client Function()? evalClientFactory,
    List<Duration>? healthRetryDelays,
  })  : _baseUrl = normalizeBaseUrl(baseUrl),
        _client = client ?? http.Client(),
        _ownsClient = client == null,
        _evalClientFactory = evalClientFactory,
        _healthRetryDelays = healthRetryDelays ?? _defaultHealthRetryDelays;

  static const List<Duration> _defaultHealthRetryDelays = <Duration>[
    Duration(milliseconds: 800),
    Duration(milliseconds: 1500),
    Duration(milliseconds: 2500),
  ];

  final String _baseUrl;
  final http.Client _client;
  final bool _ownsClient;
  final http.Client Function()? _evalClientFactory;
  final List<Duration> _healthRetryDelays;
  http.Client? _activeEvalClient;

  static final RegExp _rfc1918Re = RegExp(
    r'^(?:10\.\d{1,3}\.\d{1,3}\.\d{1,3}|192\.168\.\d{1,3}\.\d{1,3}|172\.(?:1[6-9]|2\d|3[0-1])\.\d{1,3}\.\d{1,3})$',
  );

  static bool isLoopbackOrLanHost(String host) {
    final lower = host.toLowerCase();
    if (lower == 'localhost' ||
        lower == '127.0.0.1' ||
        lower == '::1' ||
        lower == '10.0.2.2' ||
        lower.endsWith('.local')) {
      return true;
    }
    return _rfc1918Re.hasMatch(lower);
  }

  /// Normalizes and validates a remote ProofScratch server URL:
  /// - Empty input defaults to `http://127.0.0.1:4317`.
  /// - Scheme-less loopback/LAN hosts default to `http://`; public domains default to `https://`.
  /// - Non-`http`/`https` schemes and explicit cleartext `http://` on public non-LAN domains throw [FormatException].
  static String normalizeBaseUrl(String raw) {
    var trimmed = raw.trim();
    if (trimmed.isEmpty) return 'http://127.0.0.1:4317';

    final hadExplicitScheme = trimmed.contains('://');
    if (!hadExplicitScheme) {
      final authority = trimmed.split('/').first;
      final String hostPart;
      if (authority.startsWith('[')) {
        final closeBracket = authority.indexOf(']');
        hostPart = closeBracket > 1 ? authority.substring(1, closeBracket) : '';
      } else {
        hostPart = authority.split(':').first;
      }
      final scheme = isLoopbackOrLanHost(hostPart) ? 'http' : 'https';
      trimmed = '$scheme://$trimmed';
    }

    final parsed = Uri.tryParse(trimmed);
    if (parsed == null || parsed.host.isEmpty) {
      throw FormatException('Invalid server URL: "$raw"');
    }
    if (parsed.userInfo.isNotEmpty || parsed.hasQuery || parsed.hasFragment) {
      throw FormatException(
        'Server URL must not include credentials, query strings, or fragments: "$raw"',
      );
    }
    final scheme = parsed.scheme.toLowerCase();
    if (scheme != 'http' && scheme != 'https') {
      throw FormatException(
          'Unsupported URL scheme "$scheme" (use http or https).');
    }
    if (hadExplicitScheme &&
        scheme == 'http' &&
        !isLoopbackOrLanHost(parsed.host)) {
      throw FormatException(
        'Public server "${parsed.host}" must use https:// (http:// is allowed only for localhost and LAN IPs).',
      );
    }

    while (trimmed.endsWith('/')) {
      trimmed = trimmed.substring(0, trimmed.length - 1);
    }
    return trimmed;
  }

  Uri _uri(String path) => Uri.parse('$_baseUrl$path');

  Map<String, dynamic> _decodeJsonObject(http.Response resp) {
    try {
      final decoded = jsonDecode(resp.body);
      if (decoded is Map<String, dynamic>) return decoded;
      throw FormatException('Expected JSON object, got ${decoded.runtimeType}');
    } catch (_) {
      final snippet = resp.body.trim();
      final preview =
          snippet.length > 100 ? '${snippet.substring(0, 100)}...' : snippet;
      throw Exception(
        'Server returned HTTP ${resp.statusCode} (non-JSON response${preview.isNotEmpty ? ': $preview' : ''}).',
      );
    }
  }

  @override
  Future<BackendHealth> checkHealth() async {
    Object? lastErr;
    final totalAttempts = _healthRetryDelays.length + 1;
    for (var attempt = 0; attempt < totalAttempts; attempt++) {
      try {
        final resp = await _client.get(
          _uri('/api/health'),
          headers: const {'Accept': 'application/json'},
        ).timeout(const Duration(seconds: 8));
        final retryableStatus = resp.statusCode == 502 ||
            resp.statusCode == 503 ||
            resp.statusCode == 504;
        if (retryableStatus && attempt < _healthRetryDelays.length) {
          lastErr = 'HTTP ${resp.statusCode}';
          await Future<void>.delayed(_healthRetryDelays[attempt]);
          continue;
        }
        final body = _decodeJsonObject(resp);
        final poolRaw = body['pool'];
        final pool = poolRaw is Map<String, dynamic> ? poolRaw : null;
        final ok = resp.statusCode == 200 && body['ok'] == true;
        final leanVersion = (pool?['leanVersion'] ?? 'unknown').toString();
        final workers = (pool?['poolSize'] ?? 1).toString();

        return BackendHealth(
          ok: ok,
          leanVersion: leanVersion,
          detail: ok
              ? 'Connected to $_baseUrl ($workers Lean worker${workers == '1' ? '' : 's'})'
              : (body['error'] ??
                      (body['warming'] == true
                          ? 'Server is warming up Lean 4...'
                          : 'Server reported unhealthy (HTTP ${resp.statusCode})'))
                  .toString(),
        );
      } on http.ClientException catch (e) {
        lastErr = e;
      } on TimeoutException catch (e) {
        lastErr = e;
      } catch (e) {
        // Non-transient error (e.g., bad JSON / unexpected error) -> fail fast
        return BackendHealth(
          ok: false,
          leanVersion: 'offline',
          detail: 'Health check failed for $_baseUrl: $e',
        );
      }
      if (attempt < _healthRetryDelays.length) {
        await Future<void>.delayed(_healthRetryDelays[attempt]);
      }
    }
    return BackendHealth(
      ok: false,
      leanVersion: 'offline',
      detail:
          'Could not reach $_baseUrl. Make sure the server is running (start.ps1 / start.sh) or enter your host\'s LAN URL. ($lastErr)',
    );
  }

  @override
  Future<PacksResponse> fetchPacks() async {
    final resp = await _client.get(
      _uri('/api/packs'),
      headers: const {'Accept': 'application/json'},
    ).timeout(const Duration(seconds: 20));
    final body = _decodeJsonObject(resp);
    if (resp.statusCode != 200 || body['ok'] == false) {
      throw Exception(
        (body['error'] ?? 'Failed to load packs (HTTP ${resp.statusCode})')
            .toString(),
      );
    }
    return PacksResponse.fromJson(body);
  }

  @override
  Future<EvalResponse> evalTree({
    required String packId,
    required String worldId,
    required int levelId,
    required List<StepNode> steps,
  }) async {
    final usePerEvalClient = _evalClientFactory != null || _ownsClient;
    http.Client reqClient;
    if (usePerEvalClient) {
      _activeEvalClient?.close();
      reqClient = _evalClientFactory?.call() ?? http.Client();
      _activeEvalClient = reqClient;
    } else {
      reqClient = _client;
    }

    try {
      final resp = await reqClient
          .post(
            _uri('/api/eval'),
            headers: const {
              'Content-Type': 'application/json; charset=UTF-8',
              'Accept': 'application/json',
            },
            body: jsonEncode({
              'packId': packId,
              'worldId': worldId,
              'levelId': levelId,
              'steps': steps.map((s) => s.toJson()).toList(),
            }),
          )
          .timeout(const Duration(seconds: 12));

      final body = _decodeJsonObject(resp);
      if (resp.statusCode != 200 || body['ok'] == false) {
        throw Exception(
          (body['error'] ?? 'Lean eval failed (HTTP ${resp.statusCode})')
              .toString(),
        );
      }
      return EvalResponse.fromJson(body);
    } finally {
      if (usePerEvalClient) {
        if (identical(_activeEvalClient, reqClient)) {
          _activeEvalClient = null;
        }
        reqClient.close();
      }
    }
  }

  @override
  Future<void> dispose() async {
    _activeEvalClient?.close();
    _activeEvalClient = null;
    if (_ownsClient) {
      _client.close();
    }
  }
}
