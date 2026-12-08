import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;

import '../../core/app_config.dart';
import '../../domain/models/backend_config.dart';
import '../../domain/models/game_models.dart';
import '../../domain/models/step_node.dart';
import 'proof_backend.dart';

export 'proof_backend.dart' show SupersededEvalException;

const int _maxStdinLineBytes = 65536;
const int _maxStdoutLineBytes = 2 * 1024 * 1024;
const int _maxConsecutiveFailures = 5;

final Set<Process> _activeLakeBuildProcesses = <Process>{};

bool get _isDesktop =>
    Platform.isWindows || Platform.isLinux || Platform.isMacOS;

String defaultRemoteUrlForPlatformImpl() =>
    _isDesktop ? 'http://127.0.0.1:4317' : '';

String _engineExecutablePath(String leanProjectDir) => p.join(
      leanProjectDir,
      '.lake',
      'build',
      'bin',
      Platform.isWindows ? 'proofscratch-engine.exe' : 'proofscratch-engine',
    );

bool _isSafeToolchainFolderName(String folder) {
  if (folder.isEmpty) return false;
  if (folder.contains('..') || folder.contains('/') || folder.contains('\\')) {
    return false;
  }
  return true;
}

String _readProjectToolchainDirName(String leanProjectDir) {
  if (leanProjectDir.trim().isEmpty) return kDefaultToolchainDir;
  final tcFile = File(p.join(leanProjectDir.trim(), 'lean-toolchain'));
  if (!tcFile.existsSync()) return kDefaultToolchainDir;
  try {
    final normalized = normalizeToolchainDirName(tcFile.readAsStringSync());
    if (_isSafeToolchainFolderName(normalized)) return normalized;
  } catch (_) {}
  return kDefaultToolchainDir;
}

List<String> _discoverElanHomes(String? override) {
  if (override != null && override.trim().isNotEmpty) {
    final canon = p.canonicalize(override.trim());
    return Directory(canon).existsSync() ? [canon] : const [];
  }

  final candidates = <String>[];
  final env = Platform.environment;
  if (env['ELAN_HOME'] != null && env['ELAN_HOME']!.trim().isNotEmpty) {
    candidates.add(env['ELAN_HOME']!.trim());
  }
  if (Platform.isWindows) {
    final profile = env['USERPROFILE'];
    if (profile != null && profile.isNotEmpty) {
      candidates.add(p.join(profile, '.elan'));
    }
  } else {
    final home = env['HOME'];
    if (home != null && home.isNotEmpty) {
      candidates.add(p.join(home, '.elan'));
    }
  }

  final found = <String>[];
  final seen = <String>{};
  for (final raw in candidates) {
    final canon = p.canonicalize(raw);
    if (seen.contains(canon)) continue;
    seen.add(canon);
    if (Directory(canon).existsSync()) {
      found.add(canon);
    }
  }
  return found;
}

@visibleForTesting
List<String> sortToolchainsForTesting(List<String> names, String preferredTc) {
  int priority(String tc) {
    if (tc == preferredTc) return 0;
    if (tc.contains(kLeanExpectedVersion)) return 1;
    return 2;
  }

  final sorted = List<String>.of(names);
  sorted.sort((a, b) {
    final cmp = priority(a).compareTo(priority(b));
    if (cmp != 0) return cmp;
    return b.compareTo(a);
  });
  return sorted;
}

List<String> _discoverToolchains(String elanHome, String preferredTc) {
  if (elanHome.isEmpty) return const [];
  final tcDir = Directory(p.join(elanHome, 'toolchains'));
  if (!tcDir.existsSync()) return const [];

  final names = <String>[];
  try {
    for (final entity in tcDir.listSync()) {
      if (entity is Directory) {
        names.add(p.basename(entity.path));
      }
    }
  } catch (_) {
    return const [];
  }
  return sortToolchainsForTesting(names, preferredTc);
}

