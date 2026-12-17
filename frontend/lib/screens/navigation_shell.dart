import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import '../motion.dart';
import '../theme.dart';

class NavigationShell extends StatelessWidget {
  final StatefulNavigationShell navigationShell;

  const NavigationShell({
    super.key,
    required this.navigationShell,
  });

  void _onTap(int index) {
    HapticFeedback.selectionClick();
    navigationShell.goBranch(
      index,
      initialLocation: index == navigationShell.currentIndex,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: VynkColors.background,
      body: navigationShell,
      bottomNavigationBar: SafeArea(
        bottom: true,
        child: RepaintBoundary(
          child: Container(
            height: 66,
            margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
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
                    _buildNavItem(
                      context,
                      index: 2,
                      icon: Icons.favorite_rounded,
                      label: 'Likes',
                    ),
                    _buildNavItem(
                      context,
                      index: 3,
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
  }) {
    final isSelected = navigationShell.currentIndex == index;
    final reduce = VynkMotion.reduceMotion(context);
    final animDuration = VynkMotion.resolve(context, VynkMotion.normal);
    final labelWidget = isSelected
        ? Padding(
            padding: const EdgeInsets.only(left: 8),
            child: Text(
              label,
              maxLines: 1,
              softWrap: false,
              style: GoogleFonts.outfit(
                color: Colors.white,
                fontWeight: FontWeight.w700,
                fontSize: 13,
              ),
            ),
          )
        : const SizedBox.shrink();

    return Semantics(
      button: true,
      selected: isSelected,
      label: label,
      child: GestureDetector(
        onTap: () => _onTap(index),
        behavior: HitTestBehavior.opaque,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          child: Center(
            child: AnimatedContainer(
              duration: animDuration,
              curve: VynkMotion.easeOut,
              padding: EdgeInsets.symmetric(
                horizontal: isSelected ? 16 : 12,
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
                  Icon(
                    icon,
                    color: isSelected ? Colors.white : VynkColors.textSecondary,
                    size: 22,
                  ),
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
