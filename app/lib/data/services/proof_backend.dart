import '../../domain/models/backend_config.dart';
import '../../domain/models/game_models.dart';
import '../../domain/models/step_node.dart';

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
