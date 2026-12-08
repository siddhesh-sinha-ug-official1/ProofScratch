import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../../core/app_config.dart';
import '../../../../data/services/update_checker.dart';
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
          Icon(Icons.code_rounded, size: 20, color: ScratchPalette.brandInk),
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
              color: ScratchPalette.surfaceMuted,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: ScratchPalette.borderLight),
            ),
            child: SingleChildScrollView(
              child: SelectableText(
                code,
                style: mathMonoStyle.copyWith(
                  fontSize: 13,
                  color: ScratchPalette.inkDark,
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
              successMessage: 'Lean 4 proof copied to clipboard.',
            ),
          ),
          icon: const Icon(Icons.copy_rounded, size: 16),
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
          Icon(
            Icons.help_outline_rounded,
            size: 20,
            color: ScratchPalette.brandInk,
          ),
          SizedBox(width: 8),
          Expanded(child: Text('Notation & Controls Guide')),
        ],
      ),
      content: SizedBox(
        width: 540,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              _HelpRow(
                badge: '⊢',
                bg: ScratchPalette.brandInk.withValues(alpha: 0.1),
                border: ScratchPalette.brandInk.withValues(alpha: 0.3),
                fg: ScratchPalette.brandInk,
                title: 'Current Goal',
                body:
                    'The mathematical statement you are proving. When 0 goals remain, Lean verifies your proof.',
              ),
              _HelpRow(
                badge: 'h : P',
                bg: ScratchPalette.assumptionFill.withValues(alpha: 0.1),
                border: ScratchPalette.assumptionFill.withValues(alpha: 0.3),
                fg: ScratchPalette.assumptionBorder,
                title: 'Objects & Assumptions',
                body:
                    'Variables (like n : ℕ) and known facts (like h : x = y). Use the action chips below any assumption for quick moves.',
              ),
              const _HelpRow(
                badge: 'Yellow',
                bg: ScratchPalette.diffHighlightBg,
                border: ScratchPalette.warnBorder,
                fg: ScratchPalette.diffHighlightInk,
                title: 'Live Diff Highlight',
                body:
                    'Yellow highlights show the exact tokens that changed in the goal after your last block. When terms cancel cleanly, a Simplified badge appears in the header.',
              ),
              _HelpRow(
                badge: '→ / ←',
                bg: ScratchPalette.motionFill.withValues(alpha: 0.1),
                border: ScratchPalette.motionFill.withValues(alpha: 0.3),
                fg: ScratchPalette.motionBorder,
                title: 'Rewrite Direction',
                body:
                    'Forward (→) replaces the left side of "=" or "↔" with the right side. Reverse (←) replaces right with left. Tap the arrow pill on any snapped block to flip it.',
              ),
              _HelpRow(
                badge: 'Click',
                bg: ScratchPalette.logicFill.withValues(alpha: 0.1),
                border: ScratchPalette.logicFill.withValues(alpha: 0.3),
                fg: ScratchPalette.logicBorder,
                title: 'Step Inspection, Insert & Reorder',
                body:
                    'Click any block on the canvas to inspect the Lean state after that step, drag blocks to reorder, or insert a new block right below it. Press Esc to return to the live tail.',
              ),
              const _HelpRow(
                badge: 'Ctrl+Z/Y',
                bg: ScratchPalette.successBg,
                border: ScratchPalette.successBorder,
                fg: ScratchPalette.successInk,
                title: 'Undo & Redo',
                body:
                    'Undo and Redo work across edits, deletes, and Retry. Proofs save automatically per level.',
              ),
            ],
          ),
        ),
      ),
      actions: [
        FilledButton(
          onPressed: () => Navigator.of(ctx).pop(),
          child: const Text('Got it'),
        ),
      ],
    ),
  );
}

class _HelpRow extends StatelessWidget {
  const _HelpRow({
    required this.badge,
    required this.bg,
    required this.border,
    required this.fg,
    required this.title,
    required this.body,
  });

