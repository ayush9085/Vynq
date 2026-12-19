import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'theme_controller.dart';

class VynkSpacing {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 20;
  static const double xxl = 24;
  static const double section = 32;
  static const double hero = 40;
  static const double screen = 48;
}

class VynkRadius {
  static const double xs = 6;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 20;
}

class VynkTypography {
  static TextStyle display(BuildContext context) => GoogleFonts.outfit(
        fontSize: 30,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.6,
        height: 1.15,
        color: VynkColors.textPrimary,
      );

  static TextStyle pageTitle(BuildContext context) => GoogleFonts.outfit(
        fontSize: 22,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.3,
        height: 1.2,
        color: VynkColors.textPrimary,
      );

  static TextStyle sectionHeading(BuildContext context) => GoogleFonts.outfit(
        fontSize: 16,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.1,
        height: 1.25,
        color: VynkColors.textPrimary,
      );

  static TextStyle profileName(BuildContext context, {double fontSize = 26}) =>
      GoogleFonts.outfit(
        fontSize: fontSize,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.4,
        height: 1.15,
        color: VynkColors.textPrimary,
      );

  static TextStyle body(BuildContext context) => GoogleFonts.outfit(
        fontSize: 15,
        fontWeight: FontWeight.w400,
        height: 1.48,
        color: VynkColors.textPrimary,
      );

  static TextStyle bodySecondary(BuildContext context) => GoogleFonts.outfit(
        fontSize: 14,
        fontWeight: FontWeight.w400,
        height: 1.45,
        color: VynkColors.textSecondary,
      );

  static TextStyle label(BuildContext context) => GoogleFonts.outfit(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.3,
        color: VynkColors.textSecondary,
      );

  static TextStyle metadata(BuildContext context) => GoogleFonts.outfit(
        fontSize: 12,
        fontWeight: FontWeight.w500,
        height: 1.3,
        color: VynkColors.textMuted,
      );

  static TextStyle button(BuildContext context) => GoogleFonts.outfit(
        fontSize: 15,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.1,
        height: 1.2,
      );

  static TextStyle caption(BuildContext context) => GoogleFonts.outfit(
        fontSize: 11,
        fontWeight: FontWeight.w500,
        height: 1.3,
        color: VynkColors.textMuted,
      );
}

class VynkColors {
  static bool get isDark => VynkThemeController.instance.isDark;

  // Dynamic surface & text tokens: 90% neutral canvas, 8% elevated surfaces, 2% accent.
  static Color get background =>
      isDark ? const Color(0xFF09090A) : const Color(0xFFFAF9FB);
  static Color get surface =>
      isDark ? const Color(0xFF121214) : const Color(0xFFFFFFFF);
  static Color get surfaceLight =>
      isDark ? const Color(0xFF1A1A1E) : const Color(0xFFF3F2F5);
  static Color get card =>
      isDark ? const Color(0xFF121214) : const Color(0xFFFFFFFF);

  // Accent colors (shared semantic brand palette)
  static const primary = Color(0xFFFF4D67); // Vynk coral-pink
  static const primaryLight = Color(0xFFFF7B93);
  static const accent = Color(0xFF7C3AED); // Vynk violet
  static const accentLight = Color(0xFFA78BFA);
  static const gold = Color(0xFFF59E0B);
  static const superLike = Color(0xFF3B82F6);
  static const like = Color(0xFFFF4D67);
  static const pass = Color(0xFF71717A);
  static const nope = Color(0xFFEF4444);

  // Text
  static Color get textPrimary =>
      isDark ? const Color(0xFFF5F5F5) : const Color(0xFF111113);
  static Color get textSecondary =>
      isDark ? const Color(0xFFA1A1AA) : const Color(0xFF52525B);
  static Color get textMuted =>
      isDark ? const Color(0xFF71717A) : const Color(0xFF8B8B94);

  // Surfaces & borders
  static Color get cardElevated =>
      isDark ? const Color(0xFF1A1A1E) : const Color(0xFFF7F6F9);
  static const success = Color(0xFF10B981);
  static Color get borderSubtle =>
      isDark ? const Color(0x14FFFFFF) : const Color(0x14111113);
  static const borderFocus = Color(0x66FF4D67);