String _discoverLeanProjectDir(String? override) {
  if (override != null && override.trim().isNotEmpty) {
    final trimmed = p.canonicalize(override.trim());
    if (File(p.join(trimmed, 'lakefile.toml')).existsSync()) return trimmed;
    final subLean = p.join(trimmed, 'lean');
    if (File(p.join(subLean, 'lakefile.toml')).existsSync()) return subLean;
    return '';
  }

  final roots = <String>[
    Directory.current.path,
    File(Platform.resolvedExecutable).parent.path,
  ];

  for (final start in roots) {
    var cur = Directory(start);
    for (var depth = 0; depth < 12; depth++) {
      final direct = p.join(cur.path, 'lakefile.toml');
      if (File(direct).existsSync() &&
          Directory(p.join(cur.path, 'ProofScratch')).existsSync()) {
        return p.canonicalize(cur.path);
      }
      final nested = p.join(cur.path, 'lean', 'lakefile.toml');
      if (File(nested).existsSync()) {
        return p.canonicalize(p.join(cur.path, 'lean'));
      }
      final parent = cur.parent;
      if (parent.path == cur.path) break;
      cur = parent;
    }
  }
  return '';
}

String _cacheTmpDirForProject(String leanProjectDir) =>
    p.join(p.dirname(leanProjectDir.trim()), '.cache', 'tmp');

/// Returns the bundled Lean 4 runtime sysroot (`<leanProjectDir>/sysroot`) when
/// packaged inside a standalone desktop release archive, or `''` otherwise.
String _discoverBundledSysrootDir(String leanProjectDir) {
  final dir = leanProjectDir.trim();
  if (dir.isEmpty) return '';
  final sysroot = p.join(dir, 'sysroot');
  if (Directory(p.join(sysroot, 'lib', 'lean')).existsSync()) {
    return p.canonicalize(sysroot);
  }
  return '';
}

Map<String, String> _buildLeanProcessEnv(
  LeanSetupConfig config, {
  required bool includeLeanPath,
  String? preparedTmpDir,
}) {
  final env = Map<String, String>.from(Platform.environment);
  final sep = Platform.isWindows ? ';' : ':';

  final projectDir = config.leanProjectDir.trim();
  final bundledSysroot =
      includeLeanPath ? _discoverBundledSysrootDir(projectDir) : '';
  final elanHome = config.elanHome.trim();
  final rawTc = normalizeToolchainDirName(config.toolchainName);
  final tcFolder = _isSafeToolchainFolderName(rawTc)
      ? rawTc
      : _readProjectToolchainDirName(projectDir);
  final tcDir = bundledSysroot.isNotEmpty
      ? bundledSysroot
      : (elanHome.isNotEmpty && _isSafeToolchainFolderName(tcFolder)
          ? p.join(elanHome, 'toolchains', tcFolder)
          : (env['LEAN_SYSROOT'] ?? ''));
  final tcBin = tcDir.isNotEmpty ? p.join(tcDir, 'bin') : '';
  final tcLibLean = tcDir.isNotEmpty ? p.join(tcDir, 'lib', 'lean') : '';
  final tcLibBase = tcDir.isNotEmpty ? p.join(tcDir, 'lib') : '';
  final elanBin = elanHome.isNotEmpty ? p.join(elanHome, 'bin') : '';
  final projectLib = projectDir.isNotEmpty
      ? p.join(projectDir, '.lake', 'build', 'lib', 'lean')
      : '';

  String pathKey = 'PATH';
  var existingPath = '';
  if (Platform.isWindows) {
    final matchingKeys =
        env.keys.where((k) => k.toLowerCase() == 'path').toList();
    if (matchingKeys.isNotEmpty) {
      pathKey = matchingKeys.first;
      existingPath = env[pathKey] ?? '';
      for (var i = 1; i < matchingKeys.length; i++) {
        env.remove(matchingKeys[i]);
      }
    }
  } else {
    existingPath = env['PATH'] ?? '';
  }

  final newPath = [
    if (tcBin.isNotEmpty) tcBin,
    if (Platform.isWindows && tcLibLean.isNotEmpty) tcLibLean,
    if (Platform.isWindows && tcLibBase.isNotEmpty) tcLibBase,
    if (elanBin.isNotEmpty) elanBin,
    if (existingPath.isNotEmpty) existingPath,
  ].join(sep);

  if (elanHome.isNotEmpty) env['ELAN_HOME'] = elanHome;
  if (includeLeanPath) {
    if (tcDir.isNotEmpty) env['LEAN_SYSROOT'] = tcDir;
    final leanPaths = [
      if (projectLib.isNotEmpty) projectLib,
      if (tcLibLean.isNotEmpty) tcLibLean,
    ];
    if (leanPaths.isNotEmpty) env['LEAN_PATH'] = leanPaths.join(sep);
  } else {
    env.remove('LEAN_PATH');
    env.remove('LEAN_SYSROOT');
  }

  env[pathKey] = newPath;
  if (Platform.isLinux && tcLibLean.isNotEmpty) {
    final existingLd = env['LD_LIBRARY_PATH'] ?? '';
    env['LD_LIBRARY_PATH'] = [
      tcLibLean,
      tcLibBase,
      if (existingLd.isNotEmpty) existingLd,
    ].join(':');
  } else if (Platform.isMacOS && tcLibLean.isNotEmpty) {
    final existingDyld = env['DYLD_LIBRARY_PATH'] ?? '';
    env['DYLD_LIBRARY_PATH'] = [
      tcLibLean,
      tcLibBase,
      if (existingDyld.isNotEmpty) existingDyld,
    ].join(':');
  }

  if (preparedTmpDir != null && preparedTmpDir.isNotEmpty) {
    env['TEMP'] = preparedTmpDir;
    env['TMP'] = preparedTmpDir;
    if (!Platform.isWindows) env['TMPDIR'] = preparedTmpDir;
  }

  return env;
}

