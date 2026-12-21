import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import '../motion.dart';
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
    Theme.of(context);
    final fontSize = height * 0.94;
    final letterColor = VynkColors.textPrimary;
    final letterStyle = GoogleFonts.outfit(
      fontSize: fontSize,
      fontWeight: FontWeight.w900,
      color: letterColor,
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
            stemColor: letterColor,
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
    Theme.of(context);
    final double h = height ?? 38.0;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        if (VynkColors.isDark)
          Image.asset(
            'assets/images/vynk_wordmark_transparent.png',
            height: h,
            fit: BoxFit.contain,
            errorBuilder: (context, error, stackTrace) {
              return VynkWordmark(height: h);
            },
          )
        else
          VynkWordmark(height: h),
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
  final bool enableBlur;
  final String? semanticLabel;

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
    this.enableBlur = false,
    this.semanticLabel,
  });

  @override
  Widget build(BuildContext context) {
    final resolvedFill = backgroundColor ??
        (enableBlur
            ? Colors.white.withValues(alpha: opacity)
            : Color.alphaBlend(
                Colors.white.withValues(alpha: opacity * 0.7),
                VynkColors.card.withValues(alpha: 0.92),
              ));

    Widget inner = Padding(
      padding: padding,
      child: child,
    );

    if (enableBlur) {
      inner = RepaintBoundary(
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
          child: inner,
        ),
      );
    }

    final Widget card = Container(
      margin: margin,
      decoration: BoxDecoration(
        color: resolvedFill,
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(
          color: borderColor ?? VynkColors.borderSubtle,
          width: borderWidth,
        ),
        boxShadow: boxShadow ??
            VynkColors.surfaceShadow(opacity: 0.32, blurRadius: 18),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(borderRadius),
        child: inner,
      ),
    );

    if (onTap != null) {
      return VynkScaleTap(
        onTap: onTap!,
        semanticLabel: semanticLabel,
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
  final bool success;
  final String? successLabel;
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
    this.success = false,
    this.successLabel,
    this.icon,
    this.variant = VynkButtonVariant.primary,
    this.height = 50,
    this.width,
    this.borderRadius = 16,
  });

  @override
  State<VynkButton> createState() => _VynkButtonState();
}

class _VynkButtonState extends State<VynkButton> {
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    final bool busy = widget.loading || widget.success;
    final bool disabled = widget.onPressed == null && !busy;
    final bool nonInteractive = widget.onPressed == null || busy;

