import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../../core/theme.dart';

/// Reusable section heading with colored accent dot.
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
            width: 9,
            height: 9,
            decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w900,
                letterSpacing: 0.6,
                color: ScratchPalette.inkMuted,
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
                    style: mathMonoStyle.copyWith(
                      color: foreground,
                      fontSize: 12.4,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  if (subtitle != null && subtitle!.isNotEmpty)
                    Text(
                      subtitle!,
                      style: TextStyle(
                        color: foreground.withValues(alpha: 0.92),
                        fontSize: 10.8,
                        fontWeight: FontWeight.w600,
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
    return SimpleDialog(
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
      children: [
        for (final item in choices)
          SimpleDialogOption(
            onPressed: () => Navigator.of(context).pop(item.value),
            child: Row(
              children: [
                Text(
                  item.label,
                  style: mathMonoStyle.copyWith(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: item.accentColor ?? ScratchPalette.inkDark,
                  ),
                ),
                if (item.detail.isNotEmpty) ...[
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      item.detail,
                      overflow: TextOverflow.ellipsis,
                      style: mathMonoStyle.copyWith(
                        fontSize: 12.5,
                        color: ScratchPalette.inkMuted,
                      ),
                    ),
                  ),
                ],
              ],
            ),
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
  String successMessage = 'Copied to clipboard!',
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
