import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../../core/app_config.dart';
import '../../../core/theme.dart';
import '../view_models/proof_app_view_model.dart';
import 'shared_widgets.dart';

Future<void> showPeekLeanDialog(BuildContext context, ProofAppViewModel vm) {
  final code = vm.generateLeanFileText();
  return showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Row(
        children: [
          Icon(Icons.code_rounded, color: ScratchPalette.motionFill),
          SizedBox(width: 8),
          Expanded(child: Text('Generated Lean 4 Proof')),
        ],
      ),
      content: SizedBox(
        width: 560,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 360),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFF0F172A),
              borderRadius: BorderRadius.circular(12),
            ),
            child: SingleChildScrollView(
              child: SelectableText(
                code,
                style: mathMonoStyle.copyWith(
                  fontSize: 13,
                  color: const Color(0xFFE2E8F0),
                  height: 1.5,
                ),
              ),
            ),
          ),
        ),
      ),
      actions: [
        TextButton.icon(
          onPressed: () => unawaited(
            copyToClipboardWithFallback(
              ctx,
              code,
              successMessage: 'Lean 4 proof copied to clipboard!',
            ),
          ),
          icon: const Icon(Icons.copy_rounded, size: 17),
          label: const Text('Copy Lean'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(ctx).pop(),
          child: const Text('Close'),
        ),
      ],
    ),
  );
}

Future<void> showQuickHelpDialog(BuildContext context) {
  return showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Row(
        children: [
          Icon(Icons.help_outline_rounded, color: ScratchPalette.motionFill),
          SizedBox(width: 8),
          Expanded(child: Text('Notation & Controls Quick Guide')),
        ],
      ),
      content: const SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              _HelpRow(
                badge: '⊢',
                title: 'Current Goal',
                body:
                    'The mathematical statement you are currently proving. When 0 goals remain, Lean verifies your proof!',
              ),
              _HelpRow(
                badge: 'h : P',
                title: 'Objects & Assumptions',
                body:
                    'Variables (like n : ℕ) and facts you already know (like h : x = y). Tap chips under Assumptions for 1-click moves.',
              ),
              _HelpRow(
                badge: 'Yellow',
                title: 'Live Diff Highlight',
                body:
                    'Tokens highlighted in bright yellow show the exact piece of the goal that changed after your last block (and ⌫ marks pure simplifications).',
              ),
              _HelpRow(
                badge: '→ / ←',
                title: 'Rewrite Direction',
                body:
                    'Forward (→) replaces the left side of "=" with the right side. Reverse (←) replaces right with left. Tap the arrow pill on any snapped block to flip it.',
              ),
              _HelpRow(
                badge: 'Click Block',
                title: '0 ms Time-Travel, Insert & Reorder',
                body:
                    'Click any block on the canvas to view the exact Lean state right after that step, reorder with ↑ / ↓, or insert a new block right below it.',
              ),
              _HelpRow(
                badge: 'Ctrl+Z / Y',
                title: 'Undo & Redo',
                body:
                    'Full Undo / Redo works on every edit, delete, and Retry — and your proofs auto-save per level!',
              ),
            ],
          ),
        ),
      ),
      actions: [
        FilledButton(
          onPressed: () => Navigator.of(ctx).pop(),
          child: const Text('Got it!'),
        ),
      ],
    ),
  );
}

class _HelpRow extends StatelessWidget {
  const _HelpRow({
    required this.badge,
    required this.title,
    required this.body,
  });

