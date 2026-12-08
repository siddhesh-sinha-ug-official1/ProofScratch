import 'safe_term.dart';
import 'tree_ops.dart';

export 'safe_term.dart';
export 'tree_ops.dart';

/// Exact 1-to-1 registry of the 18 tactics implemented in Lean's `Engine.Evaluator`.
enum TacticKind {
  rfl('rfl'),
  rw('rw'),
  induction('induction'),
  cases('cases'),
  constructor('constructor'),
  intro('intro'),
  exact('exact'),
  apply('apply'),
  use('use'),
  have('have'),
  left('left'),
  right('right'),
  symm('symm'),
  simpAdd('simp_add'),
  decide('decide'),
  contrapose('contrapose'),
  trivial('trivial'),
  contradiction('contradiction');

  const TacticKind(this.wireName);

  final String wireName;

  bool get supportsAtHyp => switch (this) {
        TacticKind.rw ||
        TacticKind.symm ||
        TacticKind.simpAdd ||
        TacticKind.contrapose =>
          true,
        _ => false,
      };

  bool get isBranching => switch (this) {
        TacticKind.induction ||
        TacticKind.cases ||
        TacticKind.constructor =>
          true,
        _ => false,
      };

  static TacticKind? tryParse(String raw) {
    for (final k in TacticKind.values) {
      if (k.wireName == raw) return k;
    }
    return null;
  }
}

class StepNode {
  const StepNode({
    required this.uid,
    required this.kind,
    this.rule,
    this.rev = false,
    this.args = const [],
    this.occ = 0,
    this.target = '',
    this.expr,
    this.name = '',
    this.branches = const [],
  });

  final String uid;
  final String kind;
  final String? rule;
  final bool rev;
  final List<SafeTerm> args;
  final int occ;
  final String target;
  final SafeTerm? expr;
  final String name;
  final List<List<StepNode>> branches;

  TacticKind? get tacticKind => TacticKind.tryParse(kind);

  StepNode copyWith({
    String? rule,
    bool clearRule = false,
    bool? rev,
    List<SafeTerm>? args,
    int? occ,
    String? target,
    bool clearTarget = false,
    SafeTerm? expr,
    bool clearExpr = false,
    String? name,
    bool clearName = false,
    List<List<StepNode>>? branches,
  }) {
    return StepNode(
      uid: uid,
      kind: kind,
      rule: clearRule ? null : (rule ?? this.rule),
      rev: rev ?? this.rev,
      args: args ?? this.args,
      occ: occ ?? this.occ,
      target: clearTarget ? '' : (target ?? this.target),
      expr: clearExpr ? null : (expr ?? this.expr),
      name: clearName ? '' : (name ?? this.name),
      branches: branches ?? this.branches,
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{'uid': uid, 'kind': kind};
    if (rule != null && rule!.isNotEmpty) map['rule'] = rule;
    if (rev) map['rev'] = true;
    if (args.isNotEmpty) {
      map['args'] = args.map((a) => a.toJson()).toList();
    }
    if (occ > 0) map['occ'] = occ;
    if (target.isNotEmpty) map['target'] = target;
    if (expr != null) map['expr'] = expr!.toJson();
    if (name.isNotEmpty) map['name'] = name;
    if (branches.isNotEmpty) {
      map['branches'] =
          branches.map((br) => br.map((s) => s.toJson()).toList()).toList();
    }
    return map;
  }

  /// Null-safe deserialization for persisted proof trees. Normalizes legacy
  /// grouped protocol shapes (`simple`/`term_tac`/`branch` + `op`, and `nth_rewrite`)
  /// into canonical shorthand `kind` values.
  static StepNode? fromJson(Object? raw, {int currentDepth = 0}) {
    if (raw is! Map<String, dynamic> || currentDepth >= 6) return null;
    final rawKind = raw['kind'];
    if (rawKind is! String) return null;
    var kind = rawKind.trim();
    if (kind.isEmpty) return null;

    if (kind == 'simple' || kind == 'term_tac' || kind == 'branch') {
      final rawOp = raw['op'];
      if (rawOp is! String || rawOp.trim().isEmpty) return null;
      kind = rawOp.trim();
    } else if (kind == 'nth_rewrite') {
      kind = 'rw';
    }
    if (TacticKind.tryParse(kind) == null) return null;

    final rawUid = raw['uid'];
    final uid = rawUid is String && rawUid.trim().isNotEmpty
        ? rawUid.trim()
        : TreeOps.nextUid();

    final rawRule = raw['rule'];
    if (rawRule != null && rawRule is! String) return null;
    final rule =
        rawRule is String && rawRule.trim().isNotEmpty ? rawRule.trim() : null;

    final rawRev = raw['rev'];
    if (rawRev != null && rawRev is! bool) return null;

    final rawOcc = raw['occ'];
    int occ = 0;
    if (rawOcc != null) {
      if (rawOcc is! int || rawOcc < 0 || rawOcc > 64) return null;
      occ = rawOcc;
    }

    final rawTarget = raw['target'];
    if (rawTarget != null && rawTarget is! String) return null;

    final rawName = raw['name'];
    if (rawName != null && rawName is! String) return null;

    final parsedArgs = <SafeTerm>[];
    final rawArgs = raw['args'];
    if (rawArgs != null) {
      if (rawArgs is! List<dynamic> || rawArgs.length > 16) return null;
      for (final item in rawArgs) {
        final t = SafeTerm.fromJson(item);
        if (t == null) return null;
        parsedArgs.add(t);
      }
    }

    final rawExprObj = raw['expr'] ?? raw['witness'];
    SafeTerm? parsedExpr;
    if (rawExprObj != null) {
      parsedExpr = SafeTerm.fromJson(rawExprObj);
      if (parsedExpr == null) return null;
    }

    final parsedBranches = <List<StepNode>>[];
    final rawBranches = raw['branches'];
    if (rawBranches != null) {
      if (rawBranches is! List<dynamic> || rawBranches.length > 8) return null;
      for (final br in rawBranches) {
        if (br is! List<dynamic>) return null;
        final nodes = <StepNode>[];
        for (final item in br) {
          final node = StepNode.fromJson(item, currentDepth: currentDepth + 1);
          if (node == null) return null;
          nodes.add(node);
        }
        parsedBranches.add(nodes);
      }
    }

    return StepNode(
      uid: uid,
      kind: kind,
      rule: rule,
      rev: rawRev == true,
      args: parsedArgs,
      occ: occ,
      target: (rawTarget as String? ?? '').trim(),
      expr: parsedExpr,
      name: (rawName as String? ?? '').trim(),
      branches: parsedBranches,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! StepNode ||
        other.uid != uid ||
        other.kind != kind ||
        other.rule != rule ||
        other.rev != rev ||
        other.occ != occ ||
        other.target != target ||
        other.expr != expr ||
        other.name != name ||
        other.args.length != args.length ||
        other.branches.length != branches.length) {
      return false;
    }
    for (var i = 0; i < args.length; i++) {
      if (args[i] != other.args[i]) return false;
    }
    for (var b = 0; b < branches.length; b++) {
      if (branches[b].length != other.branches[b].length) return false;
      for (var i = 0; i < branches[b].length; i++) {
        if (branches[b][i] != other.branches[b][i]) return false;
      }
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(
        uid,
        kind,
        rule,
        rev,
        occ,
        target,
        expr,
        name,
        Object.hashAll(args),
        Object.hashAll(branches.map(Object.hashAll)),
      );
}
