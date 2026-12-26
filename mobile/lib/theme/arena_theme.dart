/// BRUSAN · Arena & Silicio v1.2 design tokens, stage gradients, and dark theme.
///
/// Strict dark-only palette (`#121110`), `0px` structural container radius,
/// and `9999px` pill/circle interactive controls.
library;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/stage.dart';

abstract final class ArenaTheme {
  // Core Arena & Silicio v1.2 tokens
  static const Color bgDark = Color(0xFF121110);
  static const Color surface = Color(0xFF24201B);
  static const Color surfaceElevated = Color(0xFF1E1B17);
  static const Color textLight = Color(0xFFF4F1EA);
  static const Color textMuted = Color(0xA6F4F1EA); // rgba(244,241,234,0.65)
  static const Color textDim = Color(0x8CF4F1EA); // rgba(244,241,234,0.55)

  static const Color accent = Color(0xFFD4A359);
  static const Color accentGlow = Color(0x40D4A359); // rgba(212,163,89,0.25)
  static const Color secondary = Color(0xFF2589BD);
  static const Color secondaryPeak = Color(0xFF58C2F5);
  static const Color secondaryGlow = Color(0x4D2589BD); // rgba(37,137,189,0.30)

  static const Color error = Color(0xFFE8A0A0);

  static const Color border = Color(0x14F4F1EA); // rgba(244,241,234,0.08)
  static const Color borderStrong = Color(0x6BF4F1EA); // rgba(244,241,234,0.42)
  static const Color borderAccent = Color(0x66D4A359); // rgba(212,163,89,0.40)
  static const Color borderCobalt = Color(0x662589BD); // rgba(37,137,189,0.40)

  // Translucent card & modal glass surfaces
  static const Color glassSurface = Color(0xAD1E1B17); // rgba(30,27,23,0.68)
  static const Color glassSurfaceHover = Color(0xC724201B); // rgba(36,32,27,0.78)
  static const Color glassPillBg = Color(0xB324201B); // rgba(36,32,27,0.70)
  static const Color glassDialog = Color(0xCC171512); // rgba(23,21,18,0.80)

  // Typography families bundled in pubspec.yaml
  static const String fontDisplay = 'Outfit';
  static const String fontBody = 'PlusJakartaSans';

  // Geometry invariants
  static const double radiusSharp = 0.0;
  static const double radiusPill = 9999.0;
  static const double minTapTarget = 44.0;
  static const double hairlineWidth = 1.0;

  static const List<FontFeature> tabularFigures = [
    FontFeature.tabularFigures(),
  ];

  // Paper elevation shadows
  static const List<BoxShadow> shadowPaperSm = [
    BoxShadow(
      color: Color(0x9E000000),
      offset: Offset(0, 1),
      blurRadius: 2,
    ),
    BoxShadow(
      color: Color(0x94000000),
      offset: Offset(0, 4),
      blurRadius: 8,
      spreadRadius: -2,
    ),
  ];

  static const List<BoxShadow> shadowPaperMd = [
    BoxShadow(
      color: Color(0xA3000000),
      offset: Offset(0, 2),
      blurRadius: 4,
    ),
    BoxShadow(
      color: Color(0xAD000000),
      offset: Offset(0, 8),
      blurRadius: 16,
      spreadRadius: -4,
    ),
  ];

  static const List<BoxShadow> shadowPaperLg = [
    BoxShadow(
      color: Color(0xA8000000),
      offset: Offset(0, 4),
      blurRadius: 8,
    ),
    BoxShadow(
      color: Color(0xD1000000),
      offset: Offset(0, 16),
      blurRadius: 30,
      spreadRadius: -8,
    ),
  ];

  static TextStyle displayStyle({
    double size = 20,
    FontWeight weight = FontWeight.w700,
    Color color = textLight,
    double? height,
    double? letterSpacing,
    bool tabular = false,
  }) {
    return TextStyle(
      fontFamily: fontDisplay,
      fontSize: size,
      fontWeight: weight,
      color: color,
      height: height,
      letterSpacing: letterSpacing,
      fontFeatures: tabular ? tabularFigures : null,
    );
  }

