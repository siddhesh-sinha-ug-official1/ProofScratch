import 'dart:math' as math;
import 'dart:ui' show PointMode;

import 'package:material_ui/material_ui.dart';

import 'theme.dart';

enum ScratchShape { hat, stack, cap, cHeader, cFoot }

/// Classic Scratch 3.0 dotted workspace grid background batched into a single
/// `canvas.drawPoints` call for smooth scrolling at 60+ fps.
class DotGridPainter extends CustomPainter {
  const DotGridPainter({
    this.spacing = 22,
    this.dotColor = ScratchPalette.canvasDot,
  });

  final double spacing;
  final Color dotColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0 || spacing <= 0) return;
    final paint = Paint()
      ..color = dotColor
      ..strokeWidth = 2.7
      ..strokeCap = StrokeCap.round;

    final points = <Offset>[];
    for (double y = spacing / 2; y < size.height; y += spacing) {
      for (double x = spacing / 2; x < size.width; x += spacing) {
        points.add(Offset(x, y));
      }
    }
    if (points.isNotEmpty) {
      canvas.drawPoints(PointMode.points, points, paint);
    }
  }

  @override
  bool shouldRepaint(covariant DotGridPainter oldDelegate) =>
      oldDelegate.spacing != spacing || oldDelegate.dotColor != dotColor;
}

/// Draws authentic Scratch 3.0 interlocking block silhouettes.
///
/// The bottom puzzle bump extends cleanly into `[h, h + notchDepth]` so
/// consecutive blocks in a `Column` interlock flush with accurate layout heights
/// and zero hit-test drift (no `Transform.translate` hacks required).
class ScratchBlockPainter extends CustomPainter {
  const ScratchBlockPainter({
    required this.shape,
    required this.fillColor,
    required this.borderColor,
    this.isError = false,
    this.isSelected = false,
  });

  final ScratchShape shape;
  final Color fillColor;
  final Color borderColor;
  final bool isError;
  final bool isSelected;

  static const double notchDepth = 5.5;
  static const double notchStart = 18.0;
  static const double notchSlant = 4.0;
  static const double notchFlat = 18.0;
  static const double radius = 8.0;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    if (w <= 0 || h <= 0) return;
    final path = _buildPath(w, h);

    canvas.drawShadow(path, Colors.black.withValues(alpha: 0.13), 2.5, false);

    final fillPaint = Paint()
      ..color = fillColor
      ..style = PaintingStyle.fill;
    canvas.drawPath(path, fillPaint);

    // Subtle top sheen for Scratch 3.0 tactile depth
    final sheenPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.14)
      ..style = PaintingStyle.fill;
    canvas.save();
    canvas.clipPath(path);
    canvas.drawRect(
      Rect.fromLTWH(0, 0, w, shape == ScratchShape.hat ? 14 : 5),
      sheenPaint,
    );
    canvas.restore();

    final strokeColor = isError
        ? const Color(0xFFDC2626)
        : (isSelected ? const Color(0xFF0F172A) : borderColor);
    final strokePaint = Paint()
      ..color = strokeColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = (isError || isSelected) ? 2.6 : 1.5
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(path, strokePaint);
  }

  Path _buildPath(double w, double h) {
    // Clamp narrow/short geometry to a clean rounded rect so notches never invert
    if (w < 66 || h < 16) {
      final r = math.min(radius, math.min(w / 2, h / 2));
      return Path()
        ..addRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(0, 0, w, h),
            Radius.circular(r),
          ),
        );
    }

    final path = Path();
    final hasTopNotch =
        shape != ScratchShape.hat && shape != ScratchShape.cFoot;
    final hasBottomBump = shape != ScratchShape.cap;
    final topY = shape == ScratchShape.hat ? 10.0 : 0.0;

    if (shape == ScratchShape.hat) {
      path.moveTo(0, topY + radius);
      path.quadraticBezierTo(0, topY, radius, topY);
      path.quadraticBezierTo(w * 0.25, -4, w * 0.48, topY);
      path.lineTo(w - radius, topY);
      path.quadraticBezierTo(w, topY, w, topY + radius);
    } else if (shape == ScratchShape.cFoot) {
      path.moveTo(0, 0);
      path.lineTo(w - radius, 0);
      path.quadraticBezierTo(w, 0, w, radius.clamp(0, h / 2));
    } else {
      path.moveTo(0, radius);
      path.quadraticBezierTo(0, 0, radius, 0);
      if (hasTopNotch) {
        path.lineTo(notchStart, 0);
        path.lineTo(notchStart + notchSlant, notchDepth);
        path.lineTo(notchStart + notchSlant + notchFlat, notchDepth);
        path.lineTo(notchStart + notchSlant * 2 + notchFlat, 0);
      }
      path.lineTo(w - radius, 0);
      path.quadraticBezierTo(w, 0, w, radius);
    }

    // Right edge
    final br = (h / 2) < radius ? h / 2 : radius;
    path.lineTo(w, h - br);
    path.quadraticBezierTo(w, h, w - br, h);

    // Bottom edge: bump protrudes into [h, h + notchDepth] to interlock flush
    if (hasBottomBump) {
      final bumpLeft =
          shape == ScratchShape.cHeader ? notchStart + 14.0 : notchStart;
      path.lineTo(bumpLeft + notchSlant * 2 + notchFlat, h);
      path.lineTo(bumpLeft + notchSlant + notchFlat, h + notchDepth);
      path.lineTo(bumpLeft + notchSlant, h + notchDepth);
      path.lineTo(bumpLeft, h);
    }

    path.lineTo(br, h);
    path.quadraticBezierTo(0, h, 0, h - br);
    path.close();
    return path;
  }

  @override
  bool shouldRepaint(covariant ScratchBlockPainter oldDelegate) =>
      oldDelegate.shape != shape ||
      oldDelegate.fillColor != fillColor ||
      oldDelegate.borderColor != borderColor ||
      oldDelegate.isError != isError ||
      oldDelegate.isSelected != isSelected;
}

class ScratchBlockFrame extends StatelessWidget {
  const ScratchBlockFrame({
    super.key,
    required this.shape,
    required this.fillColor,
    required this.borderColor,
    required this.child,
    this.foregroundColor = Colors.white,
    this.isError = false,
    this.isSelected = false,
    this.padding,
  });

  final ScratchShape shape;
  final Color fillColor;
  final Color borderColor;
  final Color foregroundColor;
  final Widget child;
  final bool isError;
  final bool isSelected;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final topPad = shape == ScratchShape.hat
        ? 16.0
        : (shape == ScratchShape.cFoot ? 2.0 : 10.0);
    const bottomPad = 9.0;
    return CustomPaint(
      painter: ScratchBlockPainter(
        shape: shape,
        fillColor: fillColor,
        borderColor: borderColor,
        isError: isError,
        isSelected: isSelected,
      ),
      child: Material(
        type: MaterialType.transparency,
        child: Padding(
          padding: padding ?? EdgeInsets.fromLTRB(12, topPad, 10, bottomPad),
          child: DefaultTextStyle.merge(
            style: TextStyle(
              color: foregroundColor,
              fontWeight: FontWeight.w700,
              fontSize: 13.5,
            ),
            child: IconTheme.merge(
              data: IconThemeData(color: foregroundColor),
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}
