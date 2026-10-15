import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../theme.dart';

/// Exact normalized 88-point contour coordinates of the VYNK smile crescent
/// extracted directly from Concept A brand identity sheet.
class VynkSmileCrescent extends StatelessWidget {
  final double width;
  final double height;
  final Gradient? gradient;
  final Color? color;

  const VynkSmileCrescent({
    super.key,
    required this.width,
    required this.height,
    this.gradient,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size(width, height),
      painter: _VynkCrescentPainter(
        gradient: gradient,
        color: color,
      ),
    );
  }
}

class _VynkCrescentPainter extends CustomPainter {
  final Gradient? gradient;
  final Color? color;

  _VynkCrescentPainter({this.gradient, this.color});

  static const List<Offset> _pts = [
    Offset(0.8929, 0.0000), Offset(0.8810, 0.0262), Offset(0.8690, 0.0262),
    Offset(0.7738, 0.2369), Offset(0.7619, 0.2369), Offset(0.7262, 0.3158),
    Offset(0.7143, 0.3158), Offset(0.6905, 0.3684), Offset(0.6786, 0.3684),
    Offset(0.6667, 0.3947), Offset(0.6548, 0.3947), Offset(0.6429, 0.4211),
    Offset(0.6190, 0.4211), Offset(0.6071, 0.4473), Offset(0.5833, 0.4473),
    Offset(0.5714, 0.4738), Offset(0.5238, 0.4738), Offset(0.5119, 0.5000),
    Offset(0.4405, 0.5000), Offset(0.4286, 0.4738), Offset(0.3810, 0.4738),
    Offset(0.3690, 0.4473), Offset(0.3452, 0.4473), Offset(0.3333, 0.4211),
    Offset(0.3214, 0.4211), Offset(0.3095, 0.3947), Offset(0.2857, 0.3947),
    Offset(0.2619, 0.3420), Offset(0.2500, 0.3420), Offset(0.2381, 0.3158),
    Offset(0.2262, 0.3158), Offset(0.1905, 0.2369), Offset(0.1786, 0.2369),
    Offset(0.1190, 0.1053), Offset(0.1071, 0.1053), Offset(0.0952, 0.0789),
    Offset(0.0357, 0.0789), Offset(0.0238, 0.1053), Offset(0.0119, 0.1053),
    Offset(0.0000, 0.1316), Offset(0.0000, 0.2896), Offset(0.0119, 0.3158),
    Offset(0.0119, 0.3420), Offset(0.0357, 0.3947), Offset(0.0357, 0.4211),
    Offset(0.0595, 0.4738), Offset(0.0595, 0.5000), Offset(0.1667, 0.7369),
    Offset(0.1786, 0.7369), Offset(0.2024, 0.7896), Offset(0.2143, 0.7896),
    Offset(0.2381, 0.8420), Offset(0.2500, 0.8420), Offset(0.2619, 0.8684),
    Offset(0.2738, 0.8684), Offset(0.2857, 0.8947), Offset(0.3095, 0.8947),
    Offset(0.3214, 0.9211), Offset(0.3452, 0.9211), Offset(0.3571, 0.9474),
    Offset(0.4048, 0.9474), Offset(0.4167, 0.9738), Offset(0.5476, 0.9738),
    Offset(0.5595, 0.9474), Offset(0.6071, 0.9474), Offset(0.6190, 0.9211),
    Offset(0.6429, 0.9211), Offset(0.6548, 0.8947), Offset(0.6786, 0.8947),
    Offset(0.6905, 0.8684), Offset(0.7024, 0.8684), Offset(0.7143, 0.8420),
    Offset(0.7262, 0.8420), Offset(0.7500, 0.7896), Offset(0.7619, 0.7896),
    Offset(0.7857, 0.7369), Offset(0.7976, 0.7369), Offset(0.9167, 0.4738),
    Offset(0.9167, 0.4473), Offset(0.9524, 0.3684), Offset(0.9524, 0.3420),
    Offset(0.9643, 0.3158), Offset(0.9643, 0.2896), Offset(0.9762, 0.2632),
    Offset(0.9762, 0.2369), Offset(0.9881, 0.2104), Offset(0.9881, 0.0789),
    Offset(0.9524, 0.0000),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;
    final path = Path();
    path.moveTo(_pts[0].dx * size.width, _pts[0].dy * size.height);
    for (int i = 1; i < _pts.length; i++) {
      path.lineTo(_pts[i].dx * size.width, _pts[i].dy * size.height);
    }
    path.close();

    final paint = Paint()..style = PaintingStyle.fill;
    if (gradient != null) {
      paint.shader = gradient!.createShader(Rect.fromLTWH(0, 0, size.width, size.height));
    } else {
      paint.color = color ?? Colors.white;
    }
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _VynkCrescentPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.gradient != gradient;
}

/// Official VYNK Concept A Letter 'Y'
/// Features the gradient smile crescent on top and white vertical stem beneath
class VynkLetterY extends StatelessWidget {
  final double height;
  final Gradient? crescentGradient;
  final Color stemColor;

