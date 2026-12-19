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
    Theme.of(context);
    return Scaffold(
      backgroundColor: VynkColors.background,
      body: widget.navigationShell,
      bottomNavigationBar: RepaintBoundary(
        child: DecoratedBox(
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
                    child: _buildNavItem(
                      context,
                      index: 0,
                      icon: Icons.home_outlined,
                      activeIcon: Icons.home_rounded,
                      label: 'Home',
                    ),
                  ),
                  Expanded(
                    child: _buildNavItem(
                      context,
                      index: 1,
                      icon: Icons.style_outlined,
                      activeIcon: Icons.style_rounded,
                      label: 'Discover',
                    ),
                  ),
                  Expanded(
                    child: ValueListenableBuilder<int>(
                      valueListenable:
                          NotificationService.instance.unreadMessages,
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
      ),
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
    final activeColor = VynkColors.primary;
    final inactiveColor = VynkColors.textMuted;

    final iconWidget = Stack(
      clipBehavior: Clip.none,
      children: [
        Icon(
          isSelected ? activeIcon : icon,
          color: isSelected ? activeColor : inactiveColor,
          size: 22,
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
                    fontWeight: FontWeight.w700,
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
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AnimatedContainer(
                duration: animDuration,
                curve: VynkMotion.easeOut,
                width: isSelected ? 18 : 0,
                height: 2,
                margin: const EdgeInsets.only(bottom: 5),
                decoration: BoxDecoration(
                  color: activeColor,
                  borderRadius: BorderRadius.circular(1),
                ),
              ),
              iconWidget,
              const SizedBox(height: 3),
              Text(
                label,
                maxLines: 1,
                softWrap: false,
                style: GoogleFonts.outfit(
                  color: isSelected ? VynkColors.textPrimary : inactiveColor,
                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                  fontSize: 10.5,
                  height: 1.1,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
