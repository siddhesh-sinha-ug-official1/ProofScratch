import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../../core/app_config.dart';
import '../../domain/models/backend_config.dart';
import '../../domain/models/game_models.dart';
import '../../domain/models/step_node.dart';
import 'proof_backend.dart';

class RemoteHttpBackend implements ProofBackend {
  RemoteHttpBackend({
    required String baseUrl,
    http.Client? client,
    List<Duration>? healthRetryDelays,
    @visibleForTesting Duration evalTimeout = const Duration(seconds: 12),
  })  : _baseUrl = normalizeBaseUrl(baseUrl),
        _client = client ?? http.Client(),
        _ownsClient = client == null,
        _healthRetryDelays = healthRetryDelays ?? _defaultHealthRetryDelays,
        _evalTimeout = evalTimeout;

  static const List<Duration> _defaultHealthRetryDelays = <Duration>[
    Duration(milliseconds: 800),
    Duration(milliseconds: 1500),
    Duration(milliseconds: 2500),
  ];

  static const Set<String> _disallowedBareSchemes = <String>{
    'http',
    'https',
    'ws',
    'wss',
    'ftp',
    'ftps',
    'file',
    'javascript',
    'vbscript',
    'data',
    'mailto',
    'blob',
    'about',
    'tel',
    'ssh',
    'git',
    'chrome',
    'chrome-extension',
    'edge',
    'content',
    'intent',
    'view-source',
    'urn',
  };

  static final RegExp _digitsOnlyRe = RegExp(r'^\d+$');
  static final RegExp _ipv4CandidateRe = RegExp(r'^[0-9.]+$');

  final String _baseUrl;
  final http.Client _client;
  final bool _ownsClient;
  final List<Duration> _healthRetryDelays;
  final Duration _evalTimeout;

  bool _disposed = false;
  final Completer<void> _disposeCompleter = Completer<void>();
  Completer<void>? _activeEvalAbort;
  int _evalSeq = 0;

  static bool _isPrivateOrLinkLocalIpv4(List<int> v4) {
    if (v4.length != 4) return false;
    final a = v4[0];
    final b = v4[1];
    if (a == 127) return true; // 127.0.0.0/8 loopback
    if (a == 10) return true; // 10.0.0.0/8 RFC 1918
    if (a == 172 && b >= 16 && b <= 31) return true; // 172.16.0.0/12 RFC 1918
    if (a == 192 && b == 168) return true; // 192.168.0.0/16 RFC 1918
    if (a == 169 && b == 254) return true; // 169.254.0.0/16 link-local
    return false;
  }

  static bool isLoopbackOrLanHost(String rawHost) {
    var host = rawHost.trim().toLowerCase();
    if (host.startsWith('[') && host.endsWith(']') && host.length > 2) {
      host = host.substring(1, host.length - 1);
    }
    final zoneIdx = host.indexOf('%');
    if (zoneIdx >= 0) host = host.substring(0, zoneIdx);
    if (host.isEmpty) return false;

    if (isLoopbackHost(host) || host.endsWith('.local')) {
      return true;
    }

    final v4 = parseStrictIpv4(host);
    if (v4 != null) {
      return _isPrivateOrLinkLocalIpv4(v4);
    }

    if (host.contains(':')) {
      try {
        final bytes = Uri.parseIPv6Address(host);
        // ULA fc00::/7
        if ((bytes[0] & 0xfe) == 0xfc) return true;
        // Link-local fe80::/10
        if (bytes[0] == 0xfe && (bytes[1] & 0xc0) == 0x80) return true;
        // IPv4-mapped ::ffff:a.b.c.d
        var isV4Mapped = true;
        for (var i = 0; i < 10; i++) {
          if (bytes[i] != 0) {
            isV4Mapped = false;
            break;
          }
        }
        if (isV4Mapped && bytes[10] == 0xff && bytes[11] == 0xff) {
          return _isPrivateOrLinkLocalIpv4(bytes.sublist(12, 16));
        }
      } on FormatException {
        return false;
      }
    }

    return false;
  }

