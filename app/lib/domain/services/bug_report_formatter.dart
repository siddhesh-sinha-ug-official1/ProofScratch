import 'dart:convert';

import '../models/backend_config.dart';
import '../models/game_models.dart';
import '../models/step_node.dart';

/// Pure Markdown formatter for GitHub Issue bug reports with local path redaction.
class BugReportFormatter {
  const BugReportFormatter._();

  static final RegExp _quotedPathRe = RegExp(
    r'''(?<=["'])(?:[A-Za-z]:[/\\]|\\\\[^\\/\s"'`<>|\r\n]+\\|/(?:Users|home|root|tmp|var/folders|Volumes)/)[^"'`\r\n<>|]+(?=["'])''',
  );
  static final RegExp _winBackslashPathRe = RegExp(
    r'''[A-Za-z]:\\(?:[^\\/\r\n"'`<>|:;,]+(?: (?!(?:and|or|at|in|to|from|with|for)\b)[^\\/\r\n"'`<>|:;,]+)*\\)*[^\s"'`<>|\r\n,;)\]]+''',
  );
  static final RegExp _winSlashPathRe = RegExp(
    r'''[A-Za-z]:/(?:[^\\/\r\n"'`<>|:;,()]+(?: (?!(?:and|or|at|in|to|from|with|for|http|https)\b)[^\\/\r\n"'`<>|:;,()]+)*/)*[^\s"'`<>|\r\n,;)\]]+''',
  );
  static final RegExp _uncPathRe = RegExp(
    r'''\\\\(?:\?\\[A-Za-z]:\\|[^\\/\s"'`<>|\r\n]+\\)(?:[^\\/\r\n"'`<>|:;,]+(?: (?!(?:and|or|at|in|to|from|with|for)\b)[^\\/\r\n"'`<>|:;,]+)*\\)*[^\s"'`<>|\r\n,;)\]]+''',
  );
  static final RegExp _posixLocalPathRe = RegExp(
    r'''/(?:Users|home|root|tmp|var/folders|Volumes)/(?:[^\\/\r\n"'`<>|:;,()]+(?: (?!(?:and|or|at|in|to|from|with|for|http|https)\b)[^\\/\r\n"'`<>|:;,()]+)*/)*[^\s"'`<>|\r\n,;)\]]+''',
  );
  static final RegExp _backtickRunRe = RegExp(r'`{3,}');

  static String redactLocalPaths(String input) => input
      .replaceAll(_quotedPathRe, '<local-path>')
      .replaceAll(_uncPathRe, '<local-path>')
      .replaceAll(_winBackslashPathRe, '<local-path>')
      .replaceAll(_winSlashPathRe, '<local-path>')
      .replaceAll(_posixLocalPathRe, '<local-path>');

  static String _escapeCodeFenceBody(String text) => text.replaceAllMapped(
        _backtickRunRe,
        (m) => m.group(0)!.replaceAll('``', r'`\`'),
      );

  static String formatLeanFile({
    required GamePack? pack,
    required LevelMeta? level,
    required EvalResponse? evalState,
  }) {
    if (level == null) return '';
    final buf = StringBuffer('import ProofScratch\n');
    final namespaces = pack?.openNamespaces ?? const [];
    if (namespaces.isNotEmpty) {
      buf.writeln('open ${namespaces.join(' ')}');
    }
    buf.writeln();
    final header = evalState?.leanTheoremHeader.isNotEmpty == true
        ? evalState!.leanTheoremHeader
        : level.leanTheoremHeader;
    final lines = evalState?.leanProofLines ?? const [];
    if (lines.isEmpty) {
      buf.write('$header\n  -- add blocks to build the proof');
    } else {
      buf.write('$header\n${lines.join('\n')}');
    }
    return buf.toString();
  }

  static String formatMarkdown({
    required GamePack? pack,
    required WorldMeta? world,
    required LevelMeta? level,
    required EvalResponse? evalState,
    required List<StepNode> steps,
    required BackendMode backendMode,
    required String leanVersion,
    required String platformLabel,
    String? evalError,
  }) {
    final treeJson = _escapeCodeFenceBody(
      const JsonEncoder.withIndent('  ')
          .convert(steps.map((s) => s.toJson()).toList()),
    );
    final activeEvalError = evalError?.trim();
    final rawError = (activeEvalError != null && activeEvalError.isNotEmpty)
        ? activeEvalError
        : (evalState?.firstError?.leanMessage ?? 'None');
    final safeError = _escapeCodeFenceBody(redactLocalPaths(rawError));
    final leanText = _escapeCodeFenceBody(
      redactLocalPaths(
        formatLeanFile(
          pack: pack,
          level: level,
          evalState: evalState,
        ),
      ),
    );

    return '''## Environment
- **Backend Mode:** `${backendMode.name}` (`Lean $leanVersion`)
- **Platform:** `$platformLabel`

## Level & Progress
- **Game / World / Level:** `${pack?.id ?? '-'} / ${world?.id ?? '-'} / L${level?.id ?? '-'} (${level?.title ?? '-'})`
- **Kernel Verified:** `${evalState?.kernelVerified ?? false}` | **Solved:** `${evalState?.solved ?? false}`

## Steps to Reproduce
<!-- Describe what you expected vs what happened -->

## Proof Blocks
```json
$treeJson
```

## Lean Error / State
```lean
$leanText
```

```text
$safeError
```
''';
  }
}