    final Widget content;
    if (widget.success) {
      content = Row(
        key: const ValueKey('success'),
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const VynkCheckmarkDraw(size: 20, color: Colors.white),
          if (widget.successLabel != null) ...[
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                widget.successLabel!,
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.outfit(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.3,
                  color: Colors.white,
                ),
              ),
            ),
          ],
        ],
      );
    } else if (widget.loading) {
      content = SizedBox(
        key: const ValueKey('loading'),
        width: 22,
        height: 22,
        child: CircularProgressIndicator(
          strokeWidth: 2.5,
          color: _textColor(false),
        ),
      );
    } else {
      content = Row(
        key: ValueKey('idle_${widget.label}'),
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
          Flexible(
            child: Text(
              widget.label,
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.outfit(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.4,
                color: _textColor(disabled),
              ),
            ),
          ),
        ],
      );
    }

    return Semantics(
      button: true,
      enabled: !nonInteractive,
      label: widget.success ? (widget.successLabel ?? widget.label) : widget.label,
      child: AnimatedScale(
        scale: _isPressed && !nonInteractive ? 0.97 : 1.0,
        duration: VynkMotion.resolve(context, VynkMotion.instant),
        curve: VynkMotion.easeOut,
        child: GestureDetector(
          onTapDown: nonInteractive
              ? null
              : (_) => setState(() => _isPressed = true),
          onTapUp: nonInteractive
              ? null
              : (_) => setState(() => _isPressed = false),
          onTapCancel: nonInteractive
              ? null
              : () => setState(() => _isPressed = false),
          onTap: nonInteractive
              ? null
              : () {
                  HapticFeedback.lightImpact();
                  widget.onPressed?.call();
                },
          behavior: HitTestBehavior.opaque,
          child: AnimatedContainer(
            duration: VynkMotion.resolve(context, VynkMotion.normal),
            curve: VynkMotion.easeOut,
            width: widget.width ?? double.infinity,
            height: widget.height.clamp(48.0, 120.0),
            padding: const EdgeInsets.symmetric(horizontal: 18),
            decoration: _buildDecoration(disabled),
            child: Center(
              child: AnimatedSwitcher(
                duration: VynkMotion.resolve(context, VynkMotion.fast),
                switchInCurve: VynkMotion.easeOut,
                switchOutCurve: VynkMotion.easeIn,
                transitionBuilder: (child, anim) => FadeTransition(
                  opacity: anim,
                  child: ScaleTransition(
                    scale: Tween<double>(begin: 0.92, end: 1.0).animate(anim),
                    child: child,
                  ),
                ),
                child: content,
              ),
            ),
          ),
        ),
      ),
    );
  }

  BoxDecoration _buildDecoration(bool disabled) {
    if (widget.success) {
      return BoxDecoration(
        color: VynkColors.success,
        borderRadius: BorderRadius.circular(widget.borderRadius),
        boxShadow: [
          BoxShadow(
            color: VynkColors.success.withValues(alpha: 0.35),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      );
    }
    switch (widget.variant) {
      case VynkButtonVariant.primary:
        return BoxDecoration(
          gradient: disabled ? null : VynkColors.heroGradient,
          color: disabled ? VynkColors.surfaceLight : null,
          borderRadius: BorderRadius.circular(widget.borderRadius),
          boxShadow: disabled ? null : VynkColors.primaryGlow(opacity: 0.22),
        );
      case VynkButtonVariant.secondary:
        return BoxDecoration(
          color: disabled
              ? VynkColors.surface.withValues(alpha: 0.5)
              : VynkColors.surfaceLight,
          borderRadius: BorderRadius.circular(widget.borderRadius),
          border: Border.all(
            color: VynkColors.borderSubtle,
            width: 1,
          ),
        );
      case VynkButtonVariant.outline:
        return BoxDecoration(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(widget.borderRadius),
          border: Border.all(
            color: disabled
                ? VynkColors.borderSubtle
                : VynkColors.primary.withValues(alpha: 0.6),
            width: 1.2,
          ),
        );
      case VynkButtonVariant.text:
        return const BoxDecoration(color: Colors.transparent);
    }
  }

  Color _textColor(bool disabled) {
    if (disabled) return VynkColors.textMuted;
    switch (widget.variant) {
      case VynkButtonVariant.primary:
        return Colors.white;
      case VynkButtonVariant.secondary:
        return VynkColors.textPrimary;
      case VynkButtonVariant.outline:
        return VynkColors.primary;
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
        horizontal: fontSize * 0.78,
        vertical: fontSize * 0.32,
      ),
      decoration: BoxDecoration(
        color: VynkColors.accent.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: VynkColors.accentLight.withValues(alpha: 0.3),
          width: 1,
        ),
        boxShadow: showGlow
            ? VynkColors.accentGlow(opacity: 0.18)
            : null,
      ),
      child: Text(
        clean.isEmpty ? 'VYNK' : clean,
        style: GoogleFonts.outfit(
          fontSize: fontSize,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.8,
          color: VynkColors.isDark ? VynkColors.accentLight : VynkColors.accent,
        ),
      ),
    );

    if (onTap != null) {
      return GestureDetector(onTap: onTap, child: badge);
    }
    return badge;
  }
}

/// Compatibility score indicator (restrained Vynk pill without neon bloom)
class VynkCompatibilityBadge extends StatelessWidget {
  final int score;
  final double size;
  final VoidCallback? onTap;
  final String? suffixLabel;

  const VynkCompatibilityBadge({
    super.key,
    required this.score,
    this.size = 32,
    this.onTap,
    this.suffixLabel,
  });

