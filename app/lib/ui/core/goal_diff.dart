import 'package:material_ui/material_ui.dart';

import 'theme.dart';

/// A single styled run returned by [computeGoalDiff] / [computeGoalDiffSegments].
class DiffSegment {
  const DiffSegment(
    this.text, {
    required this.changed,
    this.isDeletionMarker = false,
  });

  final String text;
  final bool changed;
  final bool isDeletionMarker;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DiffSegment &&
          text == other.text &&
          changed == other.changed &&
          isDeletionMarker == other.isDeletionMarker;

  @override
  int get hashCode => Object.hash(text, changed, isDeletionMarker);

  @override
  String toString() =>
      'DiffSegment($text, changed: $changed, isDeletionMarker: $isDeletionMarker)';
}

/// Structured diff analysis between two Lean goal strings.
class GoalDiffSummary {
  const GoalDiffSummary({
    required this.segments,
    required this.deletedTokens,
    required this.deletionSites,
    required this.hasAddedTokens,
  });

  final List<DiffSegment> segments;
  final List<String> deletedTokens;
  final List<int> deletionSites;
  final bool hasAddedTokens;

  bool get hasChanges => hasAddedTokens || deletedTokens.isNotEmpty;

  /// True when non-whitespace tokens disappeared without introducing new tokens
  /// (e.g., `add_zero` turning `a + 0 = a` into `a = a`).
  bool get wasPureSimplification => !hasAddedTokens && deletedTokens.isNotEmpty;
}

/// Tokenizes Lean goals including Unicode math sets (`ℝ`, `ℕ`), astral
/// Mathematical Alphanumeric Symbols (`𝕏`, `𝐚`), Greek letters, subscripts
/// (`₀`-`₉`), set complement superscript (`Aᶜ`), primes, and operators.
final _tokenRegex = RegExp(
  r'\s+'
  r'|[A-Za-z0-9_\u0370-\u03FF\u2080-\u2089\u2100-\u214F\u{1D400}-\u{1D7FF}'
  "'"
  r']+\u1D9C?'
  r'|[^\sA-Za-z0-9_\u0370-\u03FF\u2080-\u2089\u2100-\u214F\u{1D400}-\u{1D7FF}'
  "'"
  r']',
  unicode: true,
);

List<String> _tokenize(String s) =>
    _tokenRegex.allMatches(s).map((m) => m.group(0)!).toList();