  /// Normalizes and validates a remote ProofScratch server URL:
  /// - Empty input defaults to `http://127.0.0.1:4317`.
  /// - Scheme-less loopback/LAN hosts default to `http://`; public domains default to `https://`.
  /// - Bare colon schemes without `://`, invalid IPv4 octets, non-`http`/`https`
  ///   schemes, and explicit cleartext `http://` on public non-LAN domains throw [FormatException].
  static String normalizeBaseUrl(String raw) {
    var trimmed = raw.trim();
    if (trimmed.isEmpty) return 'http://127.0.0.1:4317';

    final hadExplicitScheme = trimmed.contains('://');
    if (!hadExplicitScheme) {
      final authority = trimmed.split('/').first;
      final String hostPart;
      if (authority.startsWith('[')) {
        final closeBracket = authority.indexOf(']');
        if (closeBracket <= 1) {
          throw FormatException('Invalid IPv6 server URL: "$raw"');
        }
        hostPart = authority.substring(1, closeBracket);
        final rest = authority.substring(closeBracket + 1);
        if (rest.isNotEmpty) {
          if (!rest.startsWith(':')) {
            throw FormatException('Invalid server URL: "$raw"');
          }
          final portPart = rest.substring(1);
          final port =
              _digitsOnlyRe.hasMatch(portPart) ? int.tryParse(portPart) : null;
          if (port == null || port < 1 || port > 65535) {
            throw FormatException('Invalid port in server URL: "$raw"');
          }
        }
      } else {
        final colonIdx = authority.indexOf(':');
        if (colonIdx >= 0) {
          hostPart = authority.substring(0, colonIdx);
          final portPart = authority.substring(colonIdx + 1);
          if (hostPart.isEmpty ||
              _disallowedBareSchemes.contains(hostPart.toLowerCase())) {
            throw FormatException(
              'Invalid server URL "$raw" (use http:// or https://).',
            );
          }
          final port =
              _digitsOnlyRe.hasMatch(portPart) ? int.tryParse(portPart) : null;
          if (port == null || port < 1 || port > 65535) {
            throw FormatException('Invalid server URL: "$raw"');
          }
        } else {
          hostPart = authority;
        }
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
        'Unsupported URL scheme "$scheme" (use http or https).',
      );
    }
    if (parsed.hasPort && (parsed.port < 1 || parsed.port > 65535)) {
      throw FormatException('Invalid port in server URL: "$raw"');
    }
    if (_ipv4CandidateRe.hasMatch(parsed.host) &&
        parseStrictIpv4(parsed.host) == null) {
      throw FormatException(
        'Invalid IPv4 address "${parsed.host}" in server URL: "$raw"',
      );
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
      final text = utf8.decode(resp.bodyBytes);
      final decoded = jsonDecode(text);
      if (decoded is Map<String, dynamic>) return decoded;
      throw FormatException('Expected JSON object, got ${decoded.runtimeType}');
    } catch (_) {
      final snippet = utf8.decode(resp.bodyBytes, allowMalformed: true).trim();
      final preview =
          snippet.length > 100 ? '${snippet.substring(0, 100)}...' : snippet;
      throw Exception(
        'Server returned HTTP ${resp.statusCode} (non-JSON response${preview.isNotEmpty ? ': $preview' : ''}).',
      );
    }
  }

  bool _isNonRetryableClientError(http.ClientException e) {
    if (_disposed || e is http.RequestAbortedException) return true;
    final msg = e.message.toLowerCase();
    if (msg.contains('client is already closed') ||
        msg.contains('cors') ||
        msg.contains('aborted')) {
      return true;
    }
    if (kIsWeb &&
        (msg.contains('failed to fetch') ||
            msg.contains('xmlhttprequest') ||
            msg.contains('networkerror') ||
            msg.contains('load failed'))) {
      return true;
    }
    return false;
  }

  Future<bool> _waitRetryDelay(Duration delay) async {
    if (_disposed) return false;
    final timerDone = Completer<void>();
    final timer = Timer(delay, () {
      if (!timerDone.isCompleted) timerDone.complete();
    });
    await Future.any<void>([timerDone.future, _disposeCompleter.future]);
    timer.cancel();
    return !_disposed;
  }

  Future<http.Response> _sendAbortable(
    http.AbortableRequest request, {
    required Completer<void> abort,
    required Duration timeout,
  }) async {
    var timedOut = false;
    try {
      return await (() async {
        final streamed = await _client.send(request);
        return http.Response.fromStream(streamed);
      })()
          .timeout(
        timeout,
        onTimeout: () {
          timedOut = true;
          if (!abort.isCompleted) abort.complete();
          throw TimeoutException(
            'Request to ${request.url} timed out after ${timeout.inSeconds}s.',
          );
        },
      );
    } on http.RequestAbortedException {
      if (timedOut) {
        throw TimeoutException(
          'Request to ${request.url} timed out after ${timeout.inSeconds}s.',
        );
      }
      rethrow;
    }
  }

