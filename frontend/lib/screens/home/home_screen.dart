import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../services/api_service.dart';
import '../../theme.dart';
import '../../utils/vynk_images.dart';
import '../../widgets/vynk_components.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  static const _missions = [
    ('🔥', 'Explore 10 compatibility profiles'),
    ('⭐', 'Super-like 1 high chemistry pick'),
    ('💬', 'Try an AI-suggested icebreaker opener'),
  ];

  static const List<({String title, String subtitle, IconData icon, String emoji})>
      _momentIdeas = [
    (
      title: 'Late Night Talkers',
      subtitle: 'Deep chat & voice reflections',
      icon: Icons.nights_stay_rounded,
      emoji: '🌙',
    ),
    (
      title: 'Weekend Explorers',
      subtitle: 'Shared passions & city walk date ideas',
      icon: Icons.explore_rounded,
      emoji: '🗺️',
    ),
    (
      title: 'Coffee First',
      subtitle: 'Low-pressure, high-chemistry meetings',
      icon: Icons.local_cafe_rounded,
      emoji: '☕',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: VynkColors.background,
      body: CustomScrollView(
        slivers: [
          // Custom Brand App Bar
          SliverAppBar(
            floating: true,
            pinned: false,
            backgroundColor: VynkColors.background.withValues(alpha: 0.95),
            surfaceTintColor: Colors.transparent,
            titleSpacing: 20,
            centerTitle: false,
            title: const VynkLogo(
              height: 28,
            ),
            actions: [
              IconButton(
                onPressed: () => context.push('/analytics'),
                tooltip: 'Personality Insights',
                icon: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: VynkColors.surfaceLight.withValues(alpha: 0.8),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.08),
                    ),
                  ),
                  child: const Icon(
                    Icons.insights_rounded,
                    color: VynkColors.accentLight,
                    size: 19,
                  ),
                ),
              ),
              IconButton(
                onPressed: () async {
                  await ApiService().logout();
                  if (context.mounted) context.go('/auth/login');
                },
                tooltip: 'Log out',
                icon: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: VynkColors.surfaceLight.withValues(alpha: 0.8),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.08),
                    ),
                  ),
                  child: const Icon(
                    Icons.logout_rounded,
                    color: VynkColors.textSecondary,
                    size: 19,
                  ),
                ),
              ),
              const SizedBox(width: 14),
            ],
          ),
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                const SizedBox(height: 8),
                // Hero card
                _buildHeroCard(context),
                const SizedBox(height: 24),

                // Stories / Liked You row
                _buildStoriesRow(context),
                const SizedBox(height: 24),

                // Start Swiping CTA
                VynkButton(
                  label: 'Start Discovering Matches',
                  icon: Icons.swipe_rounded,
                  onPressed: () => context.go('/home/matches'),
                  variant: VynkButtonVariant.primary,
                  height: 56,
                ).animate().fadeIn(delay: 200.ms).slideY(begin: 0.1, end: 0),
                const SizedBox(height: 24),

                // Daily missions
                _buildDailyMissions(),
                const SizedBox(height: 20),

                // MBTI Chemistry Calculator Banner
                _buildCalculatorBanner(context),
                const SizedBox(height: 24),

                // Moments section
                Text(
                  'Moments Happening Now',
                  style: GoogleFonts.outfit(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: VynkColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 14),
                _buildMomentsCarousel(),
                const SizedBox(height: 24),

                // Quick actions
                _buildQuickActions(context),
                const SizedBox(height: 24),

                // Vynk Plus banner
                _buildPlusBanner(),
                const SizedBox(height: 40),
              ]),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeroCard(BuildContext context) {
    return VynkGlassCard(
      padding: EdgeInsets.zero,
      borderRadius: 26,
      borderColor: Colors.white.withValues(alpha: 0.12),
      child: SizedBox(
        height: 240,
        child: Stack(
          fit: StackFit.expand,
          children: [
            CachedNetworkImage(
              imageUrl: VynkImages.heroCover(),
              fit: BoxFit.cover,
              placeholder: (context, url) => Container(
                color: VynkColors.surfaceLight,
              ),
              errorWidget: (context, url, error) => Container(
                decoration: const BoxDecoration(
                  gradient: VynkColors.cardGradient,
                ),
              ),
            ),
            // Layered gradient overlay
            Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.bottomCenter,
                  end: Alignment.topCenter,
                  colors: [
                    VynkColors.background.withValues(alpha: 0.95),
                    Colors.black.withValues(alpha: 0.35),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
            Positioned(
              left: 20,
              right: 20,
              bottom: 20,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      gradient: VynkColors.heroGradient,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      'PERSONALITY × CHEMISTRY',
                      style: GoogleFonts.outfit(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                        letterSpacing: 1.5,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Find Someone Who\nJust Gets You.',
                    style: GoogleFonts.outfit(
                      fontSize: 26,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                      height: 1.15,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Swipe less. Connect deeper through real compatibility.',
                    style: GoogleFonts.outfit(
                      color: Colors.white.withValues(alpha: 0.8),
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ).animate().fadeIn(duration: 500.ms).slideY(begin: 0.1, end: 0);
  }

  Widget _buildStoriesRow(BuildContext context) {
    final names = ['Alex', 'Jordan', 'Taylor', 'Sam', 'Robin', 'Morgan'];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Who Liked You',
              style: GoogleFonts.outfit(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: VynkColors.textPrimary,
              ),
            ),
            GestureDetector(
              onTap: () => context.go('/home/likes'),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: VynkColors.primary.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: VynkColors.primary.withValues(alpha: 0.3),
                  ),
                ),
                child: Text(
                  '3 new • View all',
                  style: GoogleFonts.outfit(
                    color: VynkColors.primary,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        SizedBox(
          height: 90,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: names.length,
            separatorBuilder: (_, index) => const SizedBox(width: 14),
            itemBuilder: (context, index) {
              final isNew = index < 3;
              return GestureDetector(
                onTap: () => context.go('/home/likes'),
                child: Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(2.5),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: isNew ? VynkColors.heroGradient : null,
                        border: isNew
                            ? null
                            : Border.all(
                                color: VynkColors.surfaceLight,
                                width: 2,
                              ),
                      ),
                      child: CircleAvatar(
                        radius: 28,
                        backgroundColor: VynkColors.surfaceLight,
                        backgroundImage: CachedNetworkImageProvider(
                          VynkImages.profileThumb(names[index]),
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      names[index],
                      style: GoogleFonts.outfit(
                        fontSize: 11,
                        color: isNew
                            ? VynkColors.textPrimary
                            : VynkColors.textMuted,
                        fontWeight:
                            isNew ? FontWeight.w700 : FontWeight.w400,
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    ).animate().fadeIn(delay: 100.ms);
  }

  Widget _buildDailyMissions() {
    return VynkGlassCard(
      padding: const EdgeInsets.all(20),
      borderRadius: 22,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Daily Missions',
                style: GoogleFonts.outfit(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: VynkColors.textPrimary,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                decoration: BoxDecoration(
                  gradient: VynkColors.heroGradient,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '1 / 3',
                  style: GoogleFonts.outfit(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: const LinearProgressIndicator(
              value: 0.33,
              minHeight: 6,
              backgroundColor: VynkColors.surfaceLight,
              valueColor: AlwaysStoppedAnimation(VynkColors.primary),
            ),
          ),
          const SizedBox(height: 14),
          ..._missions.map(
            (m) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                children: [
                  Text(m.$1, style: const TextStyle(fontSize: 16)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      m.$2,
                      style: GoogleFonts.outfit(
                        color: VynkColors.textSecondary,
                        fontSize: 13,
                      ),
                    ),
                  ),
                  Icon(
                    Icons.circle_outlined,
                    size: 18,
                    color: VynkColors.textMuted.withValues(alpha: 0.4),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    ).animate().fadeIn(delay: 300.ms);
  }

  Widget _buildCalculatorBanner(BuildContext context) {
    return GestureDetector(
      onTap: () => context.push('/calculator'),
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: VynkColors.card,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: VynkColors.accent.withValues(alpha: 0.35),
          ),
          boxShadow: [
            BoxShadow(
              color: VynkColors.accent.withValues(alpha: 0.15),
              blurRadius: 16,
              spreadRadius: 1,
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                gradient: VynkColors.heroGradient,
              ),
              child: const Icon(Icons.bolt_rounded, color: Colors.white, size: 22),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'MBTI Chemistry Calculator',
                    style: GoogleFonts.outfit(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Test chemistry and dynamics between any two types!',
                    style: GoogleFonts.outfit(
                      color: VynkColors.textSecondary,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.arrow_forward_ios_rounded, color: VynkColors.accentLight, size: 16),
          ],
        ),
      ),
    ).animate().fadeIn(delay: 350.ms);
  }

  Widget _buildMomentsCarousel() {
    return SizedBox(
      height: 140,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: _momentIdeas.length,
        separatorBuilder: (_, index) => const SizedBox(width: 12),
        itemBuilder: (context, index) {
          final item = _momentIdeas[index];
          return ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: SizedBox(
              width: 230,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  CachedNetworkImage(
                    imageUrl: VynkImages.momentCover(index),
                    fit: BoxFit.cover,
                    placeholder: (ctx, url) => Container(
                      color: VynkColors.surfaceLight,
                    ),
                    errorWidget: (ctx, url, err) => Container(
                      decoration: const BoxDecoration(
                        gradient: VynkColors.cardGradient,
                      ),
                    ),
                  ),
                  Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.bottomCenter,
                        end: Alignment.topCenter,
                        colors: [
                          Colors.black.withValues(alpha: 0.8),
                          Colors.transparent,
                        ],
                      ),
                    ),
                  ),
                  Positioned(
                    top: 10,
                    left: 10,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.5),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(item.emoji, style: const TextStyle(fontSize: 15)),
                    ),
                  ),
                  Positioned(
                    left: 14,
                    right: 14,
                    bottom: 14,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.title,
                          style: GoogleFonts.outfit(
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                            fontSize: 15,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          item.subtitle,
                          style: GoogleFonts.outfit(
                            fontSize: 12,
                            color: Colors.white.withValues(alpha: 0.8),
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
    ).animate().fadeIn(delay: 400.ms);
  }

  Widget _buildQuickActions(BuildContext context) {
    return Column(
      children: [
        GestureDetector(
          onTap: () => context.go('/home/matches'),
          child: Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  VynkColors.primary.withValues(alpha: 0.12),
                  VynkColors.accent.withValues(alpha: 0.08),
                ],
              ),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: VynkColors.primary.withValues(alpha: 0.25),
              ),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: VynkColors.primary.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(Icons.favorite_rounded, color: VynkColors.primary),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Curated Personality Matches',
                        style: GoogleFonts.outfit(
                          fontWeight: FontWeight.w800,
                          color: VynkColors.textPrimary,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'See compatibility scores & icebreakers',
                        style: GoogleFonts.outfit(
                          color: VynkColors.textMuted,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.arrow_forward_ios_rounded, size: 15, color: VynkColors.textMuted),
              ],
            ),
          ),
        ).animate().fadeIn(delay: 450.ms),
        const SizedBox(height: 12),
        GestureDetector(
          onTap: () => context.go('/onboarding'),
          child: Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: VynkColors.surface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.06),
              ),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: VynkColors.accent.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(Icons.psychology_outlined, color: VynkColors.accentLight),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Retake Personality Assessment',
                        style: GoogleFonts.outfit(
                          fontWeight: FontWeight.w800,
                          color: VynkColors.textPrimary,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Update your 8-question cognitive traits',
                        style: GoogleFonts.outfit(
                          color: VynkColors.textMuted,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.arrow_forward_ios_rounded, size: 15, color: VynkColors.textMuted),
              ],
            ),
          ),
        ).animate().fadeIn(delay: 500.ms),
      ],
    );
  }

  Widget _buildPlusBanner() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            VynkColors.accent.withValues(alpha: 0.28),
            VynkColors.primary.withValues(alpha: 0.18),
          ],
        ),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: VynkColors.accent.withValues(alpha: 0.35),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    ShaderMask(
                      shaderCallback: (bounds) =>
                          VynkColors.heroGradient.createShader(bounds),
                      child: Text(
                        'Vynk Plus',
                        style: GoogleFonts.outfit(
                          color: Colors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    const Icon(Icons.bolt, color: VynkColors.gold, size: 18),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  'Unlimited rewinds, top picks, and priority visibility.',
                  style: GoogleFonts.outfit(
                    color: VynkColors.textSecondary,
                    fontSize: 12,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
            decoration: BoxDecoration(
              gradient: VynkColors.heroGradient,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              'Upgrade',
              style: GoogleFonts.outfit(
                color: Colors.white,
                fontWeight: FontWeight.w800,
                fontSize: 12,
              ),
            ),
          ),
        ],
      ),
    ).animate().fadeIn(delay: 550.ms);
  }
}
