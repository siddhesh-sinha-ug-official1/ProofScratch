import '../models/game_models.dart';

/// Pure campaign DAG unlock & progress calculations.
class CampaignProgress {
  const CampaignProgress._();

  static bool isWorldUnlocked(
    GamePack pack,
    WorldMeta world, {
    required Set<String> solvedKeys,
    required bool sandboxMode,
  }) {
    if (sandboxMode || world.requires.isEmpty) return true;
    for (final reqId in world.requires) {
      WorldMeta? reqWorld;
      for (final w in pack.worlds) {
        if (w.id == reqId) {
          reqWorld = w;
          break;
        }
      }
      if (reqWorld == null) return false;
      final allSolved = reqWorld.levels.every(
        (lv) => solvedKeys.contains(lv.storageKey),
      );
      if (!allSolved) return false;
    }
    return true;
  }

  static LevelMeta? previousLevel(WorldMeta world, int levelId) {
    final idx = world.levels.indexWhere((lv) => lv.id == levelId);
    if (idx <= 0) return null;
    return world.levels[idx - 1];
  }

  static bool isLevelUnlocked(
    WorldMeta world,
    int levelId, {
    required Set<String> solvedKeys,
    required bool sandboxMode,
  }) {
    if (sandboxMode) return true;
    final idx = world.levels.indexWhere((lv) => lv.id == levelId);
    if (idx < 0) return false;
    if (idx == 0) return true;
    return solvedKeys.contains(world.levels[idx - 1].storageKey);
  }

  static int solvedInPack(GamePack pack, Set<String> solvedKeys) {
    var count = 0;
    for (final w in pack.worlds) {
      for (final lv in w.levels) {
        if (solvedKeys.contains(lv.storageKey)) count++;
      }
    }
    return count;
  }

  static int solvedInWorld(WorldMeta world, Set<String> solvedKeys) =>
      world.levels.where((lv) => solvedKeys.contains(lv.storageKey)).length;

  static int totalSolvedCount(List<GamePack> packs, Set<String> solvedKeys) =>
      packs.fold(0, (s, p) => s + solvedInPack(p, solvedKeys));
}
