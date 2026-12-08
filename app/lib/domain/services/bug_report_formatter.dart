import 'dart:convert';

import '../models/backend_config.dart';
import '../models/game_models.dart';
import '../models/step_node.dart';

/// Pure Markdown formatter for GitHub Issue bug reports with local path redaction.
class BugReportFormatter {
  const BugReportFormatter._();

  static final RegExp _winPathRe = RegExp(r'''[A-Za-z]:[/\\][^\s"'`<>|]+''');
  static final RegExp _posixHomePathRe =
      RegExp(r'''/(?:Users|home)/[^\s"'`<>|]+''');

  static String redactLocalPaths(String input) => input
      .replaceAll(_winPathRe, '<local-path>')
      .replaceAll(_posixHomePathRe, '<local-path>');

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
      buf.write('$header\n  -- snap blocks to prove!');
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
    final treeJson = const JsonEncoder.withIndent('  ')
        .convert(steps.map((s) => s.toJson()).toList());
    final rawError = evalState?.firstError?.leanMessage ?? evalError ?? 'None';
    final safeError = redactLocalPaths(rawError);
    final leanText = formatLeanFile(
      pack: pack,
      level: level,
      evalState: evalState,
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
