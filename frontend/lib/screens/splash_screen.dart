import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:go_router/go_router.dart';

import '../motion.dart';
import '../services/api_service.dart';
import '../services/notification_service.dart';
import '../services/push_service.dart';
import '../theme.dart';
import '../widgets/vynk_components.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  final _api = ApiService();
  Timer? _bootTimer;

  @override
  void initState() {
    super.initState();
    _boot();
  }

  @override
  void dispose() {
    _bootTimer?.cancel();
    super.dispose();
  }

  void _boot() {
    _bootTimer = Timer(const Duration(milliseconds: 1400), () async {
      if (!mounted) return;
      try {
        final isAuthed = await _api.isAuthenticated();
        if (isAuthed) {
          NotificationService.instance.startPolling();
          unawaited(VynkPushService.instance.syncDeviceToken());
        }
        if (!mounted) return;
        context.go(isAuthed ? '/home' : '/auth/login');
        if (isAuthed) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            unawaited(NotificationService.instance.dispatchPendingTapIfAny());
          });
        }
      } catch (_) {
        if (!mounted) return;
        context.go('/auth/login');
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final reduce = VynkMotion.reduceMotion(context);

    Widget logo = const VynkLogo(
      height: 52,
      showTagline: true,
      showSubtitle: true,
    );
    if (!reduce) {
      logo = logo
          .animate()
          .fadeIn(duration: VynkMotion.slow, curve: VynkMotion.easeOut)
          .scale(
            begin: const Offset(0.92, 0.92),
            curve: VynkMotion.easeOut,
          );
    }

    Widget spinner = SizedBox(
      width: 32,
      height: 32,
      child: CircularProgressIndicator(
        strokeWidth: 2.5,
        valueColor: AlwaysStoppedAnimation<Color>(
          VynkColors.primary.withValues(alpha: 0.8),
        ),
      ),
    );
    if (!reduce) {
      spinner = spinner.animate().fadeIn(delay: 350.ms, duration: VynkMotion.normal);
    }

    return Scaffold(
      backgroundColor: VynkColors.background,
      body: Stack(
        children: [
          // Soft ambient radial glows (zero BackdropFilter GPU cost)
          Positioned(
            top: -120,
            left: -120,
            child: Container(
              width: 440,
              height: 440,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    VynkColors.primary.withValues(alpha: 0.22),
                    VynkColors.primary.withValues(alpha: 0.06),
                    Colors.transparent,
                  ],
                  stops: const [0.0, 0.5, 1.0],
                ),
              ),
            ),
          ),
          Positioned(
            bottom: -110,
            right: -110,
            child: Container(
              width: 400,
              height: 400,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    VynkColors.accent.withValues(alpha: 0.20),
                    VynkColors.accent.withValues(alpha: 0.05),
                    Colors.transparent,
                  ],
                  stops: const [0.0, 0.5, 1.0],
                ),
              ),
            ),
          ),
          Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                logo,
                const SizedBox(height: 44),
                spinner,
              ],
            ),
          ),
        ],
      ),
    );
  }
}