@visibleForTesting
Map<String, String> buildLeanProcessEnvForTesting(
  LeanSetupConfig config, {
  bool includeLeanPath = true,
  String? preparedTmpDir,
}) =>
    _buildLeanProcessEnv(
      config,
      includeLeanPath: includeLeanPath,
      preparedTmpDir: preparedTmpDir,
    );

Future<String?> _prepareCacheTmpDir(String leanProjectDir) async {
  if (leanProjectDir.trim().isEmpty) return null;
  final dir = Directory(_cacheTmpDirForProject(leanProjectDir));
  try {
    await dir.create(recursive: true);
    return dir.path;
  } catch (_) {
    return null;
  }
}

Future<DetectedLeanEnv> detectLocalLeanEnvImpl({
  String? overrideElanHome,
  String? overrideProjectDir,
}) async {
  if (!_isDesktop) {
    return const DetectedLeanEnv(
      supportsLocal: false,
      detectedElanHomes: [],
      detectedToolchains: [],
      detectedProjectDir: '',
      engineBuilt: false,
      summary:
          'Mobile devices connect to a ProofScratch server (laptop on Wi-Fi via start.ps1 -Lan / start.sh --lan, or hosted server).',
    );
  }

  final elanHomes = _discoverElanHomes(overrideElanHome);
  final primaryElan = elanHomes.isNotEmpty ? elanHomes.first : '';
  final projectDir = _discoverLeanProjectDir(overrideProjectDir);
  final preferredTc = _readProjectToolchainDirName(projectDir);
  final toolchains = _discoverToolchains(primaryElan, preferredTc);
  final engineBuilt = projectDir.isNotEmpty &&
      File(_engineExecutablePath(projectDir)).existsSync();
  final hasBundledSysroot = _discoverBundledSysrootDir(projectDir).isNotEmpty;

  final String summary;
  if (hasBundledSysroot && engineBuilt) {
    summary = 'Bundled Lean 4 engine ready.';
  } else if (primaryElan.isEmpty) {
    summary =
        'No local elan/Lean 4 installation found yet. Point to your ELAN_HOME folder or switch to Remote / LAN Server.';
  } else if (projectDir.isEmpty) {
    summary =
        'Found Lean at $primaryElan, but could not locate the ProofScratch/lean folder automatically.';
  } else if (!engineBuilt) {
    summary =
        'Lean 4 and project folder detected. Click "Build Lean Engine" to compile proofscratch-engine.';
  } else {
    summary = 'Local Lean 4 engine ready.';
  }

  return DetectedLeanEnv(
    supportsLocal: true,
    detectedElanHomes: elanHomes,
    detectedToolchains: toolchains,
    detectedProjectDir: projectDir,
    engineBuilt: engineBuilt,
    summary: summary,
    hasBundledSysroot: hasBundledSysroot,
  );
}

Future<void> cancelActiveLakeBuildsImpl() async {
  final procs = _activeLakeBuildProcesses.toList();
  _activeLakeBuildProcesses.clear();
  for (final proc in procs) {
    try {
      proc.kill(ProcessSignal.sigkill);
    } catch (_) {
      try {
        proc.kill();
      } catch (_) {}
    }
  }
}

