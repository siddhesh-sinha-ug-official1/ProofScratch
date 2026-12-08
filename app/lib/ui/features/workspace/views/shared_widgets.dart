import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme.dart';

/// Reusable section heading with subtle category dot.
class SectionHeader extends StatelessWidget {
  const SectionHeader(
    this.text,
    this.dotColor, {
    super.key,
    this.trailing,
  });

  final String text;
  final Color dotColor;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.55,
                color: ScratchPalette.inkSubtle,
              ),
            ),
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

/// Accessible Scratch-style action chip button with minimum 40px touch height.
class ScratchChipButton extends StatelessWidget {
  const ScratchChipButton({
    super.key,
    required this.label,
    required this.color,
    required this.onTap,
    this.foreground = Colors.white,
    this.borderColor,
    this.subtitle,
    this.semanticLabel,
  });

  final String label;
  final Color color;
  final Color foreground;
  final Color? borderColor;
  final String? subtitle;
  final String? semanticLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: semanticLabel ?? (subtitle != null ? '$label: $subtitle' : label),
      child: Material(
        color: color,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 40),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                border: borderColor != null
                    ? Border.all(color: borderColor!, width: 1.5)
                    : null,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    label,
                    style: mathMonoBoldStyle.copyWith(
                      color: foreground,
                      fontSize: 12.2,
                    ),
                  ),
                  if (subtitle != null && subtitle!.isNotEmpty)
                    Text(
                      subtitle!,
                      style: TextStyle(
                        color: foreground.withValues(alpha: 0.9),
                        fontSize: 10.8,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Choice item for [AssumptionPickerDialog].
class PickerChoice {
  const PickerChoice({
    required this.value,
    required this.label,
    this.detail = '',
    this.accentColor,
  });

  final String value;
  final String label;
  final String detail;
  final Color? accentColor;
}

/// Shared accessible picker dialog for selecting a Goal, assumption, or object.
class AssumptionPickerDialog extends StatelessWidget {
  const AssumptionPickerDialog({
    super.key,
    required this.title,
    required this.choices,
  });

  final String title;
  final List<PickerChoice> choices;

  static Future<String?> show({
    required BuildContext context,
    required String title,
    required List<PickerChoice> choices,
  }) {
    return showDialog<String>(
      context: context,
      builder: (_) => AssumptionPickerDialog(title: title, choices: choices),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
      contentPadding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
      content: SizedBox(
        width: 420,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 360),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final item in choices)
                  InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: () => Navigator.of(context).pop(item.value),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      child: Row(
                        children: [
                          if (item.detail.isEmpty)
                            Expanded(
                              child: Text(
                                item.label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: mathMonoBoldStyle.copyWith(
                                  fontSize: 13,
                                  color: item.accentColor ??
                                      ScratchPalette.inkDark,
                                ),
                              ),
                            )
                          else ...[
                            Flexible(
                              fit: FlexFit.loose,
                              child: ConstrainedBox(
                                constraints:
                                    const BoxConstraints(maxWidth: 150),
                                child: Text(
                                  item.label,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: mathMonoBoldStyle.copyWith(
                                    fontSize: 13,
                                    color: item.accentColor ??
                                        ScratchPalette.inkDark,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                item.detail,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: mathMonoStyle.copyWith(
                                  fontSize: 12.2,
                                  color: ScratchPalette.inkMuted,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
      ],
    );
  }
}

/// Copies [text] to clipboard, falling back to a clear manual-copy notice if
/// the browser or platform blocks clipboard write access.
Future<void> copyToClipboardWithFallback(
  BuildContext context,
  String text, {
  String successMessage = 'Copied to clipboard.',
}) async {
  try {
    await Clipboard.setData(ClipboardData(text: text));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(successMessage)));
  } catch (_) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text(
            'Clipboard access was blocked by the browser. Select and copy the text manually.',
          ),
        ),
      );
  }
}
