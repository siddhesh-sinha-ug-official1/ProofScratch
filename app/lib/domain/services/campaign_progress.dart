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
      if (reqWorld == null) continue;
      final allSolved = reqWorld.levels.every(
        (lv) => solvedKeys.contains(lv.storageKey),
      );
      if (!allSolved) return false;
    }
    return true;
  }

  static bool isLevelUnlocked(
    WorldMeta world,
    int levelId, {
    required Set<String> solvedKeys,
    required bool sandboxMode,
  }) {
    if (sandboxMode || levelId <= 1) return true;
    LevelMeta? prev;
    for (final lv in world.levels) {
      if (lv.id == levelId - 1) {
        prev = lv;
        break;
      }
    }
    if (prev == null) return true;
    return solvedKeys.contains(prev.storageKey);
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