void resetLocalBackendCircuitBreakerImpl(ProofBackend? backend) {
  if (backend is LocalLeanBackend) {
    backend.resetCircuitBreaker();
  }
}

Future<bool> runLocalLakeBuildImpl({
  required LeanSetupConfig config,
  required void Function(String line) onLog,
  Duration timeout = const Duration(minutes: 5),
}) async {
  if (!_isDesktop) {
    onLog('Local lake build is only available on Windows, macOS, and Linux.');
    return false;
  }
  final projectDir = config.leanProjectDir.trim();
  if (projectDir.isEmpty ||
      !File(p.join(projectDir, 'lakefile.toml')).existsSync()) {
    onLog('Error: lakefile.toml not found in "$projectDir".');
    return false;
  }

  final tmpDir = await _prepareCacheTmpDir(projectDir);
  final env = _buildLeanProcessEnv(
    config,
    includeLeanPath: false,
    preparedTmpDir: tmpDir,
  );
  final elanHome = config.elanHome.trim();
  final rawTc = normalizeToolchainDirName(config.toolchainName);
  final tcFolder = _isSafeToolchainFolderName(rawTc)
      ? rawTc
      : _readProjectToolchainDirName(projectDir);
  final tcDir = elanHome.isNotEmpty && _isSafeToolchainFolderName(tcFolder)
      ? p.join(elanHome, 'toolchains', tcFolder)
      : '';
  final lakeExeName = Platform.isWindows ? 'lake.exe' : 'lake';
  final tcLake = tcDir.isNotEmpty ? p.join(tcDir, 'bin', lakeExeName) : '';
  final elanLake =
      elanHome.isNotEmpty ? p.join(elanHome, 'bin', lakeExeName) : '';

  final executable = File(tcLake).existsSync()
      ? tcLake
      : (File(elanLake).existsSync() ? elanLake : lakeExeName);

  onLog('Running: $executable build');
  onLog('Working dir: $projectDir');

  Process? proc;
  Timer? timeoutTimer;
  StreamSubscription<String>? outSub;
  StreamSubscription<String>? errSub;
  var timedOut = false;

  try {
    proc = await Process.start(
      executable,
      const ['build'],
      workingDirectory: projectDir,
      environment: env,
    );
    _activeLakeBuildProcesses.add(proc);

    timeoutTimer = Timer(timeout, () {
      timedOut = true;
      onLog('lake build timed out after ${timeout.inSeconds}s; terminating.');
      try {
        proc?.kill(ProcessSignal.sigkill);
      } catch (_) {}
    });

    final outDone = Completer<void>();
    final errDone = Completer<void>();
    outSub = proc.stdout
        .transform(const Utf8Decoder(allowMalformed: true))
        .transform(const LineSplitter())
        .listen(
      onLog,
      onError: (Object _) {
        if (!outDone.isCompleted) outDone.complete();
      },
      onDone: () {
        if (!outDone.isCompleted) outDone.complete();
      },
    );
    errSub = proc.stderr
        .transform(const Utf8Decoder(allowMalformed: true))
        .transform(const LineSplitter())
        .listen(
      onLog,
      onError: (Object _) {
        if (!errDone.isCompleted) errDone.complete();
      },
      onDone: () {
        if (!errDone.isCompleted) errDone.complete();
      },
    );

    final code = await proc.exitCode;
    await Future.wait([outDone.future, errDone.future])
        .timeout(const Duration(seconds: 2), onTimeout: () => const <void>[]);
    if (timedOut) return false;
    if (code == 0) {
      onLog('Build succeeded. proofscratch-engine is ready.');
      return true;
    }
    onLog('lake build exited with code $code.');
    return false;
  } catch (e) {
    onLog('Failed to spawn lake: ${formatUserError(e)}');
    return false;
  } finally {
    timeoutTimer?.cancel();
    await outSub?.cancel();
    await errSub?.cancel();
    if (proc != null) {
      _activeLakeBuildProcesses.remove(proc);
    }
  }
}

class _PendingRequest {
  _PendingRequest({
    required this.id,
    required this.cmd,
    required this.wireLine,
    required this.completer,
    required this.timeout,
  });

  final String id;
  final String cmd;
  final String wireLine;
  final Completer<Map<String, dynamic>> completer;
  final Duration timeout;
  Timer? timer;
}

