import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'theme_controller.dart';

class VynkColors {
  static bool get isDark => VynkThemeController.instance.isDark;

  // Dynamic surface & text tokens: clean Instagram/Tinder near-black dark mode + crisp white light mode
  static Color get background =>
      isDark ? const Color(0xFF0A0A0D) : const Color(0xFFFFFFFF);
  static Color get surface =>
      isDark ? const Color(0xFF141418) : const Color(0xFFF8F8FA);
  static Color get surfaceLight =>
      isDark ? const Color(0xFF1E1E24) : const Color(0xFFF1F1F5);
  static Color get card =>
      isDark ? const Color(0xFF141418) : const Color(0xFFFFFFFF);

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
      isDark ? const Color(0xFFF8FAFC) : const Color(0xFF111114);
  static Color get textSecondary =>
      isDark ? const Color(0xFFA1A1AA) : const Color(0xFF52525B);
  static Color get textMuted =>
      isDark ? const Color(0xFF71717A) : const Color(0xFF8E8E98);

  // Surfaces & borders
  static Color get cardElevated =>
      isDark ? const Color(0xFF1C1C22) : const Color(0xFFF5F5F8);
  static const success = Color(0xFF10B981);
  static Color get borderSubtle =>
      isDark ? const Color(0x14FFFFFF) : const Color(0x14111114);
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
        ? const [Color(0xFF141418), Color(0xFF1B1B22)]
        : const [Color(0xFFFFFFFF), Color(0xFFF5F5F8)],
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
        ? const [Color(0x18FFFFFF), Color(0x08FFFFFF)]
        : const [Color(0xF0FFFFFF), Color(0xDCF7F6F9)],
  );

  // Restrained consumer shadows (zero neon gaming spread)
  static List<BoxShadow> primaryGlow({double opacity = 0.16}) => [
    BoxShadow(
      color: primary.withValues(alpha: opacity * 0.65),
      blurRadius: 12,
      offset: const Offset(0, 4),
    ),
  ];

  static List<BoxShadow> accentGlow({double opacity = 0.14}) => [
    BoxShadow(
      color: accent.withValues(alpha: opacity * 0.55),
      blurRadius: 12,
      offset: const Offset(0, 4),
    ),
  ];

  static List<BoxShadow> surfaceShadow({
    Color? tint,
    double? opacity,
    double blurRadius = 16,
    Offset offset = const Offset(0, 4),
  }) => [
    BoxShadow(
      color: (tint ?? (isDark ? const Color(0xFF000000) : const Color(0xFF18181B)))
          .withValues(alpha: isDark ? (opacity ?? 0.34) : ((opacity ?? 0.34) * 0.18)),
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
  final bg = dark ? const Color(0xFF0A0A0D) : const Color(0xFFFFFFFF);
  final surface = dark ? const Color(0xFF141418) : const Color(0xFFF8F8FA);
  final surfaceLight = dark ? const Color(0xFF1E1E24) : const Color(0xFFF1F1F5);
  final card = dark ? const Color(0xFF141418) : const Color(0xFFFFFFFF);
  final textPrimary = dark ? const Color(0xFFF8FAFC) : const Color(0xFF111114);
  final textSecondary = dark ? const Color(0xFFA1A1AA) : const Color(0xFF52525B);
  final textMuted = dark ? const Color(0xFF71717A) : const Color(0xFF8E8E98);
  final borderSubtle = dark ? const Color(0x14FFFFFF) : const Color(0x14111114);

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
      fillColor: surfaceLight,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: borderSubtle),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: borderSubtle),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: VynkColors.primary, width: 1.4),
      ),
      hintStyle: TextStyle(
        color: textMuted.withValues(alpha: 0.78),
        fontSize: 14,
      ),
      prefixIconColor: textMuted,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        minimumSize: const Size.fromHeight(50),
        backgroundColor: VynkColors.primary,
        foregroundColor: Colors.white,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: const TextStyle(
          fontWeight: FontWeight.w700,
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
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: const TextStyle(
          fontWeight: FontWeight.w700,
          fontSize: 15,
          letterSpacing: 0.2,
        ),
      ),
    ),
    cardTheme: CardThemeData(
      color: card,
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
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
