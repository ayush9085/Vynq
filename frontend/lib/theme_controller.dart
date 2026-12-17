import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'motion.dart';

/// Global theme state + origin-aware radial ink-wipe orchestrator.
class VynkThemeController {
  VynkThemeController._();
  static final VynkThemeController instance = VynkThemeController._();

  static const _prefKey = 'vynk_is_dark';

  final ValueNotifier<bool> isDarkNotifier = ValueNotifier<bool>(true);
  final GlobalKey boundaryKey = GlobalKey();

  Future<void> Function(Offset origin, VoidCallback applySwitch)? _wipeRunner;

  bool get isDark => isDarkNotifier.value;

  Future<void> loadSavedTheme() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getBool(_prefKey);
      if (saved != null && saved != isDarkNotifier.value) {
        isDarkNotifier.value = saved;
      }
    } catch (_) {}
  }

  Future<void> _persist(bool dark) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_prefKey, dark);
    } catch (_) {}
  }

  /// Compute center of [buttonKey] in global coordinates and trigger an ink wipe.
  Future<void> toggleFromKey(BuildContext context, GlobalKey buttonKey) async {
    Offset? origin;
    final renderObj = buttonKey.currentContext?.findRenderObject();
    if (renderObj is RenderBox && renderObj.hasSize) {
      origin = renderObj.localToGlobal(renderObj.size.center(Offset.zero));
    }
    await toggleThemeWithWipe(context, origin: origin);
  }

  Future<void> toggleThemeWithWipe(
    BuildContext context, {
    Offset? origin,
  }) async {
    final nextDark = !isDarkNotifier.value;
    final reduce = VynkMotion.reduceMotion(context);
    final size = MediaQuery.maybeSizeOf(context) ?? const Size(400, 800);
    final effectiveOrigin =
        origin ?? Offset(size.width * 0.5, size.height * 0.5);

    if (reduce || _wipeRunner == null) {
      isDarkNotifier.value = nextDark;
      await _persist(nextDark);
      return;
    }

    await _wipeRunner!(effectiveOrigin, () {
      isDarkNotifier.value = nextDark;
    });
    await _persist(nextDark);
  }
}

/// Hosts the live app inside a [RepaintBoundary] and paints a shrinking
/// inverted radial clip of the previous theme so the new theme spreads out
/// like ink from [origin].
class VynkThemeInkWipeHost extends StatefulWidget {
  final Widget child;

  const VynkThemeInkWipeHost({super.key, required this.child});

  @override
  State<VynkThemeInkWipeHost> createState() => _VynkThemeInkWipeHostState();
}

class _VynkThemeInkWipeHostState extends State<VynkThemeInkWipeHost>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _curve;

  ui.Image? _oldSnapshot;
  Offset _origin = Offset.zero;
  bool _animating = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 460),
    );
    _curve = CurvedAnimation(
      parent: _controller,
      curve: const Cubic(0.22, 1.0, 0.36, 1.0),
    );
    _controller.addStatusListener((status) {
      if (status == AnimationStatus.completed ||
          status == AnimationStatus.dismissed) {
        _disposeSnapshot();
      }
    });
    VynkThemeController.instance._wipeRunner = _performWipe;
  }

  @override
  void dispose() {
    if (VynkThemeController.instance._wipeRunner == _performWipe) {
      VynkThemeController.instance._wipeRunner = null;
    }
    _controller.dispose();
    _oldSnapshot?.dispose();
    _oldSnapshot = null;
    super.dispose();
  }

  void _disposeSnapshot() {
    final prev = _oldSnapshot;
    if (mounted) {
      setState(() {
        _oldSnapshot = null;
        _animating = false;
      });
    } else {
      _oldSnapshot = null;
      _animating = false;
    }
    prev?.dispose();
  }

  Future<void> _performWipe(Offset origin, VoidCallback applySwitch) async {
    if (_animating) {
      applySwitch();
      return;
    }

    ui.Image? captured;
    try {
      final ctx = VynkThemeController.instance.boundaryKey.currentContext;
      final boundary = ctx?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary != null && !boundary.debugNeedsPaint) {
        final dpr =
            (View.maybeOf(context)?.devicePixelRatio ?? 2.0).clamp(1.0, 2.5);
        captured = await boundary.toImage(pixelRatio: dpr);
      }
    } catch (_) {
      captured = null;
    }

    if (captured == null || !mounted) {
      applySwitch();
      return;
    }

    _oldSnapshot?.dispose();
    setState(() {
      _oldSnapshot = captured;
      _origin = origin;
      _animating = true;
    });

    // Wait a single frame so the old snapshot overlays cleanly, then flip the live theme underneath.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      applySwitch();
      if (mounted) {
        _controller.forward(from: 0);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      textDirection: TextDirection.ltr,
      children: [
        RepaintBoundary(
          key: VynkThemeController.instance.boundaryKey,
          child: widget.child,
        ),
        if (_animating && _oldSnapshot != null)
          Positioned.fill(
            child: IgnorePointer(
              child: AnimatedBuilder(
                animation: _curve,
                builder: (context, child) {
                  return ClipPath(
                    clipper: _InvertedInkClipper(
                      origin: _origin,
                      progress: _curve.value,
                    ),
                    child: child,
                  );
                },
                child: RawImage(
                  image: _oldSnapshot,
                  fit: BoxFit.fill,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _InvertedInkClipper extends CustomClipper<Path> {
  final Offset origin;
  final double progress;

  const _InvertedInkClipper({
    required this.origin,
    required this.progress,
  });

  @override
  Path getClip(Size size) {
    final dx = math.max(origin.dx, size.width - origin.dx);
    final dy = math.max(origin.dy, size.height - origin.dy);
    final maxRadius = math.sqrt(dx * dx + dy * dy);
    final currentRadius = maxRadius * progress.clamp(0.0, 1.0);

    final full = Path()..addRect(Rect.fromLTWH(0, 0, size.width, size.height));
    if (currentRadius <= 0.5) return full;

    final hole = Path()
      ..addOval(Rect.fromCircle(center: origin, radius: currentRadius));
    return Path.combine(PathOperation.difference, full, hole);
  }

  @override
  bool shouldReclip(_InvertedInkClipper oldClipper) {
    return oldClipper.progress != progress || oldClipper.origin != origin;
  }
}
