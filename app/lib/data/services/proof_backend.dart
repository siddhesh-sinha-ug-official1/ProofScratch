import '../../domain/models/backend_config.dart';
import '../../domain/models/game_models.dart';
import '../../domain/models/step_node.dart';

/// Thrown when an in-flight or queued evaluation is superseded by a newer one.
class SupersededEvalException implements Exception {
  const SupersededEvalException();

  @override
  String toString() => 'SupersededEvalException';
}

abstract class ProofBackend {
  Future<BackendHealth> checkHealth();
  Future<PacksResponse> fetchPacks();
  Future<EvalResponse> evalTree({
    required String packId,
    required String worldId,
    required int levelId,
    required List<StepNode> steps,
  });
  Future<void> dispose();
}
