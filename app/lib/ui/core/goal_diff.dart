import 'package:material_ui/material_ui.dart';

import 'theme.dart';

/// A single styled run returned by [computeGoalDiffSegments].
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

/// Tokenizes Lean goals including Unicode math sets (`ℝ`, `ℕ`), Greek letters,
/// subscripts (`₀`-`₉`), set complement superscript (`Aᶜ`), primes, and operators.
final _tokenRegex = RegExp(
  r'\s+'
  r'|[A-Za-z0-9_\u0370-\u03FF\u2080-\u2089\u2100-\u214F'
  "'"
  r']+\u1D9C?'
  r'|[^\sA-Za-z0-9_\u0370-\u03FF\u2080-\u2089\u2100-\u214F'
  "'"
  r']',
);

List<String> _tokenize(String s) =>
    _tokenRegex.allMatches(s).map((m) => m.group(0)!).toList();

/// Computes pure-data diff segments between [previous] and [current] goals.
///
/// Common prefix and suffix tokens are trimmed before running the bounded LCS
/// dynamic program (`remA.length * remB.length <= 25000`). When [previous]
/// differs from [current] purely via simplification/deletion (e.g. `add_zero`
/// turning `a + 0 = a` into `a = a`), emits an amber `⌫` deletion marker at the
/// site between the common prefix and suffix so learners immediately see where
/// terms collapsed.
List<DiffSegment> computeGoalDiffSegments({
  required String current,
  String? previous,
}) {
  if (previous == null || previous.isEmpty || previous == current) {
    return [DiffSegment(current, changed: false)];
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

  // Guard against overly large non-matching middle sections
  if (remA.length * remB.length > 25000) {
    return [DiffSegment(current, changed: false)];
  }

  final changed = List<bool>.filled(n, false);
  final rm = remA.length;
  final rn = remB.length;

  if (rn > 0) {
    for (var j = 0; j < rn; j++) {
      changed[prefixLen + j] = true;
    }

    if (rm > 0) {
      final dp = List<List<int>>.generate(
        rm + 1,
        (_) => List<int>.filled(rn + 1, 0),
      );
      for (var i = rm - 1; i >= 0; i--) {
        for (var j = rn - 1; j >= 0; j--) {
          if (remA[i] == remB[j]) {
            dp[i][j] = dp[i + 1][j + 1] + 1;
          } else {
            dp[i][j] =
                dp[i + 1][j] >= dp[i][j + 1] ? dp[i + 1][j] : dp[i][j + 1];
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
          i++;
        } else {
          j++;
        }
      }
    }
  }

  final hasAddedToken = List<int>.generate(n, (k) => k)
      .any((k) => changed[k] && b[k].trim().isNotEmpty);

  if (!hasAddedToken) {
    // Pure deletion/simplification: emit amber deletion marker between prefix and suffix
    final prefixText = b.sublist(0, prefixLen).join();
    final suffixText = b.sublist(prefixLen).join();
    return [
      if (prefixText.isNotEmpty) DiffSegment(prefixText, changed: false),
      const DiffSegment('⌫', changed: true, isDeletionMarker: true),
      if (suffixText.isNotEmpty) DiffSegment(suffixText, changed: false),
    ];
  }

  // Mark whitespace bridging two changed tokens as changed so compound
  // replacements like `(x + 7)` highlight as a single continuous span.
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
  return segments;
}

/// Computes styled [InlineSpan] runs between [previous] and [current] goals so
/// changed subexpressions glow in Scratch yellow and pure deletions mark `⌫`.
List<InlineSpan> buildGoalDiffSpans({
  required String current,
  String? previous,
  TextStyle? baseStyle,
}) {
  final style = baseStyle ??
      mathMonoStyle.copyWith(fontSize: 16, color: ScratchPalette.inkDark);
  final segments = computeGoalDiffSegments(
    current: current,
    previous: previous,
  );

  return [
    for (final seg in segments)
      if (seg.isDeletionMarker)
        WidgetSpan(
          alignment: PlaceholderAlignment.middle,
          child: Tooltip(
            message: 'Term simplified here',
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 4),
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
              decoration: BoxDecoration(
                color: ScratchPalette.warnBg,
                borderRadius: BorderRadius.circular(5),
                border: Border.all(
                  color: ScratchPalette.warnBorder.withValues(alpha: 0.75),
                ),
              ),
              child: Text(
                seg.text,
                style: TextStyle(
                  fontFamily: 'DejaVuSans',
                  fontFamilyFallback: const ['DejaVuSansMono'],
                  fontSize: ((style.fontSize ?? 15.5) - 1.5).clamp(11.0, 18.0),
                  color: ScratchPalette.warnInk,
                  fontWeight: FontWeight.w700,
                  height: 1.15,
                ),
              ),
            ),
          ),
        )
      else if (seg.changed)
        TextSpan(
          text: seg.text,
          style: style.copyWith(
            backgroundColor: ScratchPalette.diffHighlightBg,
            color: ScratchPalette.diffHighlightInk,
            fontWeight: FontWeight.w800,
          ),
        )
      else
        TextSpan(text: seg.text, style: style),
  ];
}
