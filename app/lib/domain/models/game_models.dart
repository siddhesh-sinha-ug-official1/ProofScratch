import '../../core/app_config.dart';

String _reqStr(Map<String, dynamic> json, String key, {String? fallback}) {
  final v = json[key];
  if (v is String) return v;
  if (v == null && fallback != null) return fallback;
  throw FormatException('Expected string "$key", got ${v.runtimeType}');
}

String? _optStr(Map<String, dynamic> json, String key) {
  final v = json[key];
  if (v == null) return null;
  if (v is String) return v;
  throw FormatException(
      'Expected nullable string "$key", got ${v.runtimeType}');
}

int _reqInt(Map<String, dynamic> json, String key, {int? fallback}) {
  final v = json[key];
  if (v is int) return v;
  if (v is num && v == v.toInt()) return v.toInt();
  if (v == null && fallback != null) return fallback;
  throw FormatException('Expected integer "$key", got ${v.runtimeType}');
}

List<String> _parseStringList(Object? raw, String field) {
  if (raw == null) return const [];
  if (raw is! List<dynamic>) {
    throw FormatException(
        'Expected string list "$field", got ${raw.runtimeType}');
  }
  final out = <String>[];
  for (final item in raw) {
    if (item is! String) {
      throw FormatException(
        'Expected string item in "$field", got ${item.runtimeType}',
      );
    }
    out.add(item);
  }
  return out;
}

List<T> _parseMapList<T>(
  Object? raw,
  T Function(Map<String, dynamic>) fromJson,
) {
  if (raw == null) return <T>[];
  if (raw is! List<dynamic>) {
    throw FormatException('Expected JSON array, got ${raw.runtimeType}');
  }
  final out = <T>[];
  for (final item in raw) {
    if (item is! Map<String, dynamic>) {
      throw FormatException(
          'Expected JSON object item, got ${item.runtimeType}');
    }
    out.add(fromJson(item));
  }
  return out;
}

class ObjectItem {
  const ObjectItem({required this.name, required this.type});

  final String name;
  final String type;

  factory ObjectItem.fromJson(Map<String, dynamic> json) => ObjectItem(
        name: _reqStr(json, 'name', fallback: ''),
        type: _reqStr(json, 'type', fallback: ''),
      );
}

class AssumptionItem {
  const AssumptionItem({required this.name, required this.prop});

  final String name;
  final String prop;

  factory AssumptionItem.fromJson(Map<String, dynamic> json) => AssumptionItem(
        name: _reqStr(json, 'name', fallback: ''),
        prop: _reqStr(json, 'prop', fallback: ''),
      );
}

class StateSnapshot {
  const StateSnapshot({
    required this.objects,
    required this.assumptions,
    required this.goals,
  });

  static const empty = StateSnapshot(objects: [], assumptions: [], goals: []);

  final List<ObjectItem> objects;
  final List<AssumptionItem> assumptions;
  final List<String> goals;

  factory StateSnapshot.fromJson(Map<String, dynamic> json) => StateSnapshot(
        objects: _parseMapList(json['objects'], ObjectItem.fromJson),
        assumptions:
            _parseMapList(json['assumptions'], AssumptionItem.fromJson),
        goals: _parseStringList(json['goals'], 'goals'),
      );
}

class TreeError {
  const TreeError({
    required this.stepKey,
    required this.branchKey,
    required this.stepIndex,
    required this.friendly,
    required this.leanMessage,
  });

  final String stepKey;
  final String branchKey;
  final int stepIndex;
  final String friendly;
  final String leanMessage;

  factory TreeError.fromJson(Map<String, dynamic> json) => TreeError(
        stepKey: _reqStr(json, 'stepKey', fallback: ''),
        branchKey: _reqStr(json, 'branchKey', fallback: ''),
        stepIndex: _reqInt(json, 'stepIndex', fallback: 0),
        friendly: _reqStr(json, 'friendly', fallback: ''),
        leanMessage: _reqStr(json, 'leanMessage', fallback: ''),
      );
}

class BranchState {
  const BranchState({
    required this.branchKey,
    required this.caseTag,
    required this.label,
    required this.initial,
    required this.current,
    required this.prevGoal,
    required this.solved,
    required this.error,
  });