  const VynkLetterY({
    super.key,
    required this.height,
    this.crescentGradient,
    this.stemColor = Colors.white,
  });

  @override
  Widget build(BuildContext context) {
    final crescentHeight = height * 0.48;
    final crescentWidth = height * 1.08;
    final stemHeight = height * 0.40;
    final stemWidth = height * 0.26;

    return SizedBox(
      height: height,
      width: crescentWidth,
      child: Column(
        mainAxisSize: MainAxisSize.max,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          VynkSmileCrescent(
            width: crescentWidth,
            height: crescentHeight,
            gradient: crescentGradient ?? VynkColors.heroGradient,
          ),
          Container(
            width: stemWidth,
            height: stemHeight,
            decoration: BoxDecoration(
              color: stemColor,
              borderRadius: BorderRadius.circular(stemWidth * 0.12),
            ),
          ),
        ],
      ),
    );
  }
}

/// High-Fidelity Vector Wordmark: V (white), Y (gradient smile + white stem), N (white), K (white)
class VynkWordmark extends StatelessWidget {
  final double height;

  const VynkWordmark({super.key, this.height = 36});

  @override
  Widget build(BuildContext context) {
    final fontSize = height * 0.94;
    final letterStyle = GoogleFonts.outfit(
      fontSize: fontSize,
      fontWeight: FontWeight.w900,
      color: Colors.white,
      height: 1.0,
      letterSpacing: -0.5,
    );

    return SizedBox(
      height: height,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Text('V', style: letterStyle),
          SizedBox(width: height * 0.08),
          VynkLetterY(
            height: height * 0.88,
            crescentGradient: VynkColors.heroGradient,
            stemColor: Colors.white,
          ),
          SizedBox(width: height * 0.08),
          Text('NK', style: letterStyle),
        ],
      ),
    );
  }
}

/// Official VYNK Brand Logo Widget
/// Renders the exact concept wordmark asset with graceful vector fallback
class VynkLogo extends StatelessWidget {
  final double? height;
  final bool showTagline;
  final bool showSubtitle;
  final String? customTagline;

  const VynkLogo({
    super.key,
    this.height,
    this.showTagline = false,
    this.showSubtitle = false,
    this.customTagline,
  });