  @override
  Future<BackendHealth> checkHealth() async {
    Object? lastErr;
    final totalAttempts = _healthRetryDelays.length + 1;
    for (var attempt = 0; attempt < totalAttempts; attempt++) {
      if (_disposed) {
        return const BackendHealth(
          ok: false,
          leanVersion: 'offline',
          detail: 'Connection cancelled.',
        );
      }
      final attemptAbort = Completer<void>();
      unawaited(
        _disposeCompleter.future.then((_) {
          if (!attemptAbort.isCompleted) attemptAbort.complete();
        }),
      );
      try {
        final req = http.AbortableRequest(
          'GET',
          _uri('/api/health'),
          abortTrigger: attemptAbort.future,
        )..headers['Accept'] = 'application/json';
        final resp = await _sendAbortable(
          req,
          abort: attemptAbort,
          timeout: const Duration(seconds: 8),
        );
        if (_disposed) {
          return const BackendHealth(
            ok: false,
            leanVersion: 'offline',
            detail: 'Connection cancelled.',
          );
        }
        final retryableStatus = resp.statusCode == 502 ||
            resp.statusCode == 503 ||
            resp.statusCode == 504;
        if (retryableStatus && attempt < _healthRetryDelays.length) {
          lastErr = 'HTTP ${resp.statusCode}';
          final keepGoing = await _waitRetryDelay(_healthRetryDelays[attempt]);
          if (!keepGoing) {
            return const BackendHealth(
              ok: false,
              leanVersion: 'offline',
              detail: 'Connection cancelled.',
            );
          }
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
        if (_isNonRetryableClientError(e)) break;
      } on TimeoutException catch (e) {
        lastErr = e;
        if (_disposed) break;
      } catch (e) {
        return BackendHealth(
          ok: false,
          leanVersion: 'offline',
          detail: 'Health check failed for $_baseUrl: ${formatUserError(e)}',
        );
      }
      if (attempt < _healthRetryDelays.length) {
        final keepGoing = await _waitRetryDelay(_healthRetryDelays[attempt]);
        if (!keepGoing) break;
      }
    }
    if (_disposed) {
      return const BackendHealth(
        ok: false,
        leanVersion: 'offline',
        detail: 'Connection cancelled.',
      );
    }
    final errDetail = lastErr != null ? ' (${formatUserError(lastErr)})' : '';
    return BackendHealth(
      ok: false,
      leanVersion: 'offline',
      detail:
          'Could not reach $_baseUrl. Make sure the server is running (start.ps1 / start.sh) or enter your host\'s LAN URL.$errDetail',
    );
  }

  @override
  Future<PacksResponse> fetchPacks() async {
    if (_disposed) {
      throw StateError('RemoteHttpBackend has been disposed.');
    }
    final abort = Completer<void>();
    unawaited(
      _disposeCompleter.future.then((_) {
        if (!abort.isCompleted) abort.complete();
      }),
    );
    final req = http.AbortableRequest(
      'GET',
      _uri('/api/packs'),
      abortTrigger: abort.future,
    )..headers['Accept'] = 'application/json';
    final resp = await _sendAbortable(
      req,
      abort: abort,
      timeout: const Duration(seconds: 20),
    );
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
    if (_disposed) {
      throw StateError('RemoteHttpBackend has been disposed.');
    }

    final seq = ++_evalSeq;
    final prevAbort = _activeEvalAbort;
    if (prevAbort != null && !prevAbort.isCompleted) {
      prevAbort.complete();
    }
    final abort = Completer<void>();
    _activeEvalAbort = abort;

    try {
      final req = http.AbortableRequest(
        'POST',
        _uri('/api/eval'),
        abortTrigger: abort.future,
      )
        ..headers['Content-Type'] = 'application/json; charset=UTF-8'
        ..headers['Accept'] = 'application/json'
        ..bodyBytes = utf8.encode(
          jsonEncode({
            'packId': packId,
            'worldId': worldId,
            'levelId': levelId,
            'steps': steps.map((s) => s.toJson()).toList(),
          }),
        );

      final resp = await _sendAbortable(
        req,
        abort: abort,
        timeout: _evalTimeout,
      );
      if (_disposed) {
        throw StateError('RemoteHttpBackend has been disposed.');
      }
      if (seq != _evalSeq) {
        throw const SupersededEvalException();
      }

      final body = _decodeJsonObject(resp);
      if (resp.statusCode != 200 || body['ok'] == false) {
        throw Exception(
          (body['error'] ?? 'Lean eval failed (HTTP ${resp.statusCode})')
              .toString(),
        );
      }
      return EvalResponse.fromJson(body);
    } on http.RequestAbortedException {
      if (_disposed) {
        throw StateError('RemoteHttpBackend has been disposed.');
      }
      throw const SupersededEvalException();
    } finally {
      if (identical(_activeEvalAbort, abort)) {
        _activeEvalAbort = null;
      }
    }
  }

  @override
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    if (!_disposeCompleter.isCompleted) {
      _disposeCompleter.complete();
    }
    final activeAbort = _activeEvalAbort;
    _activeEvalAbort = null;
    if (activeAbort != null && !activeAbort.isCompleted) {
      activeAbort.complete();
    }
    if (_ownsClient) {
      _client.close();
    }
  }
}
