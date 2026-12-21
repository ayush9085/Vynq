import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'theme_controller.dart';

class VynkSpacing {
  VynkSpacing._();
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 20;
  static const double xxl = 24;
  static const double section = 32;
}

class VynkRadii {
  VynkRadii._();
  static const double xs = 8;
  static const double sm = 12;
  static const double md = 16;
  static const double lg = 22;
  static const double pill = 999;
}

class VynkText {
  VynkText._();

  static TextStyle display(BuildContext? context) => GoogleFonts.outfit(
        fontSize: 28,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.6,
        height: 1.15,
        color: VynkColors.textPrimary,
      );

  static TextStyle screenTitle(BuildContext? context) => GoogleFonts.outfit(
        fontSize: 22,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.4,
        color: VynkColors.textPrimary,
      );

  static TextStyle sectionHeading(BuildContext? context) => GoogleFonts.outfit(
        fontSize: 16,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.2,
        color: VynkColors.textPrimary,
      );

  static TextStyle profileName(BuildContext? context, {double size = 24}) =>
      GoogleFonts.outfit(
        fontSize: size,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.35,
        color: VynkColors.textPrimary,
      );

  static TextStyle body(BuildContext? context, {Color? color}) =>
      GoogleFonts.outfit(
        fontSize: 14.5,
        fontWeight: FontWeight.w400,
        height: 1.45,
        color: color ?? VynkColors.textPrimary,
      );

  static TextStyle metadata(BuildContext? context, {Color? color}) =>
      GoogleFonts.outfit(
        fontSize: 12.5,
        fontWeight: FontWeight.w500,
        color: color ?? VynkColors.textSecondary,
      );

  static TextStyle label(BuildContext? context, {Color? color}) =>
      GoogleFonts.outfit(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.2,
        color: color ?? VynkColors.textSecondary,
      );

  static TextStyle caption(BuildContext? context, {Color? color}) =>
      GoogleFonts.outfit(
        fontSize: 11,
        fontWeight: FontWeight.w500,
        color: color ?? VynkColors.textMuted,
      );
}

class VynkColors {
  static bool get isDark => VynkThemeController.instance.isDark;

  // Dynamic surface & text tokens switching cleanly between Dark & Light modes.
  static Color get background =>
      isDark ? const Color(0xFF0D0D0D) : const Color(0xFFFAF9FB);
  static Color get surface =>
      isDark ? const Color(0xFF15151C) : const Color(0xFFFFFFFF);
  static Color get surfaceLight =>
      isDark ? const Color(0xFF1F1F29) : const Color(0xFFF3F1F6);
  static Color get card =>
      isDark ? const Color(0xFF15151C) : const Color(0xFFFFFFFF);

  // Accent colors (shared semantic brand palette)
  static const primary = Color(0xFFFF4D67); // hot coral-pink
  static const primaryLight = Color(0xFFFF7B93);
  static const accent = Color(0xFF7C3AED); // electric violet
  static const accentLight = Color(0xFFA78BFA);
  static const gold = Color(0xFFFFD700);
  static const superLike = Color(0xFF3B82F6);
  static const like = Color(0xFFFF4D67);
  static const pass = Color(0xFF6B7280);
  static const nope = Color(0xFFEF4444);

  // Text
  static Color get textPrimary =>
      isDark ? const Color(0xFFF9FAFB) : const Color(0xFF161421);
  static Color get textSecondary =>
      isDark ? const Color(0xFF9CA3AF) : const Color(0xFF56526A);
  static Color get textMuted =>
      isDark ? const Color(0xFF6B7280) : const Color(0xFF837F96);

  // Surfaces & borders
  static Color get cardElevated =>
      isDark ? const Color(0xFF1D1D27) : const Color(0xFFF7F5FA);
  static const success = Color(0xFF10B981);
  static Color get borderSubtle =>
      isDark ? const Color(0x16FFFFFF) : const Color(0x14161421);
  static const borderFocus = Color(0x66FF4D67);

  // Gradients
  static const heroGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFFF4D67), Color(0xFF7C3AED)],
  );

  static LinearGradient get cardGradient => LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: isDark
        ? const [Color(0xFF1A1A2E), Color(0xFF16213E)]
        : const [Color(0xFFFFFFFF), Color(0xFFF5F3F9)],
  );

  static const sunsetGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFFFF6B6B), Color(0xFFFF4D67), Color(0xFF7C3AED)],
  );

  static LinearGradient get glassGradient => LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: isDark
        ? const [Color(0x33FFFFFF), Color(0x0DFFFFFF)]
        : const [Color(0xCCFFFFFF), Color(0x99F6F4FA)],
  );

  // Shadows (restrained depth without neon bloom)
  static List<BoxShadow> primaryGlow({double opacity = 0.2}) => [
    BoxShadow(
      color: primary.withValues(alpha: opacity * 0.65),
      blurRadius: 12,
      spreadRadius: 0,
      offset: const Offset(0, 4),
    ),
  ];

  static List<BoxShadow> accentGlow({double opacity = 0.16}) => [
    BoxShadow(
      color: accent.withValues(alpha: opacity * 0.65),
      blurRadius: 12,
      spreadRadius: 0,
      offset: const Offset(0, 4),
    ),
  ];

  static List<BoxShadow> surfaceShadow({
    Color? tint,
    double? opacity,
    double blurRadius = 14,
    Offset offset = const Offset(0, 4),
  }) => [
    BoxShadow(
      color: (tint ?? (isDark ? const Color(0xFF000000) : const Color(0xFF161421)))
          .withValues(alpha: isDark ? (opacity ?? 0.26) : ((opacity ?? 0.26) * 0.16)),
      blurRadius: blurRadius,
      offset: offset,
    ),
  ];
}

