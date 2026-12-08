import 'package:material_ui/material_ui.dart';

import '../../domain/models/step_node.dart';

/// Vivid Scratch 3.0 block & studio palette (WCAG AA >= 4.5:1 text contrast).
class ScratchPalette {
  const ScratchPalette._();

  // Crisp bright studio surfaces (classic 2010s Scratch sky-paper & pure white)
  static const canvasBg = Color(0xFFF3F6FC);
  static const canvasDot = Color(0xFFD0DCF0);
  static const panelBg = Color(0xFFFFFFFF);
  static const surfaceMuted = Color(0xFFEEF3FB);
  static const borderLight = Color(0xFFDCE4F2);
  static const borderStrong = Color(0xFFBACAE4);
  static const inkDark = Color(0xFF172033);
  static const inkMuted = Color(0xFF475569);
  static const inkSubtle = Color(0xFF64748B);
  static const brandInk = Color(0xFF1D5FD6);
  static const darkPillScrim = Color(0x38000000);

  // Vivid Scratch 3.0 block pigments + deeper 3D borders
  static const darkGoldInk = Color(0xFF3B1A00);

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

  static const orangeFill = Color(0xFFC2410C);
  static const orangeBorder = Color(0xFF8C2D08);

  static const cyanFill = Color(0xFF0E7490);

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
          fg: darkGoldInk,
        ),
      TacticKind.cases => (
          fill: purpleFill,
          border: purpleBorder,
          fg: Colors.white,
        ),
      TacticKind.constructor => (
          fill: orangeFill,
          border: orangeBorder,
          fg: Colors.white,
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
        _ => brandInk,
      };

  /// Darker ink shade guaranteed >= 4.5:1 WCAG AA contrast on warm paper tiles.
  static Color accentInkForPack(String packId) => switch (packId) {
        'nng4' => motionBorder,
        'set_theory' => assumptionBorder,
        'logic' => purpleBorder,
        'linalg' => orangeBorder,
        'real_analysis' => logicBorder,
        _ => brandInk,
      };

  /// Typographic mathematical emblem for each course pack.
  static String symbolForPack(String packId) => switch (packId) {
        'nng4' => 'ℕ',
        'set_theory' => '∪',
        'logic' => '→',
        'linalg' => '⟨·,·⟩',
        'real_analysis' => 'ℝ',
        _ => '⊢',
      };

  static IconData worldIconData(String worldId) => switch (worldId) {
        'tutorial' => Icons.explore_outlined,
        'addition' => Icons.add_circle_outline_rounded,
        'multiplication' => Icons.close_rounded,
        'power' => Icons.superscript_rounded,
        'implication' => Icons.arrow_forward_rounded,
        'algorithm' => Icons.memory_rounded,
        'adv_addition' => Icons.functions_rounded,
        'less_or_equal' => Icons.balance_rounded,
        'adv_multiplication' => Icons.workspace_premium_outlined,
        'subset' => Icons.filter_tilt_shift_rounded,
        'complement' => Icons.contrast_rounded,
        'intersection' => Icons.join_inner_rounded,
        'union' => Icons.join_full_rounded,
        'demorgan' => Icons.account_tree_outlined,
        'logic_imp' => Icons.east_rounded,
        'logic_and' => Icons.merge_type_rounded,
        'logic_or' => Icons.call_split_rounded,
        'logic_neg' => Icons.block_rounded,
        'vector_spaces' => Icons.north_east_rounded,
        'subspaces' => Icons.layers_outlined,
        'linear_maps' => Icons.swap_horiz_rounded,
        'inner_products' => Icons.architecture_rounded,
        'inequalities' => Icons.straighten_rounded,
        'sequences' => Icons.timeline_rounded,
        'limit_laws' => Icons.trending_up_rounded,
        _ => Icons.public_rounded,
      };
}

const TextStyle mathMonoStyle = TextStyle(
  fontFamily: 'DejaVuSansMono',
  fontFamilyFallback: ['DejaVuSans', 'monospace'],
  fontWeight: FontWeight.w400,
);

const TextStyle mathMonoBoldStyle = TextStyle(
  fontFamily: 'DejaVuSansMono',
  fontFamilyFallback: ['DejaVuSans', 'monospace'],
  fontWeight: FontWeight.w700,
);

