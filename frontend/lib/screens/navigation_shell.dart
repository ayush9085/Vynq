import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import '../motion.dart';
import '../services/notification_service.dart';
import '../theme.dart';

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
  @override
  void initState() {
    super.initState();
    NotificationService.instance.startPolling();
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
    return Scaffold(
      backgroundColor: VynkColors.background,
      body: widget.navigationShell,
      bottomNavigationBar: SafeArea(
        bottom: true,
        child: RepaintBoundary(
          child: Container(
            height: 66,
            margin: const EdgeInsets.fromLTRB(12, 0, 12, 10),
            decoration: BoxDecoration(
              color: VynkColors.surface.withValues(alpha: 0.90),
              borderRadius: BorderRadius.circular(33),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.12),
                width: 1,
              ),
              boxShadow: VynkColors.surfaceShadow(
                opacity: 0.45,
                blurRadius: 22,
                offset: const Offset(0, 6),
              ),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(33),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    _buildNavItem(
                      context,
                      index: 0,
                      icon: Icons.home_rounded,
                      label: 'Home',
                    ),
                    _buildNavItem(
                      context,
                      index: 1,
                      icon: Icons.style_rounded,
                      label: 'Discover',
                    ),
                    ValueListenableBuilder<int>(
                      valueListenable:
                          NotificationService.instance.unreadMessages,
                      builder: (ctx, count, _) => _buildNavItem(
                        ctx,
                        index: 2,
                        icon: Icons.chat_bubble_rounded,
                        label: 'Chats',
                        badgeCount: count,
                      ),
                    ),
                    ValueListenableBuilder<int>(
                      valueListenable: NotificationService.instance.unreadLikes,
                      builder: (ctx, count, _) => _buildNavItem(
                        ctx,
                        index: 3,
                        icon: Icons.favorite_rounded,
                        label: 'Likes',
                        badgeCount: count,
                      ),
                    ),
                    _buildNavItem(
                      context,
                      index: 4,
                      icon: Icons.person_rounded,
                      label: 'Profile',
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildNavItem(
    BuildContext context, {
    required int index,
    required IconData icon,
    required String label,
    int badgeCount = 0,
  }) {
    final isSelected = widget.navigationShell.currentIndex == index;
    final reduce = VynkMotion.reduceMotion(context);
    final animDuration = VynkMotion.resolve(context, VynkMotion.normal);
    final labelWidget = isSelected
        ? Padding(
            padding: const EdgeInsets.only(left: 6),
            child: Text(
              label,
              maxLines: 1,
              softWrap: false,
              style: GoogleFonts.outfit(
                color: Colors.white,
                fontWeight: FontWeight.w700,
                fontSize: 12,
              ),
            ),
          )
        : const SizedBox.shrink();

    final iconWidget = Stack(
      clipBehavior: Clip.none,
      children: [
        Icon(
          icon,
          color: isSelected ? Colors.white : VynkColors.textSecondary,
          size: isSelected ? 19 : 21,
        ),
        if (badgeCount > 0)
          Positioned(
            right: -6,
            top: -5,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
              constraints: const BoxConstraints(minWidth: 16, minHeight: 16),
              decoration: BoxDecoration(
                color: isSelected ? Colors.white : VynkColors.primary,
                borderRadius: BorderRadius.circular(9),
                border: Border.all(
                  color: VynkColors.surface,
                  width: 1.5,
                ),
              ),
              child: Center(
                child: Text(
                  badgeCount > 9 ? '9+' : '$badgeCount',
                  style: GoogleFonts.outfit(
                    color: isSelected ? VynkColors.primary : Colors.white,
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
      child: GestureDetector(
        onTap: () => _onTap(index),
        behavior: HitTestBehavior.opaque,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 44, minHeight: 48),
          child: Center(
            child: AnimatedContainer(
              duration: animDuration,
              curve: VynkMotion.easeOut,
              padding: EdgeInsets.symmetric(
                horizontal: isSelected ? 13 : 10,
                vertical: 9,
              ),
              decoration: BoxDecoration(
                gradient: isSelected ? VynkColors.heroGradient : null,
                borderRadius: BorderRadius.circular(22),
                boxShadow: isSelected
                    ? [
                        BoxShadow(
                          color: VynkColors.primary.withValues(alpha: 0.32),
                          blurRadius: 12,
                          spreadRadius: 1,
                        ),
                      ]
                    : null,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  iconWidget,
                  if (reduce)
                    labelWidget
                  else
                    AnimatedSize(
                      duration: animDuration,
                      curve: VynkMotion.easeOut,
                      child: labelWidget,
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