ThemeData? _cachedDarkTheme;
ThemeData? _cachedLightTheme;

ThemeData buildTheme({bool? isDark}) {
  final dark = isDark ?? VynkColors.isDark;
  if (dark && _cachedDarkTheme != null) return _cachedDarkTheme!;
  if (!dark && _cachedLightTheme != null) return _cachedLightTheme!;
  final bg = dark ? const Color(0xFF0D0D0D) : const Color(0xFFFAF9FB);
  final surface = dark ? const Color(0xFF15151C) : const Color(0xFFFFFFFF);
  final surfaceLight = dark ? const Color(0xFF1F1F29) : const Color(0xFFF3F1F6);
  final card = dark ? const Color(0xFF15151C) : const Color(0xFFFFFFFF);
  final textPrimary = dark ? const Color(0xFFF9FAFB) : const Color(0xFF161421);
  final textSecondary = dark ? const Color(0xFF9CA3AF) : const Color(0xFF56526A);
  final textMuted = dark ? const Color(0xFF6B7280) : const Color(0xFF837F96);
  final borderSubtle = dark ? const Color(0x16FFFFFF) : const Color(0x14161421);

  final result = ThemeData(
    useMaterial3: true,
    brightness: dark ? Brightness.dark : Brightness.light,
    scaffoldBackgroundColor: bg,
    colorScheme: dark
        ? ColorScheme.dark(
            primary: VynkColors.primary,
            secondary: VynkColors.accent,
            surface: surface,
            onSurface: textPrimary,
          )
        : ColorScheme.light(
            primary: VynkColors.primary,
            secondary: VynkColors.accent,
            surface: surface,
            onSurface: textPrimary,
          ),
    textTheme: GoogleFonts.outfitTextTheme(
      TextTheme(
        displayLarge: TextStyle(
          fontWeight: FontWeight.w900,
          color: textPrimary,
          letterSpacing: -1,
        ),
        displayMedium: TextStyle(
          fontWeight: FontWeight.w800,
          color: textPrimary,
          letterSpacing: -0.5,
        ),
        headlineLarge: TextStyle(
          fontWeight: FontWeight.w800,
          color: textPrimary,
        ),
        headlineMedium: TextStyle(
          fontWeight: FontWeight.w700,
          color: textPrimary,
        ),
        headlineSmall: TextStyle(
          fontWeight: FontWeight.w700,
          color: textPrimary,
        ),
        titleLarge: TextStyle(
          fontWeight: FontWeight.w600,
          color: textPrimary,
        ),
        bodyLarge: TextStyle(color: textPrimary),
        bodyMedium: TextStyle(color: textSecondary),
        bodySmall: TextStyle(color: textMuted),
        labelLarge: TextStyle(
          fontWeight: FontWeight.w600,
          color: textPrimary,
        ),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: surfaceLight.withValues(alpha: dark ? 0.65 : 0.9),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(VynkRadii.sm),
        borderSide: BorderSide(color: borderSubtle),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(VynkRadii.sm),
        borderSide: BorderSide(color: borderSubtle),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(VynkRadii.sm),
        borderSide: const BorderSide(color: VynkColors.primary, width: 1.4),
      ),
      hintStyle: TextStyle(color: textMuted.withValues(alpha: 0.78)),
      prefixIconColor: textMuted,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        minimumSize: const Size.fromHeight(50),
        backgroundColor: VynkColors.primary,
        foregroundColor: Colors.white,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(VynkRadii.md),
        ),
        textStyle: const TextStyle(
          fontWeight: FontWeight.w600,
          fontSize: 15,
          letterSpacing: 0.2,
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(50),
        side: BorderSide(color: borderSubtle),
        foregroundColor: textPrimary,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(VynkRadii.md),
        ),
        textStyle: const TextStyle(
          fontWeight: FontWeight.w600,
          fontSize: 15,
          letterSpacing: 0.2,
        ),
      ),
    ),
    cardTheme: CardThemeData(
      color: card,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(VynkRadii.md),
      ),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      centerTitle: true,
      titleTextStyle: GoogleFonts.outfit(
        fontSize: 20,
        fontWeight: FontWeight.w700,
        color: textPrimary,
      ),
      iconTheme: IconThemeData(color: textPrimary),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: surfaceLight,
      selectedColor: VynkColors.primary.withValues(alpha: 0.2),
      labelStyle: TextStyle(color: textPrimary, fontSize: 13),
      side: BorderSide.none,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: surface,
      contentTextStyle: TextStyle(color: textPrimary),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      behavior: SnackBarBehavior.floating,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: surface,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: borderSubtle),
      ),
    ),
    bottomNavigationBarTheme: BottomNavigationBarThemeData(
      backgroundColor: Colors.transparent,
      selectedItemColor: VynkColors.primary,
      unselectedItemColor: textMuted,
      type: BottomNavigationBarType.fixed,
      elevation: 0,
    ),
  );
  if (dark) {
    _cachedDarkTheme = result;
  } else {
    _cachedLightTheme = result;
  }
  return result;
}

/// Glass-effect container decoration
BoxDecoration glassDecoration({
  double opacity = 0.08,
  double borderRadius = 20,
  Color borderColor = Colors.white,
  double borderOpacity = 0.1,
}) {
  return BoxDecoration(
    color: Colors.white.withValues(alpha: opacity),
    borderRadius: BorderRadius.circular(borderRadius),
    border: Border.all(
      color: borderColor.withValues(alpha: borderOpacity),
    ),
  );
}