  final String branchKey;
  final String caseTag;
  final String label;
  final StateSnapshot initial;
  final StateSnapshot current;
  final String? prevGoal;
  final bool solved;
  final TreeError? error;

  factory BranchState.fromJson(Map<String, dynamic> json) {
    final initRaw = json['initial'];
    final curRaw = json['current'];
    final errRaw = json['error'];
    if (initRaw != null && initRaw is! Map<String, dynamic>) {
      throw const FormatException('BranchState.initial must be a JSON object');
    }
    if (curRaw != null && curRaw is! Map<String, dynamic>) {
      throw const FormatException('BranchState.current must be a JSON object');
    }
    if (errRaw != null && errRaw is! Map<String, dynamic>) {
      throw const FormatException(
        'BranchState.error must be a JSON object or null',
      );
    }
    return BranchState(
      branchKey: _reqStr(json, 'branchKey', fallback: ''),
      caseTag: _reqStr(json, 'caseTag', fallback: ''),
      label: _reqStr(json, 'label', fallback: 'Main Goal'),
      initial: initRaw is Map<String, dynamic>
          ? StateSnapshot.fromJson(initRaw)
          : StateSnapshot.empty,
      current: curRaw is Map<String, dynamic>
          ? StateSnapshot.fromJson(curRaw)
          : StateSnapshot.empty,
      prevGoal: _optStr(json, 'prevGoal'),
      solved: json['solved'] == true,
      error: errRaw is Map<String, dynamic> ? TreeError.fromJson(errRaw) : null,
    );
  }
}

class StepSnap {
  const StepSnap({
    required this.stepKey,
    required this.stepIndex,
    required this.leanLine,
    this.comment,
    required this.childBranchKeys,
    required this.state,
  });

  final String stepKey;
  final int stepIndex;
  final String leanLine;
  final String? comment;
  final List<String> childBranchKeys;
  final StateSnapshot state;

  factory StepSnap.fromJson(Map<String, dynamic> json) => StepSnap(
        stepKey: _reqStr(json, 'stepKey', fallback: ''),
        stepIndex: _reqInt(json, 'stepIndex', fallback: 0),
        leanLine: _reqStr(json, 'leanLine', fallback: ''),
        comment: _optStr(json, 'comment'),
        childBranchKeys:
            _parseStringList(json['childBranchKeys'], 'childBranchKeys'),
        state: StateSnapshot.fromJson(json),
      );
}

class RuleMeta {
  const RuleMeta({
    required this.id,
    required this.label,
    required this.statement,
    required this.arity,
    required this.category,
  });

  final String id;
  final String label;
  final String statement;
  final int arity;
  final String category;

  factory RuleMeta.fromJson(Map<String, dynamic> json) => RuleMeta(
        id: _reqStr(json, 'id', fallback: ''),
        label: _reqStr(json, 'label', fallback: ''),
        statement: _reqStr(json, 'statement', fallback: ''),
        arity: _reqInt(json, 'arity', fallback: 0),
        category: _reqStr(json, 'category', fallback: 'theorem'),
      );
}

class LevelMeta {
  const LevelMeta({
    required this.packId,
    required this.worldId,
    required this.id,
    required this.slug,
    required this.title,
    required this.subtitle,
    required this.isBoss,
    required this.allowedTactics,
    required this.allowedRules,
    required this.allowReverse,
    required this.allowArgs,
    required this.allowAtHyp,
    required this.allowOcc,
    required this.requireReverse,
    required this.requireArg,
    required this.unlockBanner,
    required this.hint,
    required this.leanTheoremHeader,
    required this.initial,
  });

  final String packId;
  final String worldId;
  final int id;
  final String slug;
  final String title;
  final String subtitle;
  final bool isBoss;
  final List<String> allowedTactics;
  final List<String> allowedRules;
  final bool allowReverse;
  final bool allowArgs;
  final bool allowAtHyp;
  final bool allowOcc;
  final bool requireReverse;
  final bool requireArg;
  final String unlockBanner;
  final String hint;
  final String leanTheoremHeader;
  final StateSnapshot initial;

  String get storageKey => '$packId/$worldId/$id';