  @override
  Widget build(BuildContext context) {
    final pill = Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: const Color(0xD90E0E14),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.18),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              gradient: VynkColors.heroGradient,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            suffixLabel != null ? '$score% $suffixLabel' : '$score%',
            style: GoogleFonts.outfit(
              color: Colors.white,
              fontWeight: FontWeight.w700,
              fontSize: 12,
              letterSpacing: 0.3,
            ),
          ),
        ],
      ),
    );
    if (onTap != null) {
      return GestureDetector(onTap: onTap, child: pill);
    }
    return pill;
  }
}

/// Subtle tactile press wrapper with optional haptics and accessible semantics.
class VynkScaleTap extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final String? semanticLabel;
  final double pressedScale;
  final bool enableHaptic;

  const VynkScaleTap({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.semanticLabel,
    this.pressedScale = 0.97,
    this.enableHaptic = true,
  });

  @override
  State<VynkScaleTap> createState() => _VynkScaleTapState();
}

class _VynkScaleTapState extends State<VynkScaleTap> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null || widget.onLongPress != null;
    final inner = AnimatedScale(
      scale: _pressed && enabled ? widget.pressedScale : 1.0,
      duration: VynkMotion.resolve(context, VynkMotion.instant),
      curve: VynkMotion.easeOut,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: enabled ? (_) => setState(() => _pressed = true) : null,
        onTapUp: enabled ? (_) => setState(() => _pressed = false) : null,
        onTapCancel: enabled ? () => setState(() => _pressed = false) : null,
        onTap: widget.onTap == null
            ? null
            : () {
                if (widget.enableHaptic) HapticFeedback.selectionClick();
                widget.onTap!();
              },
        onLongPress: widget.onLongPress,
        child: widget.child,
      ),
    );

    if (widget.semanticLabel != null) {
      return Semantics(
        button: true,
        enabled: enabled,
        label: widget.semanticLabel,
        child: inner,
      );
    }
    return inner;
  }
}

/// Odometer-style rolling number transition for meaningful counters.
class VynkAnimatedCounter extends StatefulWidget {
  final int value;
  final String suffix;
  final String prefix;
  final TextStyle style;

  const VynkAnimatedCounter({
    super.key,
    required this.value,
    required this.style,
    this.suffix = '',
    this.prefix = '',
  });

  @override
  State<VynkAnimatedCounter> createState() => _VynkAnimatedCounterState();
}

class _VynkAnimatedCounterState extends State<VynkAnimatedCounter> {
  late int _prevValue;

  @override
  void initState() {
    super.initState();
    _prevValue = widget.value;
  }

  @override
  void didUpdateWidget(covariant VynkAnimatedCounter oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != widget.value) {
      _prevValue = oldWidget.value;
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool increasing = widget.value >= _prevValue;
    final duration = VynkMotion.resolve(context, VynkMotion.normal);

    return ClipRect(
      child: AnimatedSwitcher(
        duration: duration,
        switchInCurve: VynkMotion.easeOut,
        switchOutCurve: VynkMotion.easeIn,
        transitionBuilder: (child, animation) {
          if (duration == Duration.zero) return child;
          final isIncoming = child.key == ValueKey<int>(widget.value);
          final beginOffset = isIncoming
              ? Offset(0, increasing ? 0.55 : -0.55)
              : Offset(0, increasing ? -0.55 : 0.55);
          return FadeTransition(
            opacity: animation,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: beginOffset,
                end: Offset.zero,
              ).animate(animation),
              child: child,
            ),
          );
        },
        child: Text(
          '${widget.prefix}${widget.value}${widget.suffix}',
          key: ValueKey<int>(widget.value),
          maxLines: 1,
          softWrap: false,
          style: widget.style,
        ),
      ),
    );
  }
}

/// Fast circle + checkmark stroke draw for completed actions.
class VynkCheckmarkDraw extends StatefulWidget {
  final double size;
  final Color color;
  final double strokeWidth;

  const VynkCheckmarkDraw({
    super.key,
    this.size = 24,
    this.color = VynkColors.success,
    this.strokeWidth = 2.4,
  });