  final String badge;
  final Color bg;
  final Color border;
  final Color fg;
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
            width: 82,
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: border),
            ),
            child: Text(
              badge,
              textAlign: TextAlign.center,
              style: mathMonoBoldStyle.copyWith(
                fontSize: 11.5,
                color: fg,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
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
          Icon(
            Icons.bug_report_outlined,
            size: 20,
            color: ScratchPalette.orangeFill,
          ),
          SizedBox(width: 8),
          Expanded(child: Text('Report a Bug')),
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
                'Copy this diagnostic bundle (local paths are automatically redacted) and open a new issue at:',
                style: TextStyle(fontSize: 13, color: ScratchPalette.inkMuted),
              ),
              const SizedBox(height: 6),
              Container(
                width: double.infinity,
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                decoration: BoxDecoration(
                  color: ScratchPalette.surfaceMuted,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: ScratchPalette.borderLight),
                ),
                child: SelectableText(
                  kIssuesUrl,
                  style: mathMonoStyle.copyWith(
                    fontSize: 12,
                    color: ScratchPalette.brandInk,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 250),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: ScratchPalette.surfaceMuted,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: ScratchPalette.borderLight),
                  ),
                  child: SingleChildScrollView(
                    child: SelectableText(
                      report,
                      style: mathMonoStyle.copyWith(
                        fontSize: 12,
                        color: ScratchPalette.inkDark,
                        height: 1.45,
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
              successMessage: 'Bug report copied to clipboard.',
            ),
          ),
          icon: const Icon(Icons.copy_rounded, size: 16),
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
      ? '$kAppName turns formal Lean 4 theorem proving into an interlocking block studio across $packCount courses, $worldCount worlds, and $levelCount levels.'
      : '$kAppName turns formal Lean 4 theorem proving into an interlocking block studio.';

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
                style: const TextStyle(
                  fontSize: 13.5,
                  color: ScratchPalette.inkDark,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 10),
              const Text(
                'Licensed under $kLicenseName · Copyright 2026 $kCopyrightHolder.',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: ScratchPalette.inkMuted,
                ),
              ),
              const SizedBox(height: 14),
              const Text(
                'Inspirations & Upstream Attribution',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: ScratchPalette.inkDark,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                '• Lean 4 proof assistant by Leonardo de Moura, Sebastian Ullrich, the Lean FRO & contributors (Apache-2.0)\n'
                '• Natural Number Game 4 (NNG4) adapted under Apache-2.0 from Kevin Buzzard, Jon Eugster, Sian Carey, Ivan Farabella, Archie Browne & contributors, based on Lean 3 NNG by Kevin Buzzard & Mohammad Pedramfar (Apache-2.0)\n'
                '• Set Theory Game: clean-room formalization inspired by Daniel J. Velleman (How to Prove It & djvelleman/STG4, GPL-3.0; no STG4 code or text copied)\n'
                '• A Lean Intro to Logic: inspired by Mark Fischer (Trequetrum/lean4game-logic, MIT)\n'
                '• Linear Algebra Game: inspired by Sheldon Axler & Duke MATH+ Linear Algebra Game led by Prof. Colleen Robles (ZRTMRH/LinearAlgebraGame, MIT)\n'
                '• Real Analysis Game: inspired by Alex Kontorovich (RealAnalysisGame, Apache-2.0), Stephen Abbott & Terence Tao\n'
                '• Lean 4 Game Server (adam.math.hhu.de): conceptual inspiration by Alexander Bentkamp, Jon Eugster, Patrick Massot & HHU ADAM (GPL-3.0; no lean4game code used)\n'
                '• DejaVu Fonts (v2.37): bundled for offline Unicode math rendering (see View Licenses)\n'
                '• Scratch visual block grammar inspired by MIT Media Lab & Scratch Foundation (scratch-blocks, Apache-2.0). Scratch is a trademark of the Scratch Foundation, which does not sponsor, endorse, or affiliate with ProofScratch.',
                style: TextStyle(
                  fontSize: 13,
                  color: ScratchPalette.inkMuted,
                  height: 1.5,
                ),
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
            backgroundColor: ScratchPalette.errorInk,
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

Future<void> showUpdateDialog(
  BuildContext context, {
  Future<UpdateCheckResult> Function()? checker,
}) {
  return showDialog<void>(
    context: context,
    builder: (ctx) => _UpdateCheckDialog(
      checker: checker ?? () => UpdateChecker.checkForUpdates(),
    ),
  );
}

class _UpdateCheckDialog extends StatefulWidget {
  const _UpdateCheckDialog({required this.checker});

  final Future<UpdateCheckResult> Function() checker;

  @override
  State<_UpdateCheckDialog> createState() => _UpdateCheckDialogState();
}

class _UpdateCheckDialogState extends State<_UpdateCheckDialog> {
  bool _checking = true;
  UpdateCheckResult? _result;

  @override
  void initState() {
    super.initState();
    unawaited(_runCheck());
  }

  Future<void> _runCheck() async {
    setState(() => _checking = true);
    final res = await widget.checker();
    if (!mounted) return;
    setState(() {
      _checking = false;
      _result = res;
    });
  }

  Widget _linkBox(BuildContext context, String label, String url) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: ScratchPalette.inkDark,
          ),
        ),
        const SizedBox(height: 4),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          decoration: BoxDecoration(
            color: ScratchPalette.surfaceMuted,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: ScratchPalette.borderLight),
          ),
          child: Row(
            children: [
              Expanded(
                child: SelectableText(
                  url,
                  style: mathMonoStyle.copyWith(
                    fontSize: 12,
                    color: ScratchPalette.brandInk,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Copy link',
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.copy_rounded, size: 16),
                onPressed: () => unawaited(
                  copyToClipboardWithFallback(
                    context,
                    url,
                    successMessage: 'Link copied to clipboard.',
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final res = _result;
    return AlertDialog(
      title: const Row(
        children: [
          Icon(
            Icons.refresh_rounded,
            size: 20,
            color: ScratchPalette.brandInk,
          ),
          SizedBox(width: 8),
          Expanded(child: Text('Updates & New Levels')),
        ],
      ),
      content: SizedBox(
        width: 540,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Installed version: $kAppName v$kAppVersion (Lean $kLeanExpectedVersion)',
                style: mathMonoBoldStyle.copyWith(
                  fontSize: 12.5,
                  color: ScratchPalette.inkDark,
                ),
              ),
              const SizedBox(height: 12),
              if (_checking)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 14),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2.2),
                      ),
                      SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Checking GitHub Releases for newer versions...',
                          style: TextStyle(
                            fontSize: 13,
                            color: ScratchPalette.inkMuted,
                          ),
                        ),
                      ),
                    ],
                  ),
                )
              else if (res != null) ...[
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: switch (res.status) {
                      UpdateStatus.updateAvailable => ScratchPalette.warnBg,
                      UpdateStatus.upToDate => ScratchPalette.successBg,
                      UpdateStatus.noReleases => ScratchPalette.surfaceMuted,
                      UpdateStatus.error => ScratchPalette.errorBg,
                    },
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: switch (res.status) {
                        UpdateStatus.updateAvailable =>
                          ScratchPalette.warnBorder,
                        UpdateStatus.upToDate => ScratchPalette.successBorder,
                        UpdateStatus.noReleases => ScratchPalette.borderLight,
                        UpdateStatus.error => ScratchPalette.errorBorder,
                      },
                    ),
                  ),
                  child: Text(
                    switch (res.status) {
                      UpdateStatus.updateAvailable =>
                        'Version v${res.latestVersion} is available. Run the new installer to upgrade in place without losing your saved progress.',
                      UpdateStatus.upToDate =>
                        'You are up to date (v${res.latestVersion ?? res.currentVersion}).',
                      UpdateStatus.noReleases =>
                        'No published GitHub releases were found yet. Check the Releases page for upcoming installers and level packs.',
                      UpdateStatus.error =>
                        res.errorMessage ?? 'Unable to check for updates.',
                    },
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: switch (res.status) {
                        UpdateStatus.updateAvailable => ScratchPalette.warnInk,
                        UpdateStatus.upToDate => ScratchPalette.successInk,
                        UpdateStatus.noReleases => ScratchPalette.inkDark,
                        UpdateStatus.error => ScratchPalette.errorInk,
                      },
                    ),
                  ),
                ),
                if (res.releaseNotes != null &&
                    res.releaseNotes!.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  const Text(
                    'Release notes',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: ScratchPalette.inkDark,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: ScratchPalette.surfaceMuted,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: ScratchPalette.borderLight),
                    ),
                    child: SelectableText(
                      res.releaseNotes!,
                      style: const TextStyle(
                        fontSize: 12.2,
                        color: ScratchPalette.inkMuted,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                if (res.windowsInstallerUrl != null) ...[
                  _linkBox(
                    context,
                    'Windows Installer (.exe)',
                    res.windowsInstallerUrl!,
                  ),
                  const SizedBox(height: 10),
                ],
                _linkBox(
                  context,
                  'GitHub Releases',
                  res.releaseUrl ?? kReleasesUrl,
                ),
              ],
              const SizedBox(height: 12),
              const Text(
                'Desktop installs upgrade in place when you run a newer installer while keeping your saved proofs. Web and classroom LAN setups pick up new levels automatically when the server is updated.',
                style: TextStyle(
                  fontSize: 12.2,
                  color: ScratchPalette.inkMuted,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _checking ? null : () => unawaited(_runCheck()),
          child: const Text('Check Again'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Close'),
        ),
      ],
    );
  }
}