class LocalLeanBackend implements ProofBackend {
  LocalLeanBackend(
    this.config, {
    @visibleForTesting this.executableOverride,
    @visibleForTesting this.argumentsOverride,
    @visibleForTesting this.startupTimeout = const Duration(seconds: 20),
    @visibleForTesting this.evalTimeout = const Duration(seconds: 8),
    @visibleForTesting this.circuitResetCooldown = const Duration(seconds: 30),
  });

  final LeanSetupConfig config;
  @visibleForTesting
  final String? executableOverride;
  @visibleForTesting
  final List<String>? argumentsOverride;
  @visibleForTesting
  final Duration startupTimeout;
  @visibleForTesting
  final Duration evalTimeout;
  @visibleForTesting
  final Duration circuitResetCooldown;

  Process? _proc;
  StreamSubscription<List<int>>? _stdoutSub;
  StreamSubscription<String>? _stderrSub;
  Completer<void>? _readyCompleter;
  Timer? _startupTimer;
  Timer? _respawnTimer;
  bool _isReady = false;
  bool _disposed = false;
  String _leanVersion = 'unknown';
  int _reqCounter = 0;
  int _consecutiveFailures = 0;
  DateTime? _circuitOpenedAt;
  Future<void> _stdinWriteChain = Future<void>.value();
  final List<String> _lastStderr = <String>[];
  final Queue<_PendingRequest> _queue = Queue<_PendingRequest>();
  _PendingRequest? _inFlight;
  final List<int> _stdoutLineBuf = <int>[];

  @visibleForTesting
  int get consecutiveFailures => _consecutiveFailures;

  bool get isCircuitOpen => _consecutiveFailures >= _maxConsecutiveFailures;

  void resetCircuitBreaker() {
    _consecutiveFailures = 0;
    _circuitOpenedAt = null;
    _respawnTimer?.cancel();
    _respawnTimer = null;
  }

  void _recordFailure() {
    _consecutiveFailures += 1;
    if (_consecutiveFailures >= _maxConsecutiveFailures) {
      _circuitOpenedAt = DateTime.now();
    }
  }

  Future<void> _ensureStarted() async {
    if (_disposed) {
      throw StateError('LocalLeanBackend has been disposed.');
    }
    if (_proc != null && _isReady) return;
    if (_readyCompleter != null) return _readyCompleter!.future;
    return _start();
  }

