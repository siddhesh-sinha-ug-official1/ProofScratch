import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:proofscratch_app/data/services/local_lean_backend_io.dart';
import 'package:proofscratch_app/domain/models/backend_config.dart';
import 'package:proofscratch_app/domain/models/step_node.dart';

/// Resolves the bundled Dart SDK executable inside the active Flutter SDK so
/// mock worker subprocess tests work deterministically with zero external tools.
String _resolveDartExecutable() {
  final exeName = Platform.isWindows ? 'dart.exe' : 'dart';
  var dir = Directory(p.dirname(Platform.resolvedExecutable));
  for (var i = 0; i < 8; i++) {
    final candidate = File(p.join(dir.path, 'dart-sdk', 'bin', exeName));
    if (candidate.existsSync()) return candidate.path;
    final parent = dir.parent;
    if (parent.path == dir.path) break;
    dir = parent;
  }
  return exeName;
}

const String _mockWorkerSource = r'''
import 'dart:async';
import 'dart:convert';
import 'dart:io';

Future<void> main(List<String> args) async {
  final mode = args.isNotEmpty ? args.first : 'normal';
  if (mode == 'hang_startup') {
    await Future<void>.delayed(const Duration(seconds: 30));
    return;
  }
  if (mode == 'crash_immediately') {
    stderr.writeln('simulated startup crash');
    exit(1);
  }

  stdout.writeln(jsonEncode({'type': 'ready', 'leanVersion': '4.33.1'}));
  await stdout.flush();

  await for (final line in stdin.transform(utf8.decoder).transform(const LineSplitter())) {
    if (line.trim().isEmpty) continue;
    final msg = jsonDecode(line) as Map<String, dynamic>;
    final id = msg['id'];
    final cmd = msg['cmd'];

    if (cmd == 'ping') {
      if (mode == 'unsolicited_null_id') {
        stdout.writeln(jsonEncode({'type': 'debug', 'note': 'unsolicited'}));
        await stdout.flush();
      }
      if (mode == 'empty_id_error') {
        stdout.writeln(jsonEncode({
          'id': '',
          'ok': false,
          'error': 'Request exceeds 64 KiB limit',
        }));
        await stdout.flush();
        continue;
      }
      stdout.writeln(jsonEncode({'id': id, 'ok': true, 'leanVersion': '4.33.1'}));
      await stdout.flush();
      continue;
    }

    if (cmd == 'packs') {
      stdout.writeln(jsonEncode({'id': id, 'ok': true, 'leanVersion': '4.33.1', 'packs': []}));
      await stdout.flush();
      continue;
    }

    if (cmd == 'eval') {
      if (mode == 'empty_id_error') {
        stdout.writeln(jsonEncode({
          'id': '',
          'ok': false,
          'error': 'Invalid UTF-8 bytes in NDJSON request',
        }));
        await stdout.flush();
        continue;
      }
      if (mode == 'huge_line') {
        // Emit > 2 MiB single stdout line without newline to trigger cap
        stdout.write('{"id":"$id","pad":"');
        stdout.write('x' * (2 * 1024 * 1024 + 64));
        stdout.writeln('"}');
        await stdout.flush();
        continue;
      }
      if (mode == 'slow_eval') {
        await Future<void>.delayed(const Duration(milliseconds: 120));
      }
      if (mode == 'timeout_eval') {
        await Future<void>.delayed(const Duration(seconds: 5));
      }
      final steps = (msg['steps'] as List<dynamic>? ?? const []);
      final levelId = msg['levelId'];
      stdout.writeln(jsonEncode({
        'id': id,
        'ok': true,
        'packId': msg['packId'],
        'worldId': msg['worldId'],
        'levelId': levelId,
        'initial': {'objects': [], 'assumptions': [], 'goals': ['a = a']},
        'branches': {
          '': {
            'branchKey': '',
            'caseTag': '',
            'label': 'Main Goal',
            'initial': {'objects': [], 'assumptions': [], 'goals': ['a = a']},
            'current': {'objects': [], 'assumptions': [], 'goals': []},
            'solved': true,
          },
        },
        'stepSnapshots': {},
        'goals': [],
        'errors': [],
        'sorryCount': 0,
        'kernelVerified': steps.isNotEmpty,
        'leanSolved': steps.isNotEmpty,
        'solved': steps.isNotEmpty,
        'leanTheoremHeader': 'theorem L1 : a = a := by',
        'leanProofLines': ['  rfl'],
      }));
      await stdout.flush();
    }
  }
}
''';