  factory LevelMeta.fromJson(Map<String, dynamic> json) {
    final id = _reqInt(json, 'id');
    final initRaw = json['initial'];
    if (initRaw != null && initRaw is! Map<String, dynamic>) {
      throw const FormatException('LevelMeta.initial must be a JSON object');
    }
    return LevelMeta(
      packId: _reqStr(json, 'packId', fallback: 'nng4'),
      worldId: _reqStr(json, 'worldId', fallback: 'tutorial'),
      id: id,
      slug: _reqStr(json, 'slug', fallback: 'L$id'),
      title: _reqStr(json, 'title', fallback: ''),
      subtitle: _reqStr(json, 'subtitle', fallback: ''),
      isBoss: json['isBoss'] == true,
      allowedTactics:
          _parseStringList(json['allowedTactics'], 'allowedTactics'),
      allowedRules: _parseStringList(json['allowedRules'], 'allowedRules'),
      allowReverse: json['allowReverse'] == true,
      allowArgs: json['allowArgs'] == true,
      allowAtHyp: json['allowAtHyp'] == true,
      allowOcc: json['allowOcc'] == true,
      requireReverse: json['requireReverse'] == true,
      requireArg: json['requireArg'] == true,
      unlockBanner: _reqStr(json, 'unlockBanner', fallback: ''),
      hint: _reqStr(json, 'hint', fallback: ''),
      leanTheoremHeader: _reqStr(json, 'leanTheoremHeader', fallback: ''),
      initial: initRaw is Map<String, dynamic>
          ? StateSnapshot.fromJson(initRaw)
          : StateSnapshot.empty,
    );
  }
}

class WorldMeta {
  const WorldMeta({
    required this.id,
    required this.title,
    required this.shortTitle,
    required this.description,
    required this.icon,
    required this.tier,
    required this.requires,
    required this.levels,
  });

  final String id;
  final String title;
  final String shortTitle;
  final String description;
  final String icon;
  final int tier;
  final List<String> requires;
  final List<LevelMeta> levels;

  factory WorldMeta.fromJson(Map<String, dynamic> json) => WorldMeta(
        id: _reqStr(json, 'id'),
        title: _reqStr(json, 'title', fallback: ''),
        shortTitle: _reqStr(json, 'shortTitle', fallback: ''),
        description: _reqStr(json, 'description', fallback: ''),
        icon: _reqStr(json, 'icon', fallback: '🧩'),
        tier: _reqInt(json, 'tier', fallback: 0),
        requires: _parseStringList(json['requires'], 'requires'),
        levels: _parseMapList(json['levels'], LevelMeta.fromJson),
      );
}

class GamePack {
  const GamePack({
    required this.id,
    required this.title,
    required this.subtitle,
    this.openNamespaces = const [],
    required this.operators,
    required this.rules,
    required this.worlds,
  });

  final String id;
  final String title;
  final String subtitle;
  final List<String> openNamespaces;
  final List<String> operators;
  final List<RuleMeta> rules;
  final List<WorldMeta> worlds;

  int get totalLevels => worlds.fold(0, (s, w) => s + w.levels.length);

  String worldTitleForId(String worldId) {
    for (final w in worlds) {
      if (w.id == worldId) return w.title;
    }
    return worldId;
  }

  factory GamePack.fromJson(Map<String, dynamic> json) => GamePack(
        id: _reqStr(json, 'id'),
        title: _reqStr(json, 'title', fallback: ''),
        subtitle: _reqStr(json, 'subtitle', fallback: ''),
        openNamespaces:
            _parseStringList(json['openNamespaces'], 'openNamespaces'),
        operators: _parseStringList(json['operators'], 'operators'),
        rules: _parseMapList(json['rules'], RuleMeta.fromJson),
        worlds: _parseMapList(json['worlds'], WorldMeta.fromJson),
      );
}

class PacksResponse {
  const PacksResponse({
    required this.leanVersion,
    required this.packs,
  });

  final String leanVersion;
  final List<GamePack> packs;

  factory PacksResponse.fromJson(Map<String, dynamic> json) {
    if (json['packs'] is! List<dynamic>) {
      throw const FormatException('PacksResponse missing packs array.');
    }
    return PacksResponse(
      leanVersion: _reqStr(json, 'leanVersion', fallback: kLeanExpectedVersion),
      packs: _parseMapList(json['packs'], GamePack.fromJson),
    );
  }
}