/// Computes a structured diff between [previous] and [current] goals.
///
/// Common prefix and suffix tokens are trimmed before running the bounded LCS
/// dynamic program (`remA.length * remB.length <= 25000`). Whitespace-only
/// differences never register as additions or deletions. Pure simplifications
/// are reported via [GoalDiffSummary.wasPureSimplification],
/// [GoalDiffSummary.deletedTokens], and [GoalDiffSummary.deletionSites] without
/// mutating the goal text itself.
GoalDiffSummary computeGoalDiff({
  required String current,
  String? previous,
}) {
  if (previous == null || previous.isEmpty || previous == current) {
    return GoalDiffSummary(
      segments: [DiffSegment(current, changed: false)],
      deletedTokens: const [],
      deletionSites: const [],
      hasAddedTokens: false,
    );
  }

  final a = _tokenize(previous);
  final b = _tokenize(current);
  final m = a.length;
  final n = b.length;

  var prefixLen = 0;
  final minLen = m < n ? m : n;
  while (prefixLen < minLen && a[prefixLen] == b[prefixLen]) {
    prefixLen++;
  }

  var suffixLen = 0;
  while (prefixLen + suffixLen < minLen &&
      a[m - 1 - suffixLen] == b[n - 1 - suffixLen]) {
    suffixLen++;
  }

  final remA = a.sublist(prefixLen, m - suffixLen);
  final remB = b.sublist(prefixLen, n - suffixLen);

  if (remA.length * remB.length > 25000) {
    return GoalDiffSummary(
      segments: [DiffSegment(current, changed: false)],
      deletedTokens: const [],
      deletionSites: const [],
      hasAddedTokens: false,
    );
  }

  final changed = List<bool>.filled(n, false);
  final rm = remA.length;
  final rn = remB.length;
  final deletedTokens = <String>[];
  final deletionTokenIndices = <int>{};

  for (var j = 0; j < rn; j++) {
    changed[prefixLen + j] = true;
  }

  if (rm > 0 && rn == 0) {
    for (final tok in remA) {
      if (tok.trim().isNotEmpty) {
        deletedTokens.add(tok);
        deletionTokenIndices.add(prefixLen);
      }
    }
  } else if (rm > 0 && rn > 0) {
    final dp = List<List<int>>.generate(
      rm + 1,
      (_) => List<int>.filled(rn + 1, 0),
    );
    for (var i = rm - 1; i >= 0; i--) {
      for (var j = rn - 1; j >= 0; j--) {
        if (remA[i] == remB[j]) {
          dp[i][j] = dp[i + 1][j + 1] + 1;
        } else {
          dp[i][j] = dp[i + 1][j] >= dp[i][j + 1] ? dp[i + 1][j] : dp[i][j + 1];
        }
      }
    }

    var i = 0;
    var j = 0;
    while (i < rm && j < rn) {
      if (remA[i] == remB[j]) {
        changed[prefixLen + j] = false;
        i++;
        j++;
      } else if (dp[i + 1][j] >= dp[i][j + 1]) {
        if (remA[i].trim().isNotEmpty) {
          deletedTokens.add(remA[i]);
          deletionTokenIndices.add(prefixLen + j);
        }
        i++;
      } else {
        j++;
      }
    }
    while (i < rm) {
      if (remA[i].trim().isNotEmpty) {
        deletedTokens.add(remA[i]);
        deletionTokenIndices.add(prefixLen + j);
      }
      i++;
    }
  }

  final tokenCharOffsets = List<int>.filled(n + 1, 0);
  for (var k = 0; k < n; k++) {
    tokenCharOffsets[k + 1] = tokenCharOffsets[k] + b[k].length;
  }
  final deletionSites = (deletionTokenIndices.toList()..sort())
      .map((tokIdx) => tokenCharOffsets[tokIdx.clamp(0, n)])
      .toList();

  final hasAddedTokens = List<int>.generate(n, (k) => k)
      .any((k) => changed[k] && b[k].trim().isNotEmpty);

  if (!hasAddedTokens) {
    return GoalDiffSummary(
      segments: [DiffSegment(current, changed: false)],
      deletedTokens: List<String>.unmodifiable(deletedTokens),
      deletionSites: List<int>.unmodifiable(deletionSites),
      hasAddedTokens: false,
    );
  }

  // Highlight whitespace bridging two changed tokens as one continuous span.
  final effectiveChanged = List<bool>.generate(
    n,
    (k) => changed[k] && b[k].trim().isNotEmpty,
  );
  for (var k = 1; k < n - 1; k++) {
    if (b[k].trim().isEmpty && effectiveChanged[k - 1]) {
      var nextNonWs = k + 1;
      while (nextNonWs < n && b[nextNonWs].trim().isEmpty) {
        nextNonWs++;
      }
      if (nextNonWs < n && effectiveChanged[nextNonWs]) {
        effectiveChanged[k] = true;
      }
    }
  }

  final segments = <DiffSegment>[];
  var idx = 0;
  while (idx < n) {
    final isDiff = effectiveChanged[idx];
    final buf = StringBuffer(b[idx]);
    idx++;
    while (idx < n && effectiveChanged[idx] == isDiff) {
      buf.write(b[idx]);
      idx++;
    }
    segments.add(DiffSegment(buf.toString(), changed: isDiff));
  }

  return GoalDiffSummary(
    segments: List<DiffSegment>.unmodifiable(segments),
    deletedTokens: List<String>.unmodifiable(deletedTokens),
    deletionSites: List<int>.unmodifiable(deletionSites),
    hasAddedTokens: true,
  );
}

/// Convenience wrapper returning only the text segments from [computeGoalDiff].
List<DiffSegment> computeGoalDiffSegments({
  required String current,
  String? previous,
}) =>
    computeGoalDiff(current: current, previous: previous).segments;

/// Builds clean copy-paste-safe [TextSpan] runs between [previous] and
/// [current] goals (never injects [WidgetSpan] placeholders into selectable text).
List<InlineSpan> buildGoalDiffSpans({
  required String current,
  String? previous,
  TextStyle? baseStyle,
}) {
  final style = baseStyle ??
      mathMonoStyle.copyWith(fontSize: 16, color: ScratchPalette.inkDark);
  final summary = computeGoalDiff(
    current: current,
    previous: previous,
  );

  return [
    for (final seg in summary.segments)
      if (seg.changed)
        TextSpan(
          text: seg.text,
          style: style.copyWith(
            backgroundColor: ScratchPalette.diffHighlightBg,
            color: ScratchPalette.diffHighlightInk,
            fontWeight: FontWeight.w700,
          ),
        )
      else
        TextSpan(text: seg.text, style: style),
  ];
}
