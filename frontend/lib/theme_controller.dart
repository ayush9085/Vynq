import 'dart:async';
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
      duration: const Duration(milliseconds: 520),
    );
    _curve = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeInOutCubic,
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

  Future<void> _waitPostFrame() {
    final c = Completer<void>();
    WidgetsBinding.instance.scheduleFrame();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!c.isCompleted) c.complete();
    });
    return c.future;
  }

  Future<void> _performWipe(Offset origin, VoidCallback applySwitch) async {
    if (_animating) {
      _controller.stop();
      _oldSnapshot?.dispose();
      _oldSnapshot = null;
      _animating = false;
    }

    ui.Image? captured;
    try {
      var boundary = VynkThemeController.instance.boundaryKey.currentContext
          ?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary != null && boundary.debugNeedsPaint) {
        await _waitPostFrame();
        if (!mounted) {
          applySwitch();
          return;
        }
        boundary = VynkThemeController.instance.boundaryKey.currentContext
            ?.findRenderObject() as RenderRepaintBoundary?;
      }
      if (boundary != null && boundary.hasSize) {
        captured = await boundary.toImage(pixelRatio: 1.0);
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

    // Flip live theme while the captured old-theme overlay completely covers the screen.
    applySwitch();

    // Let 2 frames settle (UI build + GPU raster of the new theme underneath)
    // before starting the animation timer so zero frames of the wipe are skipped.
    await _waitPostFrame();
    if (!mounted || !_animating) return;
    await _waitPostFrame();
    if (mounted && _animating) {
      _controller.forward(from: 0);
    }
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
                  filterQuality: FilterQuality.medium,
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

    final path = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(Rect.fromLTWH(0, 0, size.width, size.height));
    if (currentRadius > 0.5) {
      path.addOval(Rect.fromCircle(center: origin, radius: currentRadius));
    }
    return path;
  }

  @override
  bool shouldReclip(_InvertedInkClipper oldClipper) {
    return oldClipper.progress != progress || oldClipper.origin != origin;
  }
}
