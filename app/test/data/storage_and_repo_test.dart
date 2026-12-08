import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:proofscratch_app/data/repositories/proof_repository.dart';
import 'package:proofscratch_app/data/services/proof_backend.dart';
import 'package:proofscratch_app/data/services/storage_service.dart';
import 'package:proofscratch_app/data/services/storage_service_io.dart';
import 'package:proofscratch_app/domain/models/backend_config.dart';
import 'package:proofscratch_app/domain/models/game_models.dart';
import 'package:proofscratch_app/domain/models/step_node.dart';

class _CountingStorage implements StorageService {
  Map<String, dynamic> data = <String, dynamic>{};
  int saveCalls = 0;

  @override
  Future<StorageLoadResult> loadState() async =>
      StorageLoadResult(Map<String, dynamic>.from(data));

  @override
  Future<void> saveState(Map<String, dynamic> state) async {
    saveCalls++;
    data = Map<String, dynamic>.from(state);
  }
}

class _NoopBackend implements ProofBackend {
  @override
  Future<BackendHealth> checkHealth() async => const BackendHealth(
        ok: true,
        leanVersion: '4.33.1',
        detail: 'noop',
      );

  @override
  Future<PacksResponse> fetchPacks() async =>
      const PacksResponse(leanVersion: '4.33.1', packs: []);

  @override
  Future<EvalResponse> evalTree({
    required String packId,
    required String worldId,
    required int levelId,
    required List<StepNode> steps,
  }) {
    throw UnimplementedError();
  }

  @override
  Future<void> dispose() async {}
}

