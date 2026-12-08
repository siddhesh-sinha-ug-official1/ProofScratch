import 'package:material_ui/material_ui.dart';

import '../../../../domain/models/step_node.dart';
import '../../../core/theme.dart';

/// Drag payload carried when dragging Scratch blocks from the Block Tray
/// or reordering existing blocks directly on the proof canvas.
sealed class BlockDragData {
  const BlockDragData({
    required this.label,
    required this.fill,
    required this.border,
    required this.fg,
  });

  final String label;
  final Color fill;
  final Color border;
  final Color fg;
}

final class PaletteBlockDragData extends BlockDragData {
  const PaletteBlockDragData({
    required this.buildNode,
    required super.label,
    required super.fill,
    required super.border,
    required super.fg,
  });

  final StepNode Function() buildNode;
}

final class StackBlockDragData extends BlockDragData {
  const StackBlockDragData({
    required this.stepKey,
    required this.branchKey,
    required this.index,
    required super.label,
    required super.fill,
    required super.border,
    required super.fg,
  });

  final String stepKey;
  final String branchKey;
  final int index;
}

/// Tactile floating block feedback rendered beneath the pointer during drag.
class DraggedBlockFeedback extends StatelessWidget {
  const DraggedBlockFeedback({super.key, required this.data});

  final BlockDragData data;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      elevation: 6,
      shadowColor: ScratchPalette.inkDark.withValues(alpha: 0.25),
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        decoration: BoxDecoration(
          color: data.fill,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: data.border, width: 1.8),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.drag_indicator_rounded, size: 16, color: data.fg),
            const SizedBox(width: 6),
            Text(
              data.label,
              style: mathMonoBoldStyle.copyWith(
                color: data.fg,
                fontSize: 13,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Accessible 32×32 circular action button embedded on canvas proof blocks.
class SmallBlockAction extends StatelessWidget {
  const SmallBlockAction({
    super.key,
    required this.tooltip,
    required this.icon,
    required this.fg,
    required this.onTap,
  });

  final String tooltip;
  final IconData icon;
  final Color fg;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: onTap != null,
        label: tooltip,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(999),
            child: SizedBox(
              width: 32,
              height: 32,
              child: Center(
                child: Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    color: Colors.black
                        .withValues(alpha: onTap == null ? 0.08 : 0.22),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    icon,
                    size: 15,
                    color: fg.withValues(alpha: onTap == null ? 0.45 : 1.0),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Scratch-style parameter slot or static label inside a snapped proof block.
///
/// Interactive editable parameters (`editable: true`, `faint: false`) render as
/// crisp warm-white pills; optional placeholders (`faint: true`) render as
/// translucent slots; read-only rule identifiers (`editable: false`) render as
/// flat tinted tags so clickable slots remain visually unmistakable.
class BlockPillSlot extends StatelessWidget {
  const BlockPillSlot({
    super.key,
    required this.text,
    this.faint = false,
    this.editable = true,
    this.tooltip,
  });

  final String text;
  final bool faint;
  final bool editable;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final BoxDecoration decoration;
    final Color textColor;

    if (!editable) {
      decoration = BoxDecoration(
        color: Colors.black.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(6),
      );
      textColor = Colors.white;
    } else if (faint) {
      decoration = BoxDecoration(
        color: Colors.black.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.3),
        ),
      );
      textColor = Colors.white.withValues(alpha: 0.94);
    } else {
      decoration = BoxDecoration(
        color: ScratchPalette.panelBg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: Colors.black.withValues(alpha: 0.18),
        ),
      );
      textColor = ScratchPalette.inkDark;
    }

    final pill = Container(
      padding: EdgeInsets.symmetric(
        horizontal: editable ? 8.5 : 7,
        vertical: 3.5,
      ),
      decoration: decoration,
      child: Text(
        text,
        style: mathMonoBoldStyle.copyWith(
          fontSize: 12,
          color: textColor,
        ),
      ),
    );
    return tooltip == null ? pill : Tooltip(message: tooltip!, child: pill);
  }
}

/// Drop-insertion hairline bar shown between blocks during an active drag.
class DropInsertionIndicator extends StatelessWidget {
  const DropInsertionIndicator({super.key, required this.visible});

  final bool visible;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 110),
      height: visible ? 10 : 0,
      margin:
          visible ? const EdgeInsets.symmetric(vertical: 3) : EdgeInsets.zero,
      decoration: visible
          ? BoxDecoration(
              color: ScratchPalette.brandInk.withValues(alpha: 0.22),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: ScratchPalette.brandInk, width: 2),
            )
          : null,
    );
  }
}
