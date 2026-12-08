import 'package:flutter/material.dart';

import '../../domain/models/step_node.dart';

/// Accessible Scratch 3.0 vibrant block palette (WCAG AA >= 4.5:1 text contrast).
class ScratchPalette {
  const ScratchPalette._();

  static const darkGoldInk = Color(0xFF3B1A00);
  static const darkPillScrim = Color(0x38000000);

  // Block category fills + darker 3D borders + accessible foreground ink
  static const hatFill = Color(0xFFFFBF00);
  static const hatBorder = Color(0xFFCC9900);

  static const controlFill = Color(0xFFF59E0B);
  static const controlBorder = Color(0xFFC27803);

  static const motionFill = Color(0xFF1D5FD6);
  static const motionBorder = Color(0xFF1547A3);

  static const finishFill = Color(0xFF157330);
  static const finishBorder = Color(0xFF0E5422);

  static const assumptionFill = Color(0xFF0B7E62);
  static const assumptionBorder = Color(0xFF075C47);

  static const purpleFill = Color(0xFF7B42EA);
  static const purpleBorder = Color(0xFF5D29C2);

  static const logicFill = Color(0xFF4350D1);
  static const logicBorder = Color(0xFF2F3BA6);

  static const orangeFill = Color(0xFFA64400);
  static const orangeBorder = Color(0xFF7D3300);

  static const cyanFill = Color(0xFF0E7490);
  static const cyanBorder = Color(0xFF0A556B);

  // Studio UI neutrals
  static const canvasBg = Color(0xFFF3F6FC);
  static const canvasDot = Color(0xFFD5DFEF);
  static const panelBg = Colors.white;
  static const borderLight = Color(0xFFE2E8F0);
  static const inkDark = Color(0xFF1E293B);
  static const inkMuted = Color(0xFF475569);

  // Status accents
  static const successBg = Color(0xFFECFDF5);
  static const successBorder = Color(0xFF34D399);
  static const successInk = Color(0xFF065F46);

  static const errorBg = Color(0xFFFEF2F2);
  static const errorBorder = Color(0xFFF87171);
  static const errorInk = Color(0xFF991B1B);

  static const warnBg = Color(0xFFFFFBEB);
  static const warnBorder = Color(0xFFF59E0B);
  static const warnInk = Color(0xFF78350F);

  static const diffHighlightBg = Color(0xFFFEF08A);
  static const diffHighlightInk = Color(0xFF713F12);

  /// Whether [kind] renders as a flat-bottom Scratch finish cap block.
  static bool isFinishCapForKind(TacticKind? kind) => switch (kind) {
        TacticKind.rfl ||
        TacticKind.exact ||
        TacticKind.decide ||
        TacticKind.trivial ||
        TacticKind.contradiction =>
          true,
        _ => false,
      };

  static ({Color fill, Color border, Color fg}) colorsForKind(
    String kind, {
    bool isAssumption = false,
  }) {
    final parsed = TacticKind.tryParse(kind);
    return switch (parsed) {
      TacticKind.rfl ||
      TacticKind.exact ||
      TacticKind.decide ||
      TacticKind.trivial ||
      TacticKind.contradiction =>
        (fill: finishFill, border: finishBorder, fg: Colors.white),
      TacticKind.induction => (
          fill: controlFill,
          border: controlBorder,
          fg: darkGoldInk
        ),
      TacticKind.cases => (
          fill: purpleFill,
          border: purpleBorder,
          fg: Colors.white
        ),
      TacticKind.constructor => (
          fill: orangeFill,
          border: orangeBorder,
          fg: Colors.white
        ),
      TacticKind.rw => isAssumption
          ? (fill: assumptionFill, border: assumptionBorder, fg: Colors.white)
          : (fill: motionFill, border: motionBorder, fg: Colors.white),
      TacticKind.intro ||
      TacticKind.apply ||
      TacticKind.use ||
      TacticKind.left ||
      TacticKind.right ||
      TacticKind.symm ||
      TacticKind.simpAdd ||
      TacticKind.contrapose ||
      TacticKind.have =>
        (fill: logicFill, border: logicBorder, fg: Colors.white),
      null => (fill: motionFill, border: motionBorder, fg: Colors.white),
    };
  }

  static Color accentForPack(String packId) => switch (packId) {
        'nng4' => motionFill,
        'set_theory' => assumptionFill,
        'logic' => purpleFill,
        'linalg' => orangeFill,
        'real_analysis' => logicFill,
        _ => motionFill,
      };

  /// Darker ink shade guaranteed >= 4.5:1 WCAG AA contrast on tinted pack chips/buttons.
  static Color accentInkForPack(String packId) => switch (packId) {
        'nng4' => motionBorder,
        'set_theory' => assumptionBorder,
        'logic' => purpleBorder,
        'linalg' => orangeBorder,
        'real_analysis' => logicBorder,
        _ => motionBorder,
      };

  static String iconForPack(String packId) => switch (packId) {
        'nng4' => '🔢',
        'set_theory' => '⭕',
        'logic' => '⚡',
        'linalg' => '📐',
        'real_analysis' => '📈',
        _ => '🧩',
      };
}

const TextStyle mathMonoStyle = TextStyle(
  fontFamily: 'Consolas',
  fontFamilyFallback: ['Cascadia Code', 'JetBrains Mono', 'Menlo', 'monospace'],
  fontWeight: FontWeight.w600,
);

ThemeData buildProofScratchTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: ScratchPalette.motionFill,
    brightness: Brightness.light,
    surface: ScratchPalette.panelBg,
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: ScratchPalette.canvasBg,
    appBarTheme: const AppBarTheme(
      backgroundColor: ScratchPalette.motionFill,
      foregroundColor: Colors.white,
      elevation: 0,
      surfaceTintColor: Colors.transparent,
    ),
    cardTheme: CardThemeData(
      color: Colors.white,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: ScratchPalette.borderLight),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: const Color(0xFFF8FAFC),
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: ScratchPalette.borderLight),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: ScratchPalette.borderLight),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide:
            const BorderSide(color: ScratchPalette.motionFill, width: 1.8),
      ),
    ),
    chipTheme: ChipThemeData(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
    ),
  );
}