void main() {
  group('IoStorageService atomic persistence & corruption recovery', () {
    test('writes state.json atomically without leaving temp files', () async {
      final tempDir = await Directory.systemTemp.createTemp('ps_storage_');
      addTearDown(() async {
        if (tempDir.existsSync()) await tempDir.delete(recursive: true);
      });

      final storage = IoStorageService(directoryOverride: tempDir);
      await storage.saveState({
        'sandboxMode': true,
        'solvedKeys': ['nng4/tutorial/1'],
      });

      final files = tempDir.listSync().map((e) => p.basename(e.path)).toList();
      expect(files, ['state.json']);

      final loaded = await storage.loadState();
      expect(loaded.recoveredFromCorruption, isFalse);
      expect(loaded.data['sandboxMode'], isTrue);
      expect(loaded.data['solvedKeys'], ['nng4/tutorial/1']);
    });

    test('backs up corrupt JSON to .bak and flags recoveredFromCorruption',
        () async {
      final tempDir = await Directory.systemTemp.createTemp('ps_corrupt_');
      addTearDown(() async {
        if (tempDir.existsSync()) await tempDir.delete(recursive: true);
      });

      final stateFile = File(p.join(tempDir.path, 'state.json'));
      await stateFile.writeAsString('{broken json!!!');

      final storage = IoStorageService(directoryOverride: tempDir);
      final loaded = await storage.loadState();

      expect(loaded.recoveredFromCorruption, isTrue);
      expect(loaded.data, isEmpty);

      final names = tempDir.listSync().map((e) => p.basename(e.path)).toList();
      expect(
        names.any(
            (n) => n.startsWith('state.json.corrupt.') && n.endsWith('.bak')),
        isTrue,
      );
      expect(stateFile.existsSync(), isFalse);
    });

    test('treats empty state.json as clean empty without corrupt backup',
        () async {
      final tempDir = await Directory.systemTemp.createTemp('ps_empty_');
      addTearDown(() async {
        if (tempDir.existsSync()) await tempDir.delete(recursive: true);
      });

      final stateFile = File(p.join(tempDir.path, 'state.json'));
      await stateFile.writeAsString('   \n  ');

      final storage = IoStorageService(directoryOverride: tempDir);
      final loaded = await storage.loadState();

      expect(loaded.recoveredFromCorruption, isFalse);
      expect(loaded.data, isEmpty);
      expect(stateFile.existsSync(), isTrue);
      final names = tempDir.listSync().map((e) => p.basename(e.path)).toList();
      expect(names, const ['state.json']);
    });

    test(
        'does NOT rename state.json on FileSystemException and surfaces save errors via callback',
        () async {
      final tempDir = await Directory.systemTemp.createTemp('ps_fserr_');
      addTearDown(() async {
        if (tempDir.existsSync()) await tempDir.delete(recursive: true);
      });

      // Create a directory named state.json so readAsString throws FileSystemException
      final dirAsFile = Directory(p.join(tempDir.path, 'state.json'));
      await dirAsFile.create();

      String? capturedSaveError;
      final storage = IoStorageService(
        directoryOverride: tempDir,
        onSaveError: (msg) => capturedSaveError = msg,
      );
      final loaded = await storage.loadState();
      expect(loaded.recoveredFromCorruption, isFalse);
      expect(loaded.data, isEmpty);
      expect(dirAsFile.existsSync(), isTrue);
      final names = tempDir.listSync().map((e) => p.basename(e.path)).toList();
      expect(names.any((n) => n.contains('.corrupt.')), isFalse);

      // Attempting to save over a directory triggers non-throwing save warning
      await storage.saveState({'sandboxMode': true});
      expect(capturedSaveError, isNotNull);
      expect(storage.lastSaveError, equals(capturedSaveError));
    });
  });

  group('ProofRepository serialized _writeChain & corruption forwarding', () {
    test(
        'serializes concurrent saveProof / markSolved / sandbox writes cleanly',
        () async {
      final tempDir = await Directory.systemTemp.createTemp('ps_repo_');
      addTearDown(() async {
        if (tempDir.existsSync()) await tempDir.delete(recursive: true);
      });

      final storage = IoStorageService(directoryOverride: tempDir);
      final repo = ProofRepository(
        storage: storage,
        overrideBackend: _NoopBackend(),
        envDetector: ({overrideElanHome, overrideProjectDir}) async =>
            const DetectedLeanEnv(
          supportsLocal: false,
          detectedElanHomes: [],
          detectedToolchains: [],
          detectedProjectDir: '',
          engineBuilt: false,
          summary: 'test',
        ),
      );
      await repo.initialize();

      // Fire concurrent mutations without awaiting between them
      await Future.wait([
        repo.saveProof('nng4/tutorial/1', const [
          StepNode(uid: 's_1', kind: 'rfl'),
        ]),
        repo.markSolved('nng4/tutorial/1'),
        repo.setSandboxMode(true),
        repo.saveProof('nng4/tutorial/2', const [
          StepNode(uid: 's_2', kind: 'rw', rule: 'add_zero'),
        ]),
        repo.markSolved('nng4/tutorial/2'),
      ]);

      final reload = await storage.loadState();
      expect(reload.recoveredFromCorruption, isFalse);
      expect(reload.data['sandboxMode'], isTrue);
      expect(
        Set<String>.from(reload.data['solvedKeys'] as List<dynamic>),
        {'nng4/tutorial/1', 'nng4/tutorial/2'},
      );
      final savedProofs = reload.data['proofs'] as Map<String, dynamic>;
      expect(savedProofs.keys,
          containsAll(['nng4/tutorial/1', 'nng4/tutorial/2']));
      await repo.dispose();
    });

    test('surfaces recoveredFromCorruption when booting from corrupt disk file',
        () async {
      final tempDir = await Directory.systemTemp.createTemp('ps_repo_corrupt_');
      addTearDown(() async {
        if (tempDir.existsSync()) await tempDir.delete(recursive: true);
      });
      await File(p.join(tempDir.path, 'state.json')).writeAsString('NOT_JSON');

      final repo = ProofRepository(
        storage: IoStorageService(directoryOverride: tempDir),
        overrideBackend: _NoopBackend(),
        envDetector: ({overrideElanHome, overrideProjectDir}) async =>
            const DetectedLeanEnv(
          supportsLocal: false,
          detectedElanHomes: [],
          detectedToolchains: [],
          detectedProjectDir: '',
          engineBuilt: false,
          summary: 'test',
        ),
      );
      await repo.initialize();
      expect(repo.recoveredFromCorruption, isTrue);
      await repo.dispose();
    });

    test(
        'initialize never throws on invalid persisted remoteUrl (lands in setup)',
        () async {
      final tempDir = await Directory.systemTemp.createTemp('ps_repo_badurl_');
      addTearDown(() async {
        if (tempDir.existsSync()) await tempDir.delete(recursive: true);
      });
      await File(p.join(tempDir.path, 'state.json')).writeAsString(
        '{"config":{"mode":"remote","remoteUrl":"http://public.example.com"}}',
      );

      final repo = ProofRepository(
        storage: IoStorageService(directoryOverride: tempDir),
        envDetector: ({overrideElanHome, overrideProjectDir}) async =>
            const DetectedLeanEnv(
          supportsLocal: false,
          detectedElanHomes: [],
          detectedToolchains: [],
          detectedProjectDir: '',
          engineBuilt: false,
          summary: 'test',
        ),
      );
      await repo.initialize();
      final health = await repo.checkHealth();
      expect(health.ok, isFalse);
      expect(health.leanVersion, 'error');
      await repo.dispose();
    });

    test(
        'initialize seeds TreeOps UID counter past persisted proofs and updateConfig rolls back on invalid URL',
        () async {
      TreeOps.resetUidCounterForTesting();
      final storage = _CountingStorage()
        ..data = <String, dynamic>{
          'proofs': <String, dynamic>{
            'nng4/tutorial/1': [
              {
                'uid': 's_12',
                'kind': 'induction',
                'target': 'n',
                'branches': [
                  [
                    {'uid': 's_47', 'kind': 'rfl'},
                  ],
                  <dynamic>[],
                ],
              },
            ],
          },
          'config': <String, dynamic>{
            'mode': 'remote',
            'remoteUrl': 'http://127.0.0.1:4317',
          },
        };

      final repo = ProofRepository(
        storage: storage,
        envDetector: ({overrideElanHome, overrideProjectDir}) async =>
            const DetectedLeanEnv(
          supportsLocal: false,
          detectedElanHomes: [],
          detectedToolchains: [],
          detectedProjectDir: '',
          engineBuilt: false,
          summary: 'test',
        ),
      );
      addTearDown(repo.dispose);

      await repo.initialize();
      expect(TreeOps.nextUid(), 's_48');

      final originalConfig = repo.config!;
      expect(originalConfig.remoteUrl, 'http://127.0.0.1:4317');

      // Invalid URL must throw BEFORE mutating config or destroying working backend
      await expectLater(
        repo.updateConfig(
          originalConfig.copyWith(remoteUrl: 'javascript:80'),
        ),
        throwsFormatException,
      );
      expect(repo.config!.remoteUrl, 'http://127.0.0.1:4317');

      // saveProofAndMarkSolved writes both proof & solved key in ONE persist call
      final savesBefore = storage.saveCalls;
      await repo.saveProofAndMarkSolved(
        'nng4/tutorial/2',
        const [StepNode(uid: 's_49', kind: 'rfl')],
        solved: true,
      );
      expect(storage.saveCalls, savesBefore + 1);
      expect(repo.solvedKeys, contains('nng4/tutorial/2'));
      expect(repo.getSavedProof('nng4/tutorial/2').length, 1);
      expect(jsonEncode(storage.data), contains('nng4/tutorial/2'));
    });
  });
}