  final String badge;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: const Color(0xFFEFF6FF),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: ScratchPalette.motionFill.withValues(alpha: 0.35),
              ),
            ),
            child: Text(
              badge,
              style: mathMonoStyle.copyWith(
                fontSize: 12,
                color: ScratchPalette.motionBorder,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 13.5,
                    color: ScratchPalette.inkDark,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  body,
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: ScratchPalette.inkMuted,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

Future<void> showBugReportDialog(BuildContext context, ProofAppViewModel vm) {
  final report = vm.generateBugReportMarkdown();
  return showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Row(
        children: [
          Icon(Icons.bug_report_rounded, color: ScratchPalette.orangeFill),
          SizedBox(width: 8),
          Expanded(child: Text('Report a Bug (GitHub Ready)')),
        ],
      ),
      content: SizedBox(
        width: 600,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Copy this diagnostic bundle (local paths are automatically redacted) and open a new Bug Report issue in the ProofScratch GitHub repository:',
                style: TextStyle(fontSize: 13, color: ScratchPalette.inkMuted),
              ),
              const SizedBox(height: 10),
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 260),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: ScratchPalette.borderLight),
                  ),
                  child: SingleChildScrollView(
                    child: SelectableText(
                      report,
                      style: mathMonoStyle.copyWith(
                        fontSize: 12,
                        color: ScratchPalette.inkDark,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        FilledButton.icon(
          onPressed: () => unawaited(
            copyToClipboardWithFallback(
              ctx,
              report,
              successMessage:
                  'Bug report copied! Paste it into a GitHub Bug Report issue.',
            ),
          ),
          icon: const Icon(Icons.copy_rounded, size: 17),
          label: const Text('Copy Bug Report'),
        ),
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(),
          child: const Text('Close'),
        ),
      ],
    ),
  );
}

Future<void> showCreditsDialog(
  BuildContext context, {
  required int packCount,
  required int worldCount,
  required int levelCount,
}) {
  final summaryLine = packCount > 0
      ? '$kAppName turns formal Lean 4 theorem proving into a Scratch-style interlocking block game — with 100% genuine Lean 4 kernel verification across $packCount games, $worldCount worlds, and $levelCount levels.'
      : '$kAppName turns formal Lean 4 theorem proving into a Scratch-style interlocking block game — with 100% genuine Lean 4 kernel verification.';

  return showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Credits & Open-Source Attribution'),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                summaryLine,
                style: const TextStyle(fontSize: 13.5, height: 1.45),
              ),
              const SizedBox(height: 10),
              const Text(
                'Licensed under $kLicenseName · Copyright 2026 $kCopyrightHolder.',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: ScratchPalette.inkMuted,
                ),
              ),
              const SizedBox(height: 14),
              const Text(
                'Inspirations & Upstream Attribution:',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 6),
              const Text(
                '• Lean 4 proof assistant by the Lean FRO (Apache-2.0)\n'
                '• Natural Number Game 4 (NNG4) by Kevin Buzzard, Jon Eugster & contributors (Apache-2.0)\n'
                '• Set Theory Game curriculum inspired by Daniel J. Velleman\n'
                '• A Lean Intro to Logic inspired by the Lean 4 Logic Game\n'
                '• Linear Algebra Game inspired by Sheldon Axler & HHU Lean Linear Algebra\n'
                '• Real Analysis Game inspired by Alex Kontorovich & Stephen Abbott\n'
                '• Lean 4 Game Server (adam.math.hhu.de) by Heinrich Heine University Düsseldorf\n'
                '• Scratch 3.0 visual block design language by MIT Scratch Team',
                style: TextStyle(fontSize: 13, height: 1.5),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () {
            Navigator.of(ctx).pop();
            showLicensePage(
              context: context,
              applicationName: kAppName,
              applicationLegalese:
                  'Copyright 2026 $kCopyrightHolder · Licensed under $kLicenseName',
            );
          },
          child: const Text('View Licenses'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(ctx).pop(),
          child: const Text('Close'),
        ),
      ],
    ),
  );
}

Future<void> showResetProgressDialog(
  BuildContext context,
  ProofAppViewModel vm,
) {
  return showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Reset All Progress?'),
      content: const Text(
        'This clears your solved level checkmarks and saved proof drafts locally. Your Lean 4 configuration stays untouched.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: const Color(0xFFDC2626),
          ),
          onPressed: () async {
            await vm.resetProgress();
            if (ctx.mounted) Navigator.of(ctx).pop();
          },
          child: const Text('Reset Progress'),
        ),
      ],
    ),
  );
}