  @override
  State<VynkCheckmarkDraw> createState() => _VynkCheckmarkDrawState();
}

class _VynkCheckmarkDrawState extends State<VynkCheckmarkDraw>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  bool _initialized = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: VynkMotion.medium,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initialized) {
      _initialized = true;
      if (VynkMotion.reduceMotion(context)) {
        _controller.value = 1.0;
      } else {
        _controller.forward();
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          return CustomPaint(
            painter: _CheckmarkPainter(
              progress: Curves.easeOutCubic.transform(_controller.value),
              color: widget.color,
              strokeWidth: widget.strokeWidth,
            ),
          );
        },
      ),
    );
  }
}

class _CheckmarkPainter extends CustomPainter {
  final double progress;
  final Color color;
  final double strokeWidth;

  _CheckmarkPainter({
    required this.progress,
    required this.color,
    required this.strokeWidth,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final circleProgress = (progress / 0.55).clamp(0.0, 1.0);
    final checkProgress = ((progress - 0.4) / 0.6).clamp(0.0, 1.0);

    final rect = Offset.zero & size;
    final center = rect.center;
    final radius = (size.shortestSide - strokeWidth) / 2;

    if (circleProgress > 0) {
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        -1.5708,
        6.28318 * circleProgress,
        false,
        paint,
      );
    }

    if (checkProgress > 0) {
      final p1 = Offset(size.width * 0.28, size.height * 0.52);
      final p2 = Offset(size.width * 0.44, size.height * 0.67);
      final p3 = Offset(size.width * 0.73, size.height * 0.35);

      final path = Path()..moveTo(p1.dx, p1.dy);
      if (checkProgress < 0.45) {
        final t = checkProgress / 0.45;
        path.lineTo(
          lerpDouble(p1.dx, p2.dx, t)!,
          lerpDouble(p1.dy, p2.dy, t)!,
        );
      } else {
        path.lineTo(p2.dx, p2.dy);
        final t = (checkProgress - 0.45) / 0.55;
        path.lineTo(
          lerpDouble(p2.dx, p3.dx, t)!,
          lerpDouble(p2.dy, p3.dy, t)!,
        );
      }
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _CheckmarkPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.color != color;
}

/// Crossfades/morphs between icons with a subtle blur during the transition.
class VynkMorphIcon extends StatelessWidget {
  final IconData icon;
  final Color color;
  final double size;

  const VynkMorphIcon({
    super.key,
    required this.icon,
    required this.color,
    this.size = 20,
  });

  @override
  Widget build(BuildContext context) {
    final reduce = VynkMotion.reduceMotion(context);
    return AnimatedSwitcher(
      duration: VynkMotion.resolve(context, VynkMotion.fast),
      switchInCurve: VynkMotion.easeOut,
      switchOutCurve: VynkMotion.easeIn,
      transitionBuilder: (child, animation) {
        if (reduce) return child;
        return AnimatedBuilder(
          animation: animation,
          builder: (context, inner) {
            final blur = (1.0 - animation.value) * 2.2;
            Widget result = FadeTransition(
              opacity: animation,
              child: ScaleTransition(
                scale: Tween<double>(begin: 0.85, end: 1.0).animate(animation),
                child: inner,
              ),
            );
            if (blur > 0.15) {
              result = ImageFiltered(
                imageFilter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
                child: result,
              );
            }
            return result;
          },
          child: child,
        );
      },
      child: Icon(
        icon,
        key: ValueKey<int>(icon.codePoint),
        color: color,
        size: size,
      ),
    );
  }
}

/// Lightweight shimmer skeleton block for smooth skeleton -> content handoffs.
class VynkSkeletonBox extends StatefulWidget {
  final double? width;
  final double height;
  final double borderRadius;

  const VynkSkeletonBox({
    super.key,
    this.width,
    required this.height,
    this.borderRadius = 14,
  });

  @override
  State<VynkSkeletonBox> createState() => _VynkSkeletonBoxState();
}

class _VynkSkeletonBoxState extends State<VynkSkeletonBox>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (VynkMotion.reduceMotion(context)) {
      _controller.stop();
    } else if (!_controller.isAnimating) {
      _controller.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (VynkMotion.reduceMotion(context)) {
      return Container(
        width: widget.width,
        height: widget.height,
        decoration: BoxDecoration(
          color: VynkColors.surfaceLight.withValues(alpha: 0.45),
          borderRadius: BorderRadius.circular(widget.borderRadius),
        ),
      );
    }

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final t = Curves.easeInOutSine.transform(_controller.value);
        final alpha = 0.34 + (t * 0.20);
        return Container(
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(
            color: VynkColors.surfaceLight.withValues(alpha: alpha),
            borderRadius: BorderRadius.circular(widget.borderRadius),
          ),
        );
      },
    );
  }
}