  @override
  Widget build(BuildContext context) {
    final double h = height ?? 38.0;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Image.asset(
          'assets/images/vynk_wordmark_transparent.png',
          height: h,
          fit: BoxFit.contain,
          errorBuilder: (context, error, stackTrace) {
            return VynkWordmark(height: h);
          },
        ),
        if (showTagline) ...[
          const SizedBox(height: 6),
          Text(
            customTagline ?? 'FIND SOMEONE WHO JUST GETS YOU.',
            textAlign: TextAlign.center,
            style: GoogleFonts.outfit(
              fontSize: 10,
              fontWeight: FontWeight.w800,
              letterSpacing: 2.2,
              color: VynkColors.textSecondary,
            ),
          ),
        ],
        if (showSubtitle) ...[
          const SizedBox(height: 6),
          Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                'PEOPLE',
                style: GoogleFonts.outfit(
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.5,
                  color: VynkColors.textMuted,
                ),
              ),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 6),
                child: Text('×', style: TextStyle(color: VynkColors.primary, fontSize: 12, fontWeight: FontWeight.bold)),
              ),
              Text(
                'PERSONALITY',
                style: GoogleFonts.outfit(
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.5,
                  color: VynkColors.textMuted,
                ),
              ),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 6),
                child: Text('×', style: TextStyle(color: VynkColors.accent, fontSize: 12, fontWeight: FontWeight.bold)),
              ),
              Text(
                'POSSIBILITY',
                style: GoogleFonts.outfit(
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.5,
                  color: VynkColors.textMuted,
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

/// Official VYNK App Icon Widget (Gradient, Dark, Mono)
enum VynkIconVariant { gradient, dark, mono }

class VynkAppIcon extends StatelessWidget {
  final double size;
  final VynkIconVariant variant;
  final double borderRadius;

  const VynkAppIcon({
    super.key,
    this.size = 56,
    this.variant = VynkIconVariant.gradient,
    this.borderRadius = 16,
  });

  @override
  Widget build(BuildContext context) {
    final assetPath = switch (variant) {
      VynkIconVariant.gradient => 'assets/images/vynk_icon_grad.png',
      VynkIconVariant.dark => 'assets/images/vynk_icon_dark.png',
      VynkIconVariant.mono => 'assets/images/vynk_icon_mono.png',
    };

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(borderRadius),
        boxShadow: variant == VynkIconVariant.gradient
            ? [
                BoxShadow(
                  color: VynkColors.primary.withValues(alpha: 0.35),
                  blurRadius: 16,
                  spreadRadius: 1,
                ),
              ]
            : null,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(borderRadius),
        child: Image.asset(
          assetPath,
          width: size,
          height: size,
          fit: BoxFit.cover,
          errorBuilder: (context, error, stackTrace) {
            return _buildVectorIcon(size, borderRadius, variant);
          },
        ),
      ),
    );
  }

  static Widget _buildVectorIcon(double size, double borderRadius, VynkIconVariant variant) {
    return switch (variant) {
      VynkIconVariant.gradient => Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            gradient: VynkColors.heroGradient,
            borderRadius: BorderRadius.circular(borderRadius),
          ),
          child: Center(
            child: VynkSmileCrescent(
              width: size * 0.52,
              height: size * 0.24,
              color: Colors.white,
            ),
          ),
        ),
      VynkIconVariant.dark => Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF221A30), Color(0xFF0F0C16)],
            ),
            borderRadius: BorderRadius.circular(borderRadius),
            border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
          ),
          child: Center(
            child: VynkSmileCrescent(
              width: size * 0.52,
              height: size * 0.24,
              gradient: VynkColors.heroGradient,
            ),
          ),
        ),
      VynkIconVariant.mono => Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: const Color(0xFF141414),
            borderRadius: BorderRadius.circular(borderRadius),
            border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
          ),
          child: Center(
            child: VynkSmileCrescent(
              width: size * 0.52,
              height: size * 0.24,
              color: Colors.white,
            ),
          ),
        ),
    };
  }
}

/// Glass Container with controlled backdrop filter and gradient borders
class VynkGlassCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final double borderRadius;
  final VoidCallback? onTap;
  final Color? backgroundColor;
  final double opacity;
  final Color? borderColor;
  final double borderWidth;
  final List<BoxShadow>? boxShadow;

  const VynkGlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
    this.margin,
    this.borderRadius = 24,
    this.onTap,
    this.backgroundColor,
    this.opacity = 0.08,
    this.borderColor,
    this.borderWidth = 1.0,
    this.boxShadow,
  });

  @override
  Widget build(BuildContext context) {
    Widget card = Container(
      margin: margin,
      decoration: BoxDecoration(
        color: backgroundColor ?? Colors.white.withValues(alpha: opacity),
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(
          color: borderColor ?? Colors.white.withValues(alpha: 0.12),
          width: borderWidth,
        ),
        boxShadow: boxShadow ??
            [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.3),
                blurRadius: 20,
                spreadRadius: 1,
              ),
            ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(borderRadius),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
          child: Padding(
            padding: padding,
            child: child,
          ),
        ),
      ),
    );

    if (onTap != null) {
      return GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: card,
      );
    }
    return card;
  }
}

/// Primary / Secondary / Outlined Button for Vynk
enum VynkButtonVariant { primary, secondary, outline, text }

class VynkButton extends StatefulWidget {
  final String label;
  final VoidCallback? onPressed;
  final bool loading;
  final IconData? icon;
  final VynkButtonVariant variant;
  final double height;
  final double? width;
  final double borderRadius;

  const VynkButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.loading = false,
    this.icon,
    this.variant = VynkButtonVariant.primary,
    this.height = 54,
    this.width,
    this.borderRadius = 27,
  });

  @override
  State<VynkButton> createState() => _VynkButtonState();
}

class _VynkButtonState extends State<VynkButton> {
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    final bool disabled = widget.onPressed == null || widget.loading;