  // Gradients (reserved strictly for special brand accents)
  static const heroGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFFF4D67), Color(0xFF7C3AED)],
  );

  static LinearGradient get cardGradient => LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: isDark
        ? const [Color(0xFF121214), Color(0xFF161619)]
        : const [Color(0xFFFFFFFF), Color(0xFFF7F6F9)],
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
        ? const [Color(0x14FFFFFF), Color(0x06FFFFFF)]
        : const [Color(0xF0FFFFFF), Color(0xDCF7F6F9)],
  );

  // Restrained shadows (no aggressive neon glows)
  static List<BoxShadow> primaryGlow({double opacity = 0.16}) => [
    BoxShadow(
      color: primary.withValues(alpha: opacity * 0.6),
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
    double blurRadius = 18,
    Offset offset = const Offset(0, 6),
  }) => [
    BoxShadow(
      color: (tint ?? (isDark ? const Color(0xFF000000) : const Color(0xFF18181B)))
          .withValues(alpha: isDark ? (opacity ?? 0.36) : ((opacity ?? 0.36) * 0.22)),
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
  final bg = dark ? const Color(0xFF09090A) : const Color(0xFFFAF9FB);
  final surface = dark ? const Color(0xFF121214) : const Color(0xFFFFFFFF);
  final surfaceLight = dark ? const Color(0xFF1A1A1E) : const Color(0xFFF3F2F5);
  final card = dark ? const Color(0xFF121214) : const Color(0xFFFFFFFF);
  final textPrimary = dark ? const Color(0xFFF5F5F5) : const Color(0xFF111113);
  final textSecondary = dark ? const Color(0xFFA1A1AA) : const Color(0xFF52525B);
  final textMuted = dark ? const Color(0xFF71717A) : const Color(0xFF8B8B94);
  final borderSubtle = dark ? const Color(0x14FFFFFF) : const Color(0x14111113);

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
    dividerTheme: DividerThemeData(
      color: borderSubtle,
      thickness: 1,
      space: 1,
    ),
    textTheme: GoogleFonts.outfitTextTheme(
      TextTheme(
        displayLarge: TextStyle(
          fontWeight: FontWeight.w700,
          color: textPrimary,
          letterSpacing: -0.6,
        ),
        displayMedium: TextStyle(
          fontWeight: FontWeight.w700,
          color: textPrimary,
          letterSpacing: -0.4,
        ),
        headlineLarge: TextStyle(
          fontWeight: FontWeight.w700,
          color: textPrimary,
          letterSpacing: -0.3,
        ),
        headlineMedium: TextStyle(
          fontWeight: FontWeight.w600,
          color: textPrimary,
          letterSpacing: -0.2,
        ),
        headlineSmall: TextStyle(
          fontWeight: FontWeight.w600,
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
        borderRadius: BorderRadius.circular(VynkRadius.md),
        borderSide: BorderSide(color: borderSubtle),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(VynkRadius.md),
        borderSide: BorderSide(color: borderSubtle),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(VynkRadius.md),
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
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(VynkRadius.md),
        ),
        textStyle: const TextStyle(
          fontWeight: FontWeight.w600,
          fontSize: 15,
          letterSpacing: 0.1,
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(50),
        side: BorderSide(color: borderSubtle),
        foregroundColor: textPrimary,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(VynkRadius.md),
        ),
        textStyle: const TextStyle(
          fontWeight: FontWeight.w600,
          fontSize: 15,
          letterSpacing: 0.1,
        ),
      ),
    ),
    cardTheme: CardThemeData(
      color: card,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(VynkRadius.lg),
        side: BorderSide(color: borderSubtle),
      ),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      centerTitle: false,
      titleTextStyle: GoogleFonts.outfit(
        fontSize: 20,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.3,
        color: textPrimary,
      ),
      iconTheme: IconThemeData(color: textPrimary),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: surfaceLight,
      selectedColor: VynkColors.primary.withValues(alpha: 0.16),
      labelStyle: TextStyle(color: textPrimary, fontSize: 13),
      side: BorderSide(color: borderSubtle),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(VynkRadius.sm),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: surfaceLight,
      contentTextStyle: TextStyle(color: textPrimary),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(VynkRadius.md),
        side: BorderSide(color: borderSubtle),
      ),
      behavior: SnackBarBehavior.floating,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(VynkRadius.xl),
        side: BorderSide(color: borderSubtle),
      ),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: surface,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(VynkRadius.xl)),
      ),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(VynkRadius.md),
        side: BorderSide(color: borderSubtle),
      ),
    ),
    bottomNavigationBarTheme: BottomNavigationBarThemeData(
      backgroundColor: surface,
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

/// Restrained elevated container decoration (clean border, no heavy glass blur)
BoxDecoration glassDecoration({
  double opacity = 0.08,
  double borderRadius = VynkRadius.lg,
  Color borderColor = Colors.white,
  double borderOpacity = 0.08,
}) {
  return BoxDecoration(
    color: VynkColors.surface,
    borderRadius: BorderRadius.circular(borderRadius),
    border: Border.all(
      color: VynkColors.borderSubtle,
    ),
  );
}