  Future<void> _start() async {
    _respawnTimer?.cancel();
    _respawnTimer = null;

    if (_disposed) {
      throw StateError('LocalLeanBackend has been disposed.');
    }

    final completer = Completer<void>();
    _readyCompleter = completer;
    _isReady = false;
    _lastStderr.clear();
    _stdoutLineBuf.clear();
    _stdinWriteChain = Future<void>.value();

    final String exePath;
    final List<String> exeArgs;
    final String workDir;
    Map<String, String>? processEnv;

    try {
      if (executableOverride != null) {
        exePath = executableOverride!;
        exeArgs = argumentsOverride ?? const <String>[];
        workDir = config.leanProjectDir.trim().isNotEmpty
            ? config.leanProjectDir.trim()
            : Directory.current.path;
        processEnv = null;
      } else {
        final projectDir = config.leanProjectDir.trim();
        if (projectDir.isEmpty) {
          throw Exception('Lean project directory is not configured.');
        }
        final rawTc = normalizeToolchainDirName(config.toolchainName);
        if (rawTc.isNotEmpty && !_isSafeToolchainFolderName(rawTc)) {
          throw FormatException('Invalid toolchain directory name "$rawTc".');
        }
        exePath = _engineExecutablePath(projectDir);
        if (!File(exePath).existsSync()) {
          throw Exception(
            'proofscratch-engine binary not found at $exePath. Click "Build Lean Engine" in Setup.',
          );
        }
        exeArgs = const <String>[];
        workDir = projectDir;
        final tmpDir = await _prepareCacheTmpDir(projectDir);
        processEnv = _buildLeanProcessEnv(
          config,
          includeLeanPath: true,
          preparedTmpDir: tmpDir,
        );
      }
    } catch (e) {
      if (_readyCompleter == completer) _readyCompleter = null;
      if (!completer.isCompleted) completer.completeError(e);
      return completer.future;
    }

    if (_disposed || completer.isCompleted) {
      if (_readyCompleter == completer) _readyCompleter = null;
      if (!completer.isCompleted) {
        completer.completeError(
          StateError('LocalLeanBackend has been disposed.'),
        );
      }
      return completer.future;
    }

    _startupTimer?.cancel();
    _startupTimer = Timer(startupTimeout, () {
      if (!completer.isCompleted) {
        _recordFailure();
        _killProcess(failReadyWith: null);
        completer.completeError(
          TimeoutException(
            'Lean worker startup timed out after ${startupTimeout.inSeconds}s.',
          ),
        );
      }
    });

    try {
      final child = await Process.start(
        exePath,
        exeArgs,
        workingDirectory: workDir,
        environment: processEnv,
      );

      if (_disposed || completer.isCompleted) {
        _startupTimer?.cancel();
        _startupTimer = null;
        try {
          child.kill(ProcessSignal.sigkill);
        } catch (_) {}
        if (!completer.isCompleted) {
          completer.completeError(
            StateError('LocalLeanBackend disposed during startup.'),
          );
        }
        return await completer.future;
      }

      if (_proc != null) {
        _killProcess(failReadyWith: null);
        _readyCompleter = completer;
      }
      _proc = child;
      unawaited(child.stdin.done.catchError((Object _) {}));

      final stderrDone = Completer<void>();
      _stderrSub = child.stderr
          .transform(const Utf8Decoder(allowMalformed: true))
          .transform(const LineSplitter())
          .listen(
        (line) {
          final trimmed = line.trim();
          if (trimmed.isNotEmpty) {
            _lastStderr.add(trimmed);
            if (_lastStderr.length > 20) _lastStderr.removeAt(0);
          }
        },
        onError: (Object _) {
          if (!stderrDone.isCompleted) stderrDone.complete();
        },
        onDone: () {
          if (!stderrDone.isCompleted) stderrDone.complete();
        },
      );

      _stdoutSub = child.stdout.listen(
        (chunk) => _onStdoutBytes(child, chunk, completer),
        onError: (Object err) {
          if (_proc == child) {
            _handleUnexpectedExit('stdout stream error: $err');
          }
        },
      );

      unawaited(child.exitCode.then((code) async {
        if (_proc != child && completer.isCompleted) return;
        if (_proc == child) _isReady = false;
        try {
          await stderrDone.future.timeout(const Duration(milliseconds: 50));
        } catch (_) {}
        if (_proc != child && completer.isCompleted) return;
        _startupTimer?.cancel();
        _startupTimer = null;
        final stderrSummary = _lastStderr.join(' | ');
        final reason = stderrSummary.isNotEmpty
            ? 'Lean worker exited (code $code): $stderrSummary'
            : 'Lean worker exited (code $code)';
        if (!completer.isCompleted) {
          completer.completeError(Exception(reason));
        }
        if (_proc == child) {
          _handleUnexpectedExit(reason);
        }
      }));
    } catch (e) {
      _startupTimer?.cancel();
      _startupTimer = null;
      _recordFailure();
      if (_readyCompleter == completer) _readyCompleter = null;
      if (!completer.isCompleted) completer.completeError(e);
    }

    return completer.future;
  }

  void _onStdoutBytes(
    Process child,
    List<int> chunk,
    Completer<void> readyCompleter,
  ) {
    if (_proc != child) return;
    for (final b in chunk) {
      if (b == 0x0A) {
        final lineStr = utf8.decode(_stdoutLineBuf, allowMalformed: true);
        _stdoutLineBuf.clear();
        _handleStdoutLine(lineStr, readyCompleter);
      } else {
        if (_stdoutLineBuf.length >= _maxStdoutLineBytes) {
          _stdoutLineBuf.clear();
          const msg = 'Lean worker stdout exceeded 2 MiB limit';
          if (!readyCompleter.isCompleted) {
            readyCompleter.completeError(Exception(msg));
          }
          _handleUnexpectedExit(msg);
          return;
        }
        _stdoutLineBuf.add(b);
      }
    }
  }

  void _handleStdoutLine(String raw, Completer<void> readyCompleter) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return;
    Map<String, dynamic> msg;
    try {
      final decoded = jsonDecode(trimmed);
      if (decoded is! Map<String, dynamic>) return;
      msg = decoded;
    } catch (_) {
      return;
    }

    if (msg['type'] == 'ready') {
      _startupTimer?.cancel();
      _startupTimer = null;
      _isReady = true;
      _leanVersion = (msg['leanVersion'] ?? kLeanExpectedVersion).toString();
      if (!readyCompleter.isCompleted) readyCompleter.complete();
      _drainQueue();
      return;
    }