  static TextStyle bodyStyle({
    double size = 14,
    FontWeight weight = FontWeight.w400,
    Color color = textLight,
    double? height,
    double? letterSpacing,
    bool tabular = false,
  }) {
    return TextStyle(
      fontFamily: fontBody,
      fontSize: size,
      fontWeight: weight,
      color: color,
      height: height,
      letterSpacing: letterSpacing,
      fontFeatures: tabular ? tabularFigures : null,
    );
  }

  // Stage-aware poster ink helpers
  static Color posterInk(StageId stageId) {
    return stageDefinitionFor(stageId).isDarkInk ? bgDark : textLight;
  }

  static Color posterInkMuted(StageId stageId) {
    return stageDefinitionFor(stageId).isDarkInk
        ? bgDark.withValues(alpha: 0.72)
        : textLight.withValues(alpha: 0.72);
  }

  static Color posterChipBg(StageId stageId) {
    return stageDefinitionFor(stageId).isDarkInk
        ? const Color(0x38F4F1EA)
        : const Color(0x52121110);
  }

  static Color posterChipBorder(StageId stageId) {
    return stageDefinitionFor(stageId).isDarkInk
        ? bgDark.withValues(alpha: 0.24)
        : textLight.withValues(alpha: 0.18);
  }

  static Color posterDivider(StageId stageId) {
    return stageDefinitionFor(stageId).isDarkInk
        ? bgDark.withValues(alpha: 0.18)
        : textLight.withValues(alpha: 0.16);
  }

  static List<Shadow> posterTextShadows(StageId stageId) {
    if (stageDefinitionFor(stageId).isDarkInk) return const [];
    return const [
      Shadow(
        color: Color(0x73000000),
        offset: Offset(0, 2),
        blurRadius: 12,
      ),
    ];
  }