/// Switch with subtle knob squash/stretch in the direction of travel.
class VynkTactileToggle extends StatefulWidget {
  final bool value;
  final ValueChanged<bool> onChanged;
  final String semanticLabel;

  const VynkTactileToggle({
    super.key,
    required this.value,
    required this.onChanged,
    required this.semanticLabel,
  });

  @override
  State<VynkTactileToggle> createState() => _VynkTactileToggleState();
}

class _VynkTactileToggleState extends State<VynkTactileToggle>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: VynkMotion.normal,
      value: widget.value ? 1.0 : 0.0,
    );
  }

  @override
  void didUpdateWidget(covariant VynkTactileToggle oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != widget.value) {
      if (VynkMotion.reduceMotion(context)) {
        _controller.value = widget.value ? 1.0 : 0.0;
      } else {
        if (widget.value) {
          _controller.forward();
        } else {
          _controller.reverse();
        }
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      toggled: widget.value,
      label: widget.semanticLabel,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          HapticFeedback.selectionClick();
          widget.onChanged(!widget.value);
        },
        child: SizedBox(
          width: 56,
          height: 48,
          child: Center(
            child: AnimatedBuilder(
              animation: _controller,
              builder: (context, _) {
                final t = Curves.easeInOutCubic.transform(_controller.value);
                // Peak squash occurs mid-transition (sin-like hump: 4*t*(1-t)).
                final mid = 4 * t * (1 - t);
                final scaleX = 1.0 + (mid * 0.18);
                final scaleY = 1.0 - (mid * 0.08);
                final trackColor = Color.lerp(
                  VynkColors.surfaceLight,
                  VynkColors.primary,
                  t,
                )!;
                return Container(
                  width: 50,
                  height: 28,
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    color: trackColor,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: widget.value
                          ? Colors.white.withValues(alpha: 0.25)
                          : VynkColors.borderSubtle,
                    ),
                  ),
                  child: Align(
                    alignment: Alignment.lerp(
                      Alignment.centerLeft,
                      Alignment.centerRight,
                      t,
                    )!,
                    child: Transform.scale(
                      scaleX: scaleX,
                      scaleY: scaleY,
                      child: Container(
                        width: 22,
                        height: 22,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.white,
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.25),
                              blurRadius: 4,
                              offset: const Offset(0, 1),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

/// Hold-to-confirm button for high-consequence actions (e.g. Block user).
class VynkHoldConfirmButton extends StatefulWidget {
  final String label;
  final String holdingLabel;
  final String confirmedLabel;
  final VoidCallback onConfirmed;
  final Duration holdDuration;
  final Color color;

  const VynkHoldConfirmButton({
    super.key,
    required this.label,
    this.holdingLabel = 'Keep holding...',
    this.confirmedLabel = 'Confirmed',
    required this.onConfirmed,
    this.holdDuration = const Duration(milliseconds: 950),
    this.color = VynkColors.nope,
  });

  @override
  State<VynkHoldConfirmButton> createState() => _VynkHoldConfirmButtonState();
}

class _VynkHoldConfirmButtonState extends State<VynkHoldConfirmButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  bool _confirmed = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: widget.holdDuration,
    )..addStatusListener((status) {
        if (status == AnimationStatus.completed && !_confirmed) {
          setState(() => _confirmed = true);
          HapticFeedback.heavyImpact();
          widget.onConfirmed();
        }
      });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _startHold() {
    if (_confirmed) return;
    HapticFeedback.selectionClick();
    _controller.forward();
  }

  void _cancelHold() {
    if (_confirmed) return;
    _controller.reverseDuration = const Duration(milliseconds: 220);
    _controller.reverse();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: '${widget.label}. Press and hold to confirm.',
      child: Listener(
        onPointerDown: (_) => _startHold(),
        onPointerUp: (_) => _cancelHold(),
        onPointerCancel: (_) => _cancelHold(),
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            final active = _controller.value > 0.02 && !_confirmed;
            return Container(
              height: 50,
              decoration: BoxDecoration(
                color: widget.color.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(25),
                border: Border.all(
                  color: widget.color.withValues(alpha: 0.55),
                  width: 1.5,
                ),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(24),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    FractionallySizedBox(
                      alignment: Alignment.centerLeft,
                      widthFactor: _controller.value,
                      child: Container(
                        color: _confirmed
                            ? VynkColors.success
                            : widget.color.withValues(alpha: 0.85),
                      ),
                    ),
                    Center(
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (_confirmed)
                            const VynkCheckmarkDraw(size: 18, color: Colors.white)
                          else
                            Icon(
                              Icons.touch_app_rounded,
                              size: 18,
                              color: active ? Colors.white : widget.color,
                            ),
                          const SizedBox(width: 8),
                          Text(
                            _confirmed
                                ? widget.confirmedLabel
                                : (active ? widget.holdingLabel : widget.label),
                            maxLines: 1,
                            softWrap: false,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.outfit(
                              color: (_confirmed || active)
                                  ? Colors.white
                                  : widget.color,
                              fontWeight: FontWeight.w700,
                              fontSize: 14,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Consistent accessible back button (>= 48x48dp hit target).
class VynkBackButton extends StatelessWidget {
  final VoidCallback? onPressed;
  final bool overMedia;

  const VynkBackButton({
    super.key,
    this.onPressed,
    this.overMedia = false,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Back',
      child: Center(
        child: VynkScaleTap(
          onTap: onPressed ?? () => Navigator.of(context).maybePop(),
          child: Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: overMedia
                  ? Colors.black.withValues(alpha: 0.52)
                  : VynkColors.surfaceLight.withValues(alpha: 0.85),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: overMedia
                    ? Colors.white.withValues(alpha: 0.18)
                    : VynkColors.borderSubtle,
              ),
            ),
            child: Icon(
              Icons.arrow_back_ios_new_rounded,
              color: overMedia ? Colors.white : VynkColors.textPrimary,
              size: 18,
            ),
          ),
        ),
      ),
    );
  }
}

/// Quiet editorial section header with optional right-aligned text action.
class VynkSectionHeader extends StatelessWidget {
  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;

  const VynkSectionHeader({
    super.key,
    required this.title,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Expanded(
          child: Text(
            title,
            style: VynkText.sectionHeading(context),
          ),
        ),
        if (actionLabel != null && onAction != null)
          GestureDetector(
            onTap: onAction,
            behavior: HitTestBehavior.opaque,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
              child: Text(
                actionLabel!,
                style: GoogleFonts.outfit(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: VynkColors.primary,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Grouped settings/menu section using a calm hairline container instead of floating cards.
class VynkListSection extends StatelessWidget {
  final String? heading;
  final List<Widget> children;

  const VynkListSection({
    super.key,
    this.heading,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    final separated = <Widget>[];
    for (int i = 0; i < children.length; i++) {
      separated.add(children[i]);
      if (i != children.length - 1) {
        separated.add(
          Divider(
            height: 1,
            indent: 50,
            color: VynkColors.borderSubtle,
          ),
        );
      }
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (heading != null) ...[
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 8),
            child: Text(
              heading!.toUpperCase(),
              style: GoogleFonts.outfit(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.0,
                color: VynkColors.textMuted,
              ),
            ),
          ),
        ],
        Container(
          decoration: BoxDecoration(
            color: VynkColors.surface,
            borderRadius: BorderRadius.circular(VynkRadii.md),
            border: Border.all(color: VynkColors.borderSubtle),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: separated,
          ),
        ),
      ],
    );
  }
}

/// Standard native-style row inside settings & secondary menus.
class VynkListRow extends StatelessWidget {
  final IconData icon;
  final Color? iconColor;
  final String title;
  final String? subtitle;
  final String? valueText;
  final VoidCallback? onTap;
  final Widget? trailing;
  final bool destructive;

  const VynkListRow({
    super.key,
    required this.icon,
    this.iconColor,
    required this.title,
    this.subtitle,
    this.valueText,
    this.onTap,
    this.trailing,
    this.destructive = false,
  });

  @override
  Widget build(BuildContext context) {
    final titleColor =
        destructive ? VynkColors.nope : VynkColors.textPrimary;
    final resolvedIconColor =
        iconColor ?? (destructive ? VynkColors.nope : VynkColors.textSecondary);

    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 52),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
          child: Row(
            children: [
              Icon(icon, size: 19, color: resolvedIconColor),
              const SizedBox(width: 15),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      style: GoogleFonts.outfit(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: titleColor,
                      ),
                    ),
                    if (subtitle != null && subtitle!.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        subtitle!,
                        style: GoogleFonts.outfit(
                          fontSize: 12.5,
                          color: VynkColors.textSecondary,
                          height: 1.3,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (valueText != null) ...[
                const SizedBox(width: 8),
                Text(
                  valueText!,
                  style: GoogleFonts.outfit(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: VynkColors.textMuted,
                  ),
                ),
              ],
              if (trailing != null) ...[
                const SizedBox(width: 8),
                trailing!,
              ] else if (onTap != null) ...[
                const SizedBox(width: 6),
                Icon(
                  Icons.chevron_right_rounded,
                  size: 20,
                  color: VynkColors.textMuted,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Restrained empty state without oversized decorative poster geometry.
class VynkEmptyState extends StatelessWidget {
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;
  final IconData? icon;

  const VynkEmptyState({
    super.key,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 36),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          if (icon != null) ...[
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: VynkColors.surfaceLight,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 22, color: VynkColors.textSecondary),
            ),
            const SizedBox(height: 16),
          ],
          Text(
            title,
            textAlign: TextAlign.center,
            style: VynkText.sectionHeading(context),
          ),
          const SizedBox(height: 6),
          Text(
            message,
            textAlign: TextAlign.center,
            style: VynkText.metadata(context),
          ),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: 18),
            VynkButton(
              label: actionLabel!,
              variant: VynkButtonVariant.secondary,
              width: 200,
              height: 48,
              onPressed: onAction,
            ),
          ],
        ],
      ),
    );
  }
}

/// Signature Blind Vibe photo renderer with controlled focus/scale transition.
class VynkBlindRevealPhoto extends StatelessWidget {
  final bool blurred;
  final double maxSigma;
  final Widget child;

  const VynkBlindRevealPhoto({
    super.key,
    required this.blurred,
    this.maxSigma = 16.0,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final reduce = VynkMotion.reduceMotion(context);
    final targetSigma = blurred ? maxSigma : 0.0;
    if (reduce) {
      return blurred
          ? ImageFiltered(
              imageFilter: ImageFilter.blur(
                sigmaX: maxSigma,
                sigmaY: maxSigma,
              ),
              child: child,
            )
          : child;
    }

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(end: targetSigma),
      duration: VynkMotion.resolve(context, VynkMotion.level3),
      curve: VynkMotion.easeOut,
      builder: (_, sigma, inner) {
        final t = maxSigma <= 0 ? 0.0 : (sigma / maxSigma).clamp(0.0, 1.0);
        final scale = 1.0 + (0.03 * t);
        return Transform.scale(
          scale: scale,
          child: sigma <= 0.08
              ? inner!
              : ImageFiltered(
                  imageFilter: ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
                  child: inner,
                ),
        );
      },
      child: child,
    );
  }
}