    final active = _inFlight;
    final msgId = msg['id'];
    final isExactMatch =
        active != null && msgId is String && msgId == active.id;
    final isFramingErrorReply = active != null &&
        msgId is String &&
        msgId.isEmpty &&
        msg['ok'] == false;
    if (isExactMatch || isFramingErrorReply) {
      if (isExactMatch) {
        _consecutiveFailures = 0;
        _circuitOpenedAt = null;
      }
      _inFlight = null;
      active.timer?.cancel();
      if (!active.completer.isCompleted) {
        active.completer.complete(msg);
      }
      _drainQueue();
    }
  }

  Process? _killProcess({Object? failReadyWith}) {
    _startupTimer?.cancel();
    _startupTimer = null;
    unawaited(_stdoutSub?.cancel());
    _stdoutSub = null;
    unawaited(_stderrSub?.cancel());
    _stderrSub = null;
    _stdoutLineBuf.clear();

    final pRef = _proc;
    _proc = null;
    if (pRef != null) {
      try {
        pRef.kill(ProcessSignal.sigkill);
      } catch (_) {
        try {
          pRef.kill();
        } catch (_) {}
      }
    }

    _isReady = false;
    final rc = _readyCompleter;
    _readyCompleter = null;
    if (rc != null && !rc.isCompleted && failReadyWith != null) {
      rc.completeError(failReadyWith);
    }
    return pRef;
  }

  void _failQueue(Object err) {
    while (_queue.isNotEmpty) {
      final item = _queue.removeFirst();
      if (!item.completer.isCompleted) {
        item.completer.completeError(err);
      }
    }
  }

  void _scheduleBackgroundRespawn() {
    if (_disposed || _proc != null || _respawnTimer != null) return;
    if (_queue.isEmpty) return;
    if (_consecutiveFailures >= _maxConsecutiveFailures) return;
    final exponent = _consecutiveFailures.clamp(0, 5);
    final delayMs = (250 * (1 << exponent)).clamp(250, 5000);
    _respawnTimer = Timer(Duration(milliseconds: delayMs), () {
      _respawnTimer = null;
      if (!_disposed && _proc == null && _queue.isNotEmpty) {
        unawaited(_start().catchError((Object err) {
          _failQueue(err);
        }));
      }
    });
  }

  void _handleUnexpectedExit(String reason) {
    final err = Exception(reason);
    _killProcess(failReadyWith: err);
    final active = _inFlight;
    if (active != null) {
      _inFlight = null;
      active.timer?.cancel();
      if (!active.completer.isCompleted) {
        active.completer.completeError(err);
      }
    }
    _failQueue(err);
    if (!_disposed) {
      _recordFailure();
    }
  }

  Future<Map<String, dynamic>> _send(
    Map<String, dynamic> payload, {
    Duration? timeout,
  }) async {
    if (_disposed) {
      throw StateError('LocalLeanBackend has been disposed.');
    }
    final cmd = (payload['cmd'] ?? '').toString();
    final id = 'fl_req_${++_reqCounter}';
    final wireLine = jsonEncode(<String, dynamic>{...payload, 'id': id});
    if (utf8.encode(wireLine).length > _maxStdinLineBytes) {
      throw const FormatException('Request exceeds 64 KiB limit.');
    }

    if (cmd == 'eval' && _queue.isNotEmpty) {
      final remaining = <_PendingRequest>[];
      while (_queue.isNotEmpty) {
        final item = _queue.removeFirst();
        if (item.cmd == 'eval') {
          if (!item.completer.isCompleted) {
            item.completer.completeError(const SupersededEvalException());
          }
        } else {
          remaining.add(item);
        }
      }
      _queue.addAll(remaining);
    }

    if (_proc == null &&
        _readyCompleter == null &&
        _consecutiveFailures >= _maxConsecutiveFailures) {
      final openedAt = _circuitOpenedAt;
      final cooldownElapsed = openedAt != null &&
          DateTime.now().difference(openedAt) >= circuitResetCooldown;
      if (cooldownElapsed) {
        _consecutiveFailures = _maxConsecutiveFailures - 1;
        _circuitOpenedAt = null;
      } else {
        throw Exception(
          'Lean worker crashed $_maxConsecutiveFailures times consecutively; circuit breaker open. Check Setup or retry.',
        );
      }
    }

    final req = _PendingRequest(
      id: id,
      cmd: cmd,
      wireLine: wireLine,
      completer: Completer<Map<String, dynamic>>(),
      timeout: timeout ?? evalTimeout,
    );
    _queue.add(req);

    unawaited(_ensureStarted().then((_) {
      _drainQueue();
    }).catchError((Object err) {
      if (_queue.remove(req) && !req.completer.isCompleted) {
        req.completer.completeError(err);
      }
      _failQueue(err);
    }));

    if (_proc != null && _isReady) {
      _drainQueue();
    }
    return req.completer.future;
  }

  void _drainQueue() {
    if (_inFlight != null || _queue.isEmpty) return;
    final child = _proc;
    if (child == null || !_isReady) return;

    final item = _queue.removeFirst();
    _inFlight = item;

    item.timer = Timer(item.timeout, () {
      if (_inFlight == item) {
        _inFlight = null;
        _recordFailure();
        final timeoutErr = TimeoutException(
          'Lean evaluation timed out after ${item.timeout.inMilliseconds}ms.',
        );
        _killProcess(failReadyWith: timeoutErr);
        if (!item.completer.isCompleted) {
          item.completer.completeError(timeoutErr);
        }
        if (_disposed || _consecutiveFailures >= _maxConsecutiveFailures) {
          final queueErr = _consecutiveFailures >= _maxConsecutiveFailures
              ? Exception(
                  'Lean worker crashed $_maxConsecutiveFailures times consecutively; circuit breaker open. Check Setup or retry.',
                )
              : timeoutErr;
          _failQueue(queueErr);
        } else if (_queue.isNotEmpty) {
          _scheduleBackgroundRespawn();
        }
      }
    });

    _stdinWriteChain = _stdinWriteChain.then((_) async {
      if (_proc != child || _disposed) return;
      child.stdin.writeln(item.wireLine);
      await child.stdin.flush();
    }).catchError((Object e) {
      if (_proc == child && !_disposed) {
        _handleUnexpectedExit('stdin write failed: $e');
      }
    });
  }

  @override
  Future<BackendHealth> checkHealth() async {
    try {
      final res = await _send(
        const {'cmd': 'ping'},
        timeout: const Duration(seconds: 12),
      );
      final ok = res['ok'] == true;
      final ver = (res['leanVersion'] ?? _leanVersion).toString();
      return BackendHealth(
        ok: ok,
        leanVersion: ver,
        detail: ok
            ? 'Local Lean $ver engine connected.'
            : (res['error'] ?? 'Local Lean ping returned unexpected reply.')
                .toString(),
      );
    } catch (e) {
      return BackendHealth(
        ok: false,
        leanVersion: 'offline',
        detail: formatUserError(e),
      );
    }
  }

  @override
  Future<PacksResponse> fetchPacks() async {
    final res = await _send(
      const {'cmd': 'packs'},
      timeout: const Duration(seconds: 20),
    );
    if (res['ok'] == false) {
      throw Exception((res['error'] ?? 'Failed to load packs').toString());
    }
    return PacksResponse.fromJson(res);
  }

  @override
  Future<EvalResponse> evalTree({
    required String packId,
    required String worldId,
    required int levelId,
    required List<StepNode> steps,
  }) async {
    final res = await _send({
      'cmd': 'eval',
      'packId': packId,
      'worldId': worldId,
      'levelId': levelId,
      'steps': steps.map((s) => s.toJson()).toList(),
    });
    if (res['ok'] == false) {
      throw Exception((res['error'] ?? 'Lean evaluation rejected').toString());
    }
    return EvalResponse.fromJson(res);
  }

  @override
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    _respawnTimer?.cancel();
    _respawnTimer = null;
    final err = StateError('LocalLeanBackend disposed');
    final active = _inFlight;
    if (active != null) {
      _inFlight = null;
      active.timer?.cancel();
      if (!active.completer.isCompleted) {
        active.completer.completeError(err);
      }
    }
    _failQueue(err);
    final killed = _killProcess(failReadyWith: err);
    if (killed != null) {
      try {
        await killed.exitCode.timeout(const Duration(seconds: 2));
      } catch (_) {}
    }
  }
}

ProofBackend createLocalLeanBackendImpl(LeanSetupConfig config) =>
    LocalLeanBackend(config);
