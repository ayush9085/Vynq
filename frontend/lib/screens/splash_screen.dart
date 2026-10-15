import 'dart:async';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:go_router/go_router.dart';

import '../services/api_service.dart';
import '../theme.dart';
import '../widgets/vynk_components.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  final _api = ApiService();
  late AnimationController _pulseController;
  Timer? _bootTimer;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat(reverse: true);
    _boot();
  }

  @override
  void dispose() {
    _bootTimer?.cancel();
    _pulseController.dispose();
    super.dispose();
  }

  void _boot() {
    _bootTimer = Timer(const Duration(milliseconds: 1600), () async {
      if (!mounted) return;
      try {
        final isAuthed = await _api.isAuthenticated();
        if (!mounted) return;
        context.go(isAuthed ? '/home' : '/auth/login');
      } catch (_) {
        if (!mounted) return;
        context.go('/auth/login');
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: VynkColors.background,
      body: Stack(
        children: [
          // Ambient glowing gradient orbs
          Positioned(
            top: -100,
            left: -100,
            child: Container(
              width: 380,
              height: 380,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    VynkColors.primary.withValues(alpha: 0.28),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            bottom: -80,
            right: -80,
            child: Container(
              width: 340,
              height: 340,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    VynkColors.accent.withValues(alpha: 0.25),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
          // Blur overlay
          Positioned.fill(
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 70, sigmaY: 70),
              child: Container(color: Colors.transparent),
            ),
          ),
          // Center content
          Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Official VYNK Concept A Logo with Tagline & Triad Subtitle
                const VynkLogo(
                  height: 52,
                  showTagline: true,
                  showSubtitle: true,
                )
                    .animate()
                    .fadeIn(duration: 700.ms)
                    .scale(begin: const Offset(0.85, 0.85)),
                const SizedBox(height: 48),

                // Subtle progress indicator
                SizedBox(
                  width: 36,
                  height: 36,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.5,
                    valueColor: AlwaysStoppedAnimation<Color>(
                      VynkColors.primary.withValues(alpha: 0.8),
                    ),
                  ),
                )
                    .animate()
                    .fadeIn(delay: 700.ms),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