  /// Vertical base gradient matching `.poster-stage-layer[data-stage="..."]` in `styles.css`.
  static LinearGradient stageGradient(StageId stageId) {
    switch (stageId) {
      case StageId.amanecer:
        return const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          stops: [0.0, 0.46, 1.0],
          colors: [Color(0xFF161411), Color(0xFF24201B), Color(0xFF5B482C)],
        );
      case StageId.despejado:
        return const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          stops: [0.0, 0.54, 1.0],
          colors: [Color(0xFFD4A359), Color(0xFFDFBC84), Color(0xFFF4F1EA)],
        );
      case StageId.parcial:
        return const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          stops: [0.0, 0.58, 1.0],
          colors: [Color(0xFF1B5C7F), Color(0xFF24201B), Color(0xFF4A3B26)],
        );
      case StageId.cubierto:
        return const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          stops: [0.0, 0.48, 1.0],
          colors: [Color(0xFF1A1918), Color(0xFF2F2C27), Color(0xFF141311)],
        );
      case StageId.niebla:
        return const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          stops: [0.0, 0.52, 1.0],
          colors: [Color(0xFF1E1B17), Color(0xFF342F29), Color(0xFF191714)],
        );
      case StageId.lluvia:
        return const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          stops: [0.0, 0.44, 0.92],
          colors: [Color(0xFF195E82), Color(0xFF174E6B), Color(0xFF121110)],
        );
      case StageId.tormenta:
        return const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          stops: [0.0, 0.42, 0.92],
          colors: [Color(0xFF0F2736), Color(0xFF194B66), Color(0xFF121110)],
        );
      case StageId.nieve:
        return const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          stops: [0.0, 0.52, 1.0],
          colors: [Color(0xFF2F3A44), Color(0xFF1E252B), Color(0xFF121110)],
        );
      case StageId.viento:
        return const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          stops: [0.0, 0.52, 1.0],
          colors: [Color(0xFF173D52), Color(0xFF24201B), Color(0xFF493A25)],
        );
      case StageId.noche:
        return const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          stops: [0.0, 0.52, 1.0],
          colors: [Color(0xFF121110), Color(0xFF161C22), Color(0xFF13212C)],
        );
    }
  }

  /// Ambient radial bloom overlaid atop [stageGradient], matching `styles.css`.
  static RadialGradient stageRadialGlow(StageId stageId) {
    switch (stageId) {
      case StageId.amanecer:
        return const RadialGradient(
          center: Alignment(0.0, -0.52),
          radius: 0.95,
          stops: [0.0, 1.0],
          colors: [Color(0x2ED4A359), Color(0x00D4A359)],
        );
      case StageId.despejado:
        return const RadialGradient(
          center: Alignment(0.0, -0.44),
          radius: 1.05,
          stops: [0.0, 1.0],
          colors: [Color(0x5CFFFDF8), Color(0x00D4A359)],
        );
      case StageId.parcial:
        return const RadialGradient(
          center: Alignment(0.04, -0.44),
          radius: 0.88,
          stops: [0.0, 1.0],
          colors: [Color(0x2ED4A359), Color(0x00D4A359)],
        );
      case StageId.cubierto:
        return const RadialGradient(
          center: Alignment(0.0, -0.56),
          radius: 0.92,
          stops: [0.0, 1.0],
          colors: [Color(0x14F4F1EA), Color(0x00F4F1EA)],
        );
      case StageId.niebla:
        return const RadialGradient(
          center: Alignment(0.0, -0.32),
          radius: 0.95,
          stops: [0.0, 1.0],
          colors: [Color(0x1AF4F1EA), Color(0x00F4F1EA)],
        );
      case StageId.lluvia:
        return const RadialGradient(
          center: Alignment(0.0, -0.32),
          radius: 1.02,
          stops: [0.0, 1.0],
          colors: [Color(0x3D2589BD), Color(0x002589BD)],
        );
      case StageId.tormenta:
        return const RadialGradient(
          center: Alignment(0.0, -0.40),
          radius: 0.88,
          stops: [0.0, 1.0],
          colors: [Color(0x38D4A359), Color(0x00D4A359)],
        );
      case StageId.nieve:
        return const RadialGradient(
          center: Alignment(0.0, -0.44),
          radius: 0.95,
          stops: [0.0, 1.0],
          colors: [Color(0x24F4F1EA), Color(0x00F4F1EA)],
        );
      case StageId.viento:
        return const RadialGradient(
          center: Alignment(0.20, -0.40),
          radius: 0.95,
          stops: [0.0, 1.0],
          colors: [Color(0x2E58C2F5), Color(0x0058C2F5)],
        );
      case StageId.noche:
        return const RadialGradient(
          center: Alignment(0.0, -0.44),
          radius: 0.98,
          stops: [0.0, 1.0],
          colors: [Color(0x292589BD), Color(0x002589BD)],
        );
    }
  }

  /// Classic Material dark theme aligned with Arena & Silicio v1.2 invariants.
  static ThemeData buildDarkTheme() {
    const colorScheme = ColorScheme.dark(
      primary: accent,
      onPrimary: bgDark,
      secondary: secondary,
      onSecondary: textLight,
      tertiary: secondaryPeak,
      onTertiary: bgDark,
      error: error,
      onError: bgDark,
      surface: surface,
      onSurface: textLight,
      surfaceContainerLowest: bgDark,
      surfaceContainerLow: Color(0xFF171512),
      surfaceContainer: surfaceElevated,
      surfaceContainerHigh: surface,
      surfaceContainerHighest: Color(0xFF2F2A24),
      outline: borderStrong,
      outlineVariant: border,
    );

    final textTheme = TextTheme(
      displayLarge: displayStyle(
        size: 56,
        weight: FontWeight.w900,
        height: 0.94,
        letterSpacing: -1.8,
      ),
      displayMedium: displayStyle(
        size: 42,
        weight: FontWeight.w900,
        height: 0.94,
        letterSpacing: -1.4,
      ),
      displaySmall: displayStyle(
        size: 32,
        weight: FontWeight.w800,
        height: 1.0,
        letterSpacing: -0.9,
      ),
      headlineMedium: displayStyle(
        size: 24,
        weight: FontWeight.w700,
        height: 1.15,
        letterSpacing: -0.4,
      ),
      headlineSmall: displayStyle(
        size: 20,
        weight: FontWeight.w700,
        height: 1.2,
        letterSpacing: -0.2,
      ),
      titleLarge: displayStyle(
        size: 18,
        weight: FontWeight.w700,
        height: 1.25,
      ),
      titleMedium: bodyStyle(
        size: 15,
        weight: FontWeight.w600,
        height: 1.35,
      ),
      titleSmall: bodyStyle(
        size: 13,
        weight: FontWeight.w600,
        height: 1.35,
        letterSpacing: 0.4,
      ),
      bodyLarge: bodyStyle(size: 16, weight: FontWeight.w400, height: 1.5),
      bodyMedium: bodyStyle(size: 14, weight: FontWeight.w400, height: 1.5),
      bodySmall: bodyStyle(
        size: 12,
        weight: FontWeight.w400,
        color: textMuted,
        height: 1.4,
      ),
      labelLarge: bodyStyle(
        size: 13,
        weight: FontWeight.w600,
        letterSpacing: 0.6,
      ),
      labelMedium: bodyStyle(
        size: 12,
        weight: FontWeight.w600,
        color: textMuted,
        letterSpacing: 0.8,
      ),
      labelSmall: bodyStyle(
        size: 11,
        weight: FontWeight.w700,
        color: textDim,
        letterSpacing: 1.1,
      ),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: bgDark,
      canvasColor: bgDark,
      fontFamily: fontBody,
      textTheme: textTheme,
      appBarTheme: AppBarTheme(
        backgroundColor: bgDark,
        foregroundColor: textLight,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        systemOverlayStyle: const SystemUiOverlayStyle(
          statusBarBrightness: Brightness.dark,
          statusBarIconBrightness: Brightness.light,
          systemNavigationBarColor: bgDark,
          systemNavigationBarIconBrightness: Brightness.light,
        ),
        titleTextStyle: displayStyle(size: 18, weight: FontWeight.w700),
      ),
      cardTheme: const CardThemeData(
        color: glassSurface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.zero,
          side: BorderSide(color: border),
        ),
      ),
      dialogTheme: const DialogThemeData(
        backgroundColor: surfaceElevated,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.zero,
          side: BorderSide(color: borderStrong),
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: surfaceElevated,
        modalBackgroundColor: surfaceElevated,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.zero,
          side: BorderSide(color: border),
        ),
      ),
      dividerTheme: const DividerThemeData(
        color: border,
        thickness: 1,
        space: 1,
      ),
      iconTheme: const IconThemeData(color: textLight, size: 20),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: surface,
        contentTextStyle: bodyStyle(size: 13, color: textLight),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.zero,
          side: BorderSide(color: borderAccent),
        ),
        behavior: SnackBarBehavior.floating,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surfaceElevated,
        hintStyle: bodyStyle(size: 14, color: textDim),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        border: const OutlineInputBorder(
          borderRadius: BorderRadius.zero,
          borderSide: BorderSide(color: borderStrong),
        ),
        enabledBorder: const OutlineInputBorder(
          borderRadius: BorderRadius.zero,
          borderSide: BorderSide(color: border),
        ),
        focusedBorder: const OutlineInputBorder(
          borderRadius: BorderRadius.zero,
          borderSide: BorderSide(color: accent, width: 1.5),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: const Color(0x8C121110),
        selectedColor: accent.withValues(alpha: 0.16),
        disabledColor: surfaceElevated,
        side: const BorderSide(color: border),
        shape: const StadiumBorder(),
        labelStyle: bodyStyle(size: 13, weight: FontWeight.w500, color: textMuted),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: accent,
          foregroundColor: bgDark,
          minimumSize: const Size(minTapTarget, minTapTarget),
          shape: const StadiumBorder(),
          textStyle: bodyStyle(
            size: 13,
            weight: FontWeight.w700,
            color: bgDark,
            letterSpacing: 0.6,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: textLight,
          minimumSize: const Size(minTapTarget, minTapTarget),
          side: const BorderSide(color: borderStrong),
          shape: const StadiumBorder(),
          textStyle: bodyStyle(
            size: 13,
            weight: FontWeight.w600,
            color: textLight,
            letterSpacing: 0.5,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: accent,
          minimumSize: const Size(minTapTarget, minTapTarget),
          shape: const StadiumBorder(),
          textStyle: bodyStyle(size: 13, weight: FontWeight.w600, color: accent),
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return bgDark;
          return textMuted;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return accent;
          return surface;
        }),
        trackOutlineColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return accent;
          return borderStrong;
        }),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: bgDark,
        indicatorColor: accent.withValues(alpha: 0.16),
        indicatorShape: const StadiumBorder(),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return bodyStyle(
            size: 11,
            weight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? accent : textMuted,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            color: selected ? accent : textMuted,
            size: 22,
          );
        }),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: accent,
        linearTrackColor: border,
      ),
    );
  }
}