ThemeData buildProofScratchTheme() {
  const brandTint = Color(0xFFE0ECFF);
  const scheme = ColorScheme.light(
    primary: ScratchPalette.brandInk,
    onPrimary: Colors.white,
    primaryContainer: brandTint,
    onPrimaryContainer: ScratchPalette.motionBorder,
    secondary: ScratchPalette.assumptionFill,
    onSecondary: Colors.white,
    secondaryContainer: ScratchPalette.surfaceMuted,
    onSecondaryContainer: ScratchPalette.inkDark,
    tertiary: ScratchPalette.orangeFill,
    onTertiary: Colors.white,
    tertiaryContainer: ScratchPalette.warnBg,
    onTertiaryContainer: ScratchPalette.warnInk,
    error: ScratchPalette.errorInk,
    onError: Colors.white,
    errorContainer: ScratchPalette.errorBg,
    onErrorContainer: ScratchPalette.errorInk,
    surface: ScratchPalette.panelBg,
    onSurface: ScratchPalette.inkDark,
    surfaceDim: Color(0xFFE6ECF7),
    surfaceBright: ScratchPalette.panelBg,
    surfaceContainerLowest: Color(0xFFFFFFFF),
    surfaceContainerLow: ScratchPalette.panelBg,
    surfaceContainer: ScratchPalette.canvasBg,
    surfaceContainerHigh: ScratchPalette.surfaceMuted,
    surfaceContainerHighest: Color(0xFFE3ECFA),
    onSurfaceVariant: ScratchPalette.inkMuted,
    outline: ScratchPalette.borderStrong,
    outlineVariant: ScratchPalette.borderLight,
    shadow: Color(0x26172033),
    scrim: Color(0x66172033),
    inverseSurface: ScratchPalette.inkDark,
    onInverseSurface: Colors.white,
    inversePrimary: Color(0xFF93C5FD),
    surfaceTint: Colors.transparent,
  );

  return ThemeData(
    useMaterial3: true,
    fontFamily: 'DejaVuSans',
    fontFamilyFallback: const ['DejaVuSansMono'],
    colorScheme: scheme,
    scaffoldBackgroundColor: ScratchPalette.canvasBg,
    appBarTheme: const AppBarTheme(
      backgroundColor: ScratchPalette.motionFill,
      foregroundColor: Colors.white,
      elevation: 0,
      scrolledUnderElevation: 0,
      surfaceTintColor: Colors.transparent,
      iconTheme: IconThemeData(color: Colors.white),
      actionsIconTheme: IconThemeData(color: Colors.white),
      shape: Border(
        bottom: BorderSide(color: ScratchPalette.motionBorder),
      ),
    ),
    cardTheme: CardThemeData(
      color: ScratchPalette.panelBg,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: ScratchPalette.borderLight),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: ScratchPalette.panelBg,
      surfaceTintColor: Colors.transparent,
      elevation: 6,
      shadowColor: const Color(0x331C1917),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: ScratchPalette.borderLight),
      ),
      titleTextStyle: const TextStyle(
        fontFamily: 'DejaVuSans',
        fontFamilyFallback: ['DejaVuSansMono'],
        fontSize: 17.5,
        fontWeight: FontWeight.w700,
        color: ScratchPalette.inkDark,
      ),
      contentTextStyle: const TextStyle(
        fontFamily: 'DejaVuSans',
        fontFamilyFallback: ['DejaVuSansMono'],
        fontSize: 13.5,
        color: ScratchPalette.inkMuted,
        height: 1.45,
      ),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.disabled)) {
          return ScratchPalette.surfaceMuted;
        }
        return ScratchPalette.panelBg;
      }),
      trackColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) {
          return ScratchPalette.brandInk;
        }
        return ScratchPalette.borderStrong;
      }),
      trackOutlineColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) {
          return ScratchPalette.brandInk;
        }
        return ScratchPalette.borderStrong;
      }),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        backgroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return brandTint;
          if (states.contains(WidgetState.disabled)) {
            return ScratchPalette.surfaceMuted;
          }
          return ScratchPalette.panelBg;
        }),
        foregroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return ScratchPalette.brandInk;
          }
          if (states.contains(WidgetState.disabled)) {
            return ScratchPalette.inkSubtle;
          }
          return ScratchPalette.inkMuted;
        }),
        side: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return const BorderSide(color: ScratchPalette.brandInk);
          }
          return const BorderSide(color: ScratchPalette.borderStrong);
        }),
        overlayColor: WidgetStatePropertyAll(
          ScratchPalette.brandInk.withValues(alpha: 0.08),
        ),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: ScratchPalette.surfaceMuted,
      selectedColor: brandTint,
      disabledColor: ScratchPalette.surfaceMuted,
      surfaceTintColor: Colors.transparent,
      checkmarkColor: ScratchPalette.brandInk,
      side: const BorderSide(color: ScratchPalette.borderLight),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      labelStyle: const TextStyle(
        fontFamily: 'DejaVuSans',
        fontFamilyFallback: ['DejaVuSansMono'],
        fontSize: 12.2,
        fontWeight: FontWeight.w600,
        color: ScratchPalette.inkDark,
      ),
      secondaryLabelStyle: const TextStyle(
        fontFamily: 'DejaVuSans',
        fontFamilyFallback: ['DejaVuSansMono'],
        fontSize: 12.2,
        fontWeight: FontWeight.w700,
        color: ScratchPalette.brandInk,
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: ScratchPalette.brandInk,
        foregroundColor: ScratchPalette.panelBg,
        disabledBackgroundColor: ScratchPalette.borderLight,
        disabledForegroundColor: ScratchPalette.inkSubtle,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        textStyle: const TextStyle(
          fontFamily: 'DejaVuSans',
          fontFamilyFallback: ['DejaVuSansMono'],
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: ScratchPalette.inkDark,
        backgroundColor: ScratchPalette.panelBg,
        side: const BorderSide(color: ScratchPalette.borderStrong),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        textStyle: const TextStyle(
          fontFamily: 'DejaVuSans',
          fontFamilyFallback: ['DejaVuSansMono'],
          fontWeight: FontWeight.w600,
        ),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: ScratchPalette.brandInk,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        textStyle: const TextStyle(
          fontFamily: 'DejaVuSans',
          fontFamilyFallback: ['DejaVuSansMono'],
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
    tabBarTheme: const TabBarThemeData(
      labelColor: ScratchPalette.brandInk,
      unselectedLabelColor: ScratchPalette.inkMuted,
      indicatorColor: ScratchPalette.brandInk,
      dividerColor: ScratchPalette.borderLight,
      labelStyle: TextStyle(
        fontFamily: 'DejaVuSans',
        fontFamilyFallback: ['DejaVuSansMono'],
        fontSize: 13,
        fontWeight: FontWeight.w700,
      ),
      unselectedLabelStyle: TextStyle(
        fontFamily: 'DejaVuSans',
        fontFamilyFallback: ['DejaVuSansMono'],
        fontSize: 13,
        fontWeight: FontWeight.w600,
      ),
    ),
    dividerTheme: const DividerThemeData(
      color: ScratchPalette.borderLight,
      thickness: 1,
      space: 1,
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: ScratchPalette.inkDark,
      contentTextStyle: const TextStyle(
        fontFamily: 'DejaVuSans',
        fontFamilyFallback: ['DejaVuSansMono'],
        fontSize: 13,
        color: ScratchPalette.panelBg,
      ),
      actionTextColor: ScratchPalette.diffHighlightBg,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: ScratchPalette.panelBg,
      surfaceTintColor: Colors.transparent,
      elevation: 4,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: ScratchPalette.borderLight),
      ),
      textStyle: const TextStyle(
        fontFamily: 'DejaVuSans',
        fontFamilyFallback: ['DejaVuSansMono'],
        fontSize: 13.5,
        color: ScratchPalette.inkDark,
      ),
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: ScratchPalette.brandInk,
      linearTrackColor: ScratchPalette.surfaceMuted,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: ScratchPalette.surfaceMuted,
      isDense: true,
      hintStyle: const TextStyle(color: ScratchPalette.inkSubtle),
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
            const BorderSide(color: ScratchPalette.brandInk, width: 1.6),
      ),
    ),
  );
}