    return AnimatedScale(
      scale: _isPressed && !disabled ? 0.97 : 1.0,
      duration: const Duration(milliseconds: 100),
      child: GestureDetector(
        onTapDown: (_) => setState(() => _isPressed = true),
        onTapUp: (_) => setState(() => _isPressed = false),
        onTapCancel: () => setState(() => _isPressed = false),
        onTap: disabled ? null : widget.onPressed,
        child: Container(
          width: widget.width ?? double.infinity,
          height: widget.height,
          decoration: _buildDecoration(disabled),
          child: Center(
            child: widget.loading
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      color: Colors.white,
                    ),
                  )
                : Row(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (widget.icon != null) ...[
                        Icon(
                          widget.icon,
                          size: 19,
                          color: _textColor(disabled),
                        ),
                        const SizedBox(width: 8),
                      ],
                      Text(
                        widget.label,
                        style: GoogleFonts.outfit(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.5,
                          color: _textColor(disabled),
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }

  BoxDecoration _buildDecoration(bool disabled) {
    switch (widget.variant) {
      case VynkButtonVariant.primary:
        return BoxDecoration(
          gradient: disabled ? null : VynkColors.heroGradient,
          color: disabled ? VynkColors.surfaceLight : null,
          borderRadius: BorderRadius.circular(widget.borderRadius),
          boxShadow: disabled
              ? null
              : [
                  BoxShadow(
                    color: VynkColors.primary.withValues(alpha: 0.4),
                    blurRadius: 18,
                    spreadRadius: 1,
                    offset: const Offset(0, 4),
                  ),
                ],
        );
      case VynkButtonVariant.secondary:
        return BoxDecoration(
          color: disabled
              ? VynkColors.surface.withValues(alpha: 0.5)
              : VynkColors.surfaceLight,
          borderRadius: BorderRadius.circular(widget.borderRadius),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.2),
            width: 1.5,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.25),
              blurRadius: 12,
              offset: const Offset(0, 3),
            ),
          ],
        );
      case VynkButtonVariant.outline:
        return BoxDecoration(
          color: disabled
              ? Colors.transparent
              : VynkColors.primary.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(widget.borderRadius),
          border: Border.all(
            color: disabled
                ? Colors.white.withValues(alpha: 0.2)
                : VynkColors.primary,
            width: 1.5,
          ),
        );
      case VynkButtonVariant.text:
        return const BoxDecoration(color: Colors.transparent);
    }
  }

  Color _textColor(bool disabled) {
    if (disabled) return Colors.white.withValues(alpha: 0.45);
    switch (widget.variant) {
      case VynkButtonVariant.primary:
        return Colors.white;
      case VynkButtonVariant.secondary:
        return Colors.white;
      case VynkButtonVariant.outline:
        return Colors.white;
      case VynkButtonVariant.text:
        return VynkColors.primary;
    }
  }
}

/// Personality type badge (e.g. ENFP, INTJ)
class VynkPersonalityBadge extends StatelessWidget {
  final String mbti;
  final double fontSize;
  final bool showGlow;
  final VoidCallback? onTap;

  const VynkPersonalityBadge({
    super.key,
    required this.mbti,
    this.fontSize = 12,
    this.showGlow = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final clean = mbti.trim().toUpperCase();
    final badge = Container(
      padding: EdgeInsets.symmetric(
        horizontal: fontSize * 0.9,
        vertical: fontSize * 0.35,
      ),
      decoration: BoxDecoration(
        color: VynkColors.accent.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(fontSize * 0.9),
        border: Border.all(
          color: VynkColors.accentLight.withValues(alpha: 0.4),
          width: 1,
        ),
        boxShadow: showGlow
            ? [
                BoxShadow(
                  color: VynkColors.accent.withValues(alpha: 0.3),
                  blurRadius: 10,
                  spreadRadius: 1,
                ),
              ]
            : null,
      ),
      child: Text(
        clean.isEmpty ? 'VYNK' : clean,
        style: GoogleFonts.outfit(
          fontSize: fontSize,
          fontWeight: FontWeight.w800,
          letterSpacing: 1.0,
          color: VynkColors.accentLight,
        ),
      ),
    );

    if (onTap != null) {
      return GestureDetector(onTap: onTap, child: badge);
    }
    return badge;
  }
}

/// Compatibility score pill or circle
class VynkCompatibilityBadge extends StatelessWidget {
  final int score;
  final double size;

  const VynkCompatibilityBadge({
    super.key,
    required this.score,
    this.size = 32,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        gradient: VynkColors.heroGradient,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: VynkColors.primary.withValues(alpha: 0.3),
            blurRadius: 8,
            spreadRadius: 1,
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.bolt_rounded, size: 14, color: Colors.white),
          const SizedBox(width: 4),
          Text(
            '$score%',
            style: GoogleFonts.outfit(
              color: Colors.white,
              fontWeight: FontWeight.w800,
              fontSize: 12,
              letterSpacing: 0.5,
            ),
          ),
        ],
      ),
    );
  }
}