class EvalResponse {
  const EvalResponse({
    required this.ok,
    required this.packId,
    required this.worldId,
    required this.levelId,
    required this.initial,
    required this.branches,
    required this.stepSnapshots,
    required this.goals,
    required this.errors,
    required this.sorryCount,
    required this.kernelVerified,
    required this.leanSolved,
    required this.solved,
    required this.masteryNudge,
    required this.leanTheoremHeader,
    required this.leanProofLines,
  });

  final bool ok;
  final String packId;
  final String worldId;
  final int levelId;
  final StateSnapshot initial;
  final Map<String, BranchState> branches;
  final Map<String, StepSnap> stepSnapshots;
  final List<String> goals;
  final List<TreeError> errors;
  final int sorryCount;
  final bool kernelVerified;
  final bool leanSolved;
  final bool solved;
  final String? masteryNudge;
  final String leanTheoremHeader;
  final List<String> leanProofLines;

  TreeError? get firstError => errors.isEmpty ? null : errors.first;

  factory EvalResponse.initialFromLevel(LevelMeta lv) => EvalResponse(
        ok: true,
        packId: lv.packId,
        worldId: lv.worldId,
        levelId: lv.id,
        initial: lv.initial,
        branches: {
          '': BranchState(
            branchKey: '',
            caseTag: 'root',
            label: 'Main Goal',
            initial: lv.initial,
            current: lv.initial,
            prevGoal: null,
            solved: false,
            error: null,
          ),
        },
        stepSnapshots: const {},
        goals: lv.initial.goals,
        errors: const [],
        sorryCount: 0,
        kernelVerified: false,
        leanSolved: false,
        solved: false,
        masteryNudge: null,
        leanTheoremHeader: lv.leanTheoremHeader,
        leanProofLines: const [],
      );

  factory EvalResponse.fromJson(Map<String, dynamic> json) {
    final rawBranches = json['branches'];
    if (rawBranches != null && rawBranches is! Map<String, dynamic>) {
      throw const FormatException(
          'EvalResponse.branches must be a JSON object');
    }
    final branches = <String, BranchState>{};
    if (rawBranches is Map<String, dynamic>) {
      for (final MapEntry(:key, :value) in rawBranches.entries) {
        if (value is! Map<String, dynamic>) {
          throw FormatException('Branch "$key" must be a JSON object');
        }
        branches[key] = BranchState.fromJson(value);
      }
    }

    final rawSnaps = json['stepSnapshots'];
    if (rawSnaps != null && rawSnaps is! Map<String, dynamic>) {
      throw const FormatException(
        'EvalResponse.stepSnapshots must be a JSON object',
      );
    }
    final stepSnapshots = <String, StepSnap>{};
    if (rawSnaps is Map<String, dynamic>) {
      for (final MapEntry(:key, :value) in rawSnaps.entries) {
        if (value is! Map<String, dynamic>) {
          throw FormatException('StepSnap "$key" must be a JSON object');
        }
        stepSnapshots[key] = StepSnap.fromJson(value);
      }
    }

    final initRaw = json['initial'];
    if (initRaw != null && initRaw is! Map<String, dynamic>) {
      throw const FormatException('EvalResponse.initial must be a JSON object');
    }

    return EvalResponse(
      ok: json['ok'] == true,
      packId: _reqStr(json, 'packId', fallback: 'nng4'),
      worldId: _reqStr(json, 'worldId', fallback: 'tutorial'),
      levelId: _reqInt(json, 'levelId', fallback: 1),
      initial: initRaw is Map<String, dynamic>
          ? StateSnapshot.fromJson(initRaw)
          : StateSnapshot.empty,
      branches: branches,
      stepSnapshots: stepSnapshots,
      goals: _parseStringList(json['goals'], 'goals'),
      errors: _parseMapList(json['errors'], TreeError.fromJson),
      sorryCount: _reqInt(json, 'sorryCount', fallback: 0),
      kernelVerified: json['kernelVerified'] == true,
      leanSolved: json['leanSolved'] == true,
      solved: json['solved'] == true,
      masteryNudge: _optStr(json, 'masteryNudge'),
      leanTheoremHeader: _reqStr(json, 'leanTheoremHeader', fallback: ''),
      leanProofLines:
          _parseStringList(json['leanProofLines'], 'leanProofLines'),
    );
  }
}
