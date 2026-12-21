import 'package:flutter/material.dart';

/// Centralized motion tokens and reduced-motion helpers for Vynk.
///
/// Built around frequency-of-use and visual continuity:
/// - Routine/frequent actions stay fast and subtle (90–220 ms).
/// - Popovers/menus start near 0.95 scale and exit faster than they enter.
/// - Playful spring curves are reserved for rare moments of delight (e.g. Match).
class VynkMotion {
  VynkMotion._();

  // ── Durations ──
  static const Duration instant = Duration(milliseconds: 90);
  static const Duration fast = Duration(milliseconds: 160);
  static const Duration normal = Duration(milliseconds: 220);
  static const Duration medium = Duration(milliseconds: 280);
  static const Duration slow = Duration(milliseconds: 420);
  static const Duration delight = Duration(milliseconds: 560);
  static const Duration confirmPause = Duration(milliseconds: 550);

  static const Duration staggerStep = Duration(milliseconds: 50);
  static const int maxStaggerItems = 8;

  // ── Curves ──
  static const Curve easeOut = Curves.easeOutCubic;
  static const Curve easeIn = Curves.easeInCubic;
  static const Curve easeInOut = Curves.easeInOutCubic;
  static const Curve settle = Curves.easeOutQuart;
  static const Curve matchSpring = Curves.easeOutBack;

  // ── Popover scale baseline ──
  static const double popoverStartScale = 0.95;

  // ── Motion Levels ──
  // Level 1: invisible microinteractions (150–250ms)
  static const Duration level1 = Duration(milliseconds: 180);
  // Level 2: spatial transitions (250–400ms)
  static const Duration level2 = Duration(milliseconds: 300);
  // Level 3: signature Vynk moments (400–900ms)
  static const Duration level3 = Duration(milliseconds: 620);

  /// Returns true when the platform prefers reduced animations.
  static bool reduceMotion(BuildContext context) {
    final media = MediaQuery.maybeOf(context);
    if (media == null) return false;
    return media.disableAnimations || media.accessibleNavigation;
  }

  /// Resolves [normal] duration or collapses to zero under reduced motion.
  static Duration resolve(BuildContext context, Duration normal) {
    return reduceMotion(context) ? Duration.zero : normal;
  }

  /// Caps list stagger delays so longer lists never force waiting.
  static Duration staggerDelay(BuildContext context, int index) {
    if (reduceMotion(context)) return Duration.zero;
    final clamped = index.clamp(0, maxStaggerItems);
    return Duration(milliseconds: clamped * staggerStep.inMilliseconds);
  }
}

/// Consistent Hero tags across Home, Discover, Likes, Chats, and Full Profile.
///
/// Uses explicit [scope] prefixes on tabs hosted inside [IndexedStack] so the
/// same user never creates duplicate Hero tags across mounted branches.
class VynkHeroTags {
  VynkHeroTags._();

  static String profilePhoto(String userId, {String scope = 'discover'}) =>
      'vynk_photo_${scope}_$userId';

  static String galleryPhoto(String prefix, int index) =>
      'vynk_gallery_${prefix}_$index';

  static String chatAvatar(String userId) => 'vynk_chat_avatar_$userId';
}
