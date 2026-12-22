import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import '../motion.dart';
import '../services/notification_service.dart';
import '../services/push_service.dart';
import '../theme.dart';
import '../widgets/product_tour_overlay.dart';

class NavigationShell extends StatefulWidget {
  final StatefulNavigationShell navigationShell;

  const NavigationShell({
    super.key,
    required this.navigationShell,
  });

  @override
  State<NavigationShell> createState() => _NavigationShellState();
}

class _NavigationShellState extends State<NavigationShell> {
  final List<GlobalKey> _navKeys = List.generate(5, (_) => GlobalKey());

  @override
  void initState() {
    super.initState();
    NotificationService.instance.startPolling();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(VynkPushService.instance.requestPermissionAndSync());
    });
  }

  void _onTap(int index) {
    HapticFeedback.selectionClick();
    widget.navigationShell.goBranch(
      index,
      initialLocation: index == widget.navigationShell.currentIndex,
    );
  }

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    final tabFadeDuration = VynkMotion.resolve(context, VynkMotion.level1);
    final shell = Scaffold(
      backgroundColor: VynkColors.background,
      body: TweenAnimationBuilder<double>(
        key: ValueKey<int>(widget.navigationShell.currentIndex),
        tween: Tween<double>(
          begin: tabFadeDuration == Duration.zero ? 1.0 : 0.92,
          end: 1.0,
        ),
        duration: tabFadeDuration,
        curve: VynkMotion.easeOut,
        builder: (context, opacity, child) => Opacity(
          opacity: opacity,
          child: child,
        ),
        child: widget.navigationShell,
      ),
      bottomNavigationBar: DecoratedBox(
        decoration: BoxDecoration(
          color: VynkColors.surface,
          border: Border(
            top: BorderSide(color: VynkColors.borderSubtle, width: 1),
          ),
        ),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 60,
            child: Row(
              children: [
                Expanded(
                  key: _navKeys[0],
                  child: _buildNavItem(
                    context,
                    index: 0,
                    icon: Icons.home_outlined,
                    activeIcon: Icons.home_rounded,
                    label: 'Home',
                  ),
                ),
                Expanded(
                  key: _navKeys[1],
                  child: _buildNavItem(
                    context,
                    index: 1,
                    icon: Icons.explore_outlined,
                    activeIcon: Icons.explore_rounded,
                    label: 'Discover',
                  ),
                ),
                Expanded(
                  key: _navKeys[2],
                  child: ValueListenableBuilder<int>(
                    valueListenable: NotificationService.instance.unreadMessages,
                    builder: (ctx, count, _) => _buildNavItem(
                      ctx,
                      index: 2,
                      icon: Icons.chat_bubble_outline_rounded,
                      activeIcon: Icons.chat_bubble_rounded,
                      label: 'Chats',
                      badgeCount: count,
                    ),
                  ),
                ),
                Expanded(
                  key: _navKeys[3],
                  child: ValueListenableBuilder<int>(
                    valueListenable: NotificationService.instance.unreadLikes,
                    builder: (ctx, count, _) => _buildNavItem(
                      ctx,
                      index: 3,
                      icon: Icons.favorite_border_rounded,
                      activeIcon: Icons.favorite_rounded,
                      label: 'Likes',
                      badgeCount: count,
                    ),
                  ),
                ),
                Expanded(
                  key: _navKeys[4],
                  child: _buildNavItem(
                    context,
                    index: 4,
                    icon: Icons.person_outline_rounded,
                    activeIcon: Icons.person_rounded,
                    label: 'Profile',
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    return ValueListenableBuilder<bool>(
      valueListenable: VynkTourController.instance.showCoreTour,
      builder: (_, active, _) {
        if (!active) return shell;
        return Stack(
          children: [
            shell,
            VynkProductTourOverlay(
              navKeys: _navKeys,
              onSelectTab: (idx) => widget.navigationShell.goBranch(idx),
              onClose: () => VynkTourController.instance.showCoreTour.value = false,
            ),
          ],
        );
      },
    );
  }

  Widget _buildNavItem(
    BuildContext context, {
    required int index,
    required IconData icon,
    required IconData activeIcon,
    required String label,
    int badgeCount = 0,
  }) {
    final isSelected = widget.navigationShell.currentIndex == index;
    final animDuration = VynkMotion.resolve(context, VynkMotion.fast);

    final iconWidget = Stack(
      clipBehavior: Clip.none,
      children: [
        AnimatedScale(
          scale: isSelected ? 1.0 : 0.94,
          duration: animDuration,
          curve: VynkMotion.easeOut,
          child: AnimatedSwitcher(
            duration: animDuration,
            switchInCurve: VynkMotion.easeOut,
            switchOutCurve: VynkMotion.easeIn,
            child: Icon(
              isSelected ? activeIcon : icon,
              key: ValueKey<bool>(isSelected),
              color: isSelected ? VynkColors.primary : VynkColors.textMuted,
              size: 22,
            ),
          ),
        ),
        if (badgeCount > 0)
          Positioned(
            right: -7,
            top: -4,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
              constraints: const BoxConstraints(minWidth: 16, minHeight: 16),
              decoration: BoxDecoration(
                color: VynkColors.primary,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: VynkColors.surface,
                  width: 1.5,
                ),
              ),
              child: Center(
                child: Text(
                  badgeCount > 9 ? '9+' : '$badgeCount',
                  style: GoogleFonts.outfit(
                    color: Colors.white,
                    fontSize: 9,
                    fontWeight: FontWeight.w800,
                    height: 1.0,
                  ),
                ),
              ),
            ),
          ),
      ],
    );

    return Semantics(
      button: true,
      selected: isSelected,
      label: badgeCount > 0 ? '$label ($badgeCount unread)' : label,
      child: InkWell(
        onTap: () => _onTap(index),
        splashColor: VynkColors.primary.withValues(alpha: 0.08),
        highlightColor: Colors.transparent,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            iconWidget,
            const SizedBox(height: 3),
            AnimatedDefaultTextStyle(
              duration: animDuration,
              curve: VynkMotion.easeOut,
              style: GoogleFonts.outfit(
                color: isSelected ? VynkColors.textPrimary : VynkColors.textMuted,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                fontSize: 10.5,
              ),
              child: Text(
                label,
                maxLines: 1,
                softWrap: false,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