LeanSetupConfig _dummyConfig() => const LeanSetupConfig(
      mode: BackendMode.local,
      elanHome: '',
      toolchainName: 'leanprover--lean4---v4.33.1',
      leanProjectDir: '',
      remoteUrl: '',
    );

void main() {
  late Directory tempDir;
  late String scriptPath;
  late String dartExe;

  setUpAll(() async {
    dartExe = _resolveDartExecutable();
    tempDir = await Directory.systemTemp.createTemp('ps_local_backend_');
    scriptPath = p.join(tempDir.path, 'mock_worker.dart');
    await File(scriptPath).writeAsString(_mockWorkerSource);
  });

  tearDownAll(() async {
    if (tempDir.existsSync()) {
      await tempDir.delete(recursive: true);
    }
  });

  group('LocalLeanBackend NDJSON framing, coalescing & lifecycle', () {
    test('completes handshake, ping, packs, and evalTree cleanly', () async {
      final backend = LocalLeanBackend(
        _dummyConfig(),
        executableOverride: dartExe,
        argumentsOverride: [scriptPath, 'normal'],
      );
      addTearDown(backend.dispose);

      final health = await backend.checkHealth();
      expect(health.ok, isTrue);
      expect(health.leanVersion, '4.33.1');

      final packs = await backend.fetchPacks();
      expect(packs.leanVersion, '4.33.1');

      final eval = await backend.evalTree(
        packId: 'nng4',
        worldId: 'tutorial',
        levelId: 1,
        steps: const [StepNode(uid: 's_1', kind: 'rfl')],
      );
      expect(eval.solved, isTrue);
      expect(eval.kernelVerified, isTrue);
    });

    test('coalesces queued eval requests while preserving ping/packs',
        () async {
      final backend = LocalLeanBackend(
        _dummyConfig(),
        executableOverride: dartExe,
        argumentsOverride: [scriptPath, 'slow_eval'],
      );
      addTearDown(backend.dispose);

      // Warm up process first
      expect((await backend.checkHealth()).ok, isTrue);

      // f1 becomes in-flight; f2 is queued then superseded by f3; ping stays uncoalesced
      final f1 = backend.evalTree(
        packId: 'nng4',
        worldId: 'tutorial',
        levelId: 1,
        steps: const [StepNode(uid: 's_1', kind: 'rfl')],
      );
      final f2 = backend.evalTree(
        packId: 'nng4',
        worldId: 'tutorial',
        levelId: 2,
        steps: const [StepNode(uid: 's_2', kind: 'rfl')],
      );
      final pingFuture = backend.checkHealth();
      final f3 = backend.evalTree(
        packId: 'nng4',
        worldId: 'tutorial',
        levelId: 3,
        steps: const [StepNode(uid: 's_3', kind: 'rfl')],
      );

      await expectLater(f2, throwsA(isA<SupersededEvalException>()));
      final res1 = await f1;
      final res3 = await f3;
      final pingRes = await pingFuture;
      expect(res1.levelId, 1);
      expect(res3.levelId, 3);
      expect(pingRes.ok, isTrue);
    });

    test('rejects >2 MiB stdout line cleanly without crashing test runner',
        () async {
      final backend = LocalLeanBackend(
        _dummyConfig(),
        executableOverride: dartExe,
        argumentsOverride: [scriptPath, 'huge_line'],
      );
      addTearDown(backend.dispose);

      expect((await backend.checkHealth()).ok, isTrue);
      await expectLater(
        backend.evalTree(
          packId: 'nng4',
          worldId: 'tutorial',
          levelId: 1,
          steps: const [StepNode(uid: 's_1', kind: 'rfl')],
        ),
        throwsA(
          isA<Exception>().having(
            (e) => e.toString(),
            'message',
            contains('2 MiB'),
          ),
        ),
      );
    });

    test(
        'enforces eval timeout and cleans up subprocess on dispose during startup',
        () async {
      final slowBackend = LocalLeanBackend(
        _dummyConfig(),
        executableOverride: dartExe,
        argumentsOverride: [scriptPath, 'timeout_eval'],
        evalTimeout: const Duration(milliseconds: 180),
      );
      addTearDown(slowBackend.dispose);

      expect((await slowBackend.checkHealth()).ok, isTrue);
      await expectLater(
        slowBackend.evalTree(
          packId: 'nng4',
          worldId: 'tutorial',
          levelId: 1,
          steps: const [StepNode(uid: 's_1', kind: 'rfl')],
        ),
        throwsA(isA<TimeoutException>()),
      );

      // Dispose while worker is stuck in startup handshake
      final hanging = LocalLeanBackend(
        _dummyConfig(),
        executableOverride: dartExe,
        argumentsOverride: [scriptPath, 'hang_startup'],
        startupTimeout: const Duration(seconds: 10),
      );
      final pendingHealth = hanging.checkHealth();
      await Future<void>.delayed(const Duration(milliseconds: 80));
      await hanging.dispose();
      final res = await pendingHealth;
      expect(res.ok, isFalse);
    });

    test(
        'triggers circuit breaker after 5 consecutive failures, captures stderr, and recovers via reset or cooldown',
        () async {
      final crashing = LocalLeanBackend(
        _dummyConfig(),
        executableOverride: dartExe,
        argumentsOverride: [scriptPath, 'crash_immediately'],
        circuitResetCooldown: const Duration(milliseconds: 60),
      );
      addTearDown(crashing.dispose);

      for (var i = 0; i < 5; i++) {
        final h = await crashing.checkHealth();
        expect(h.ok, isFalse);
        expect(h.detail, contains('simulated startup crash'));
      }
      expect(crashing.consecutiveFailures, 5);
      expect(crashing.isCircuitOpen, isTrue);

      final sixth = await crashing.checkHealth();
      expect(sixth.ok, isFalse);
      expect(sixth.detail, contains('crashed 5 times'));

      // Explicit reset clears the breaker immediately
      crashing.resetCircuitBreaker();
      expect(crashing.isCircuitOpen, isFalse);
      expect(crashing.consecutiveFailures, 0);

      // Re-trip breaker and verify half-open probe after cooldown
      for (var i = 0; i < 5; i++) {
        await crashing.checkHealth();
      }
      expect(crashing.isCircuitOpen, isTrue);
      await Future<void>.delayed(const Duration(milliseconds: 80));
      final probe = await crashing.checkHealth();
      expect(probe.ok, isFalse);
      // Cooldown allowed a real spawn attempt rather than returning open-breaker error
      expect(probe.detail, contains('simulated startup crash'));
    });

    test(
        'handles Main.lean empty-id framing errors immediately and ignores unsolicited null-id JSON',
        () async {
      final framingErrBackend = LocalLeanBackend(
        _dummyConfig(),
        executableOverride: dartExe,
        argumentsOverride: [scriptPath, 'empty_id_error'],
        evalTimeout: const Duration(seconds: 5),
      );
      addTearDown(framingErrBackend.dispose);

      final sw = Stopwatch()..start();
      await expectLater(
        framingErrBackend.evalTree(
          packId: 'nng4',
          worldId: 'tutorial',
          levelId: 1,
          steps: const [StepNode(uid: 's_1', kind: 'rfl')],
        ),
        throwsA(
          isA<Exception>().having(
            (e) => e.toString(),
            'message',
            contains('Invalid UTF-8'),
          ),
        ),
      );
      sw.stop();
      expect(sw.elapsedMilliseconds, lessThan(2500));

      final unsolicitedBackend = LocalLeanBackend(
        _dummyConfig(),
        executableOverride: dartExe,
        argumentsOverride: [scriptPath, 'unsolicited_null_id'],
      );
      addTearDown(unsolicitedBackend.dispose);

      final health = await unsolicitedBackend.checkHealth();
      expect(health.ok, isTrue);
      expect(health.leanVersion, '4.33.1');
    });

    test('serializes rapid stdin writes without StreamSink StateError',
        () async {
      final backend = LocalLeanBackend(
        _dummyConfig(),
        executableOverride: dartExe,
        argumentsOverride: [scriptPath, 'normal'],
      );
      addTearDown(backend.dispose);

      expect((await backend.checkHealth()).ok, isTrue);
      final results = await Future.wait([
        for (var i = 0; i < 20; i++) backend.checkHealth(),
      ]);
      expect(results.every((h) => h.ok), isTrue);
    });

    test('fails queued completers cleanly when timeout opens circuit breaker',
        () async {
      final backend = LocalLeanBackend(
        _dummyConfig(),
        executableOverride: dartExe,
        argumentsOverride: [scriptPath, 'timeout_eval'],
        evalTimeout: const Duration(milliseconds: 120),
      );
      addTearDown(backend.dispose);

      // Burn 4 timeouts first so the 5th opens the circuit breaker
      for (var i = 0; i < 4; i++) {
        await expectLater(
          backend.evalTree(
            packId: 'nng4',
            worldId: 'tutorial',
            levelId: 1,
            steps: const [StepNode(uid: 's_1', kind: 'rfl')],
          ),
          throwsA(isA<TimeoutException>()),
        );
      }
      expect(backend.consecutiveFailures, 4);

      // 5th eval starts & times out while a queued packs request sits in _queue
      final fifthEval = backend.evalTree(
        packId: 'nng4',
        worldId: 'tutorial',
        levelId: 1,
        steps: const [StepNode(uid: 's_1', kind: 'rfl')],
      );
      final queuedPacks = backend.fetchPacks();

      final fifthExpect =
          expectLater(fifthEval, throwsA(isA<TimeoutException>()));
      final queuedExpect = expectLater(
        queuedPacks.timeout(const Duration(seconds: 2)),
        throwsA(isA<Exception>()),
      );
      await Future.wait([fifthExpect, queuedExpect]);
      expect(backend.isCircuitOpen, isTrue);
    });

    test(
        'toolchain sorting satisfies strict weak ordering and explicit overrides do not fall back',
        () async {
      final sorted = sortToolchainsForTesting(
        const [
          'leanprover--lean4---v4.33.1-rc1',
          'custom--lean4---v4.33.1',
          'leanprover--lean4---v4.33.1',
          'leanprover--lean4---v4.30.0',
          'leanprover--lean4---v4.33.1-alt',
        ],
        'leanprover--lean4---v4.33.1',
      );
      expect(sorted.first, 'leanprover--lean4---v4.33.1');
      expect(sorted.last, 'leanprover--lean4---v4.30.0');

      final missingDir = p.join(tempDir.path, 'does_not_exist_anywhere');
      final det = await detectLocalLeanEnvImpl(
        overrideElanHome: missingDir,
        overrideProjectDir: missingDir,
      );
      expect(det.detectedElanHomes, isEmpty);
      expect(det.detectedProjectDir, isEmpty);
    });

    test(
        'detects bundled lean/sysroot and configures process env without elanHome or duplicate PATH',
        () async {
      final bundleRoot =
          await Directory.systemTemp.createTemp('ps_bundled_sysroot_');
      addTearDown(() async {
        if (bundleRoot.existsSync()) {
          await bundleRoot.delete(recursive: true);
        }
      });

      final leanDir = Directory(p.join(bundleRoot.path, 'lean'));
      final sysrootDir = Directory(p.join(leanDir.path, 'sysroot'));
      final sysrootLibLean = Directory(p.join(sysrootDir.path, 'lib', 'lean'));
      final sysrootBin = Directory(p.join(sysrootDir.path, 'bin'));
      final engineBinDir =
          Directory(p.join(leanDir.path, '.lake', 'build', 'bin'));
      await sysrootLibLean.create(recursive: true);
      await sysrootBin.create(recursive: true);
      await engineBinDir.create(recursive: true);
      await File(p.join(leanDir.path, 'lakefile.toml'))
          .writeAsString('name = "proofscratch"\n');
      await File(p.join(leanDir.path, 'lean-toolchain'))
          .writeAsString('leanprover/lean4:v4.33.1\n');
      final exeName = Platform.isWindows
          ? 'proofscratch-engine.exe'
          : 'proofscratch-engine';
      await File(p.join(engineBinDir.path, exeName)).writeAsString('');

      final detected = await detectLocalLeanEnvImpl(
        overrideElanHome: p.join(bundleRoot.path, 'nonexistent_elan'),
        overrideProjectDir: leanDir.path,
      );
      expect(detected.supportsLocal, isTrue);
      expect(detected.hasBundledSysroot, isTrue);
      expect(detected.engineBuilt, isTrue);
      expect(detected.detectedElanHomes, isEmpty);
      expect(detected.summary, 'Bundled Lean 4 engine ready.');

      final env = buildLeanProcessEnvForTesting(
        LeanSetupConfig(
          mode: BackendMode.local,
          elanHome: '',
          toolchainName: 'leanprover--lean4---v4.33.1',
          leanProjectDir: leanDir.path,
          remoteUrl: '',
        ),
      );
      expect(env['LEAN_SYSROOT'], p.canonicalize(sysrootDir.path));
      expect(
        env['LEAN_PATH'],
        contains(p.canonicalize(sysrootLibLean.path)),
      );
      if (Platform.isWindows) {
        final pathEntries =
            env.entries.where((e) => e.key.toLowerCase() == 'path').toList();
        expect(pathEntries.length, 1);
        expect(pathEntries.single.value,
            contains(p.canonicalize(sysrootBin.path)));
      } else if (Platform.isLinux) {
        expect(
          env['LD_LIBRARY_PATH'],
          contains(p.canonicalize(sysrootLibLean.path)),
        );
      } else if (Platform.isMacOS) {
        expect(
          env['DYLD_LIBRARY_PATH'],
          contains(p.canonicalize(sysrootLibLean.path)),
        );
      }
    });
  });
}
