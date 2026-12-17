import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../motion.dart';
import '../../services/api_service.dart';
import '../../services/notification_service.dart';
import '../../theme.dart';
import '../../utils/vynk_images.dart';
import '../../widgets/vynk_components.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final List<bool> _missionDone = [true, false, false];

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

  Future<void> _confirmLogout() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          'Log out of Vynk?',
          style: GoogleFonts.outfit(
            color: VynkColors.textPrimary,
            fontWeight: FontWeight.w800,
          ),
        ),
        content: Text(
          'You will need to sign back in to continue.',
          style: GoogleFonts.outfit(color: VynkColors.textSecondary),
        ),
        actionsPadding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        actions: [
          Row(
            children: [
              Expanded(
                child: VynkButton(
                  label: 'Cancel',
                  height: 48,
                  variant: VynkButtonVariant.secondary,
                  onPressed: () => Navigator.pop(ctx, false),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: VynkButton(
                  label: 'Log Out',
                  height: 48,
                  onPressed: () => Navigator.pop(ctx, true),
                ),
              ),
            ],
          ),
        ],
      ),
    );
    if (confirm == true) {
      NotificationService.instance.stopPolling(clearCounts: true);
      await ApiService().logout();
      if (mounted) context.go('/auth/login');
    }
  }

  void _showPlusSheet() {
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  ShaderMask(
                    shaderCallback: (bounds) =>
                        VynkColors.heroGradient.createShader(bounds),
                    child: Text(
                      'Vynk Plus',
                      style: GoogleFonts.outfit(
                        color: Colors.white,
                        fontSize: 24,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Icon(Icons.bolt_rounded,
                      color: VynkColors.gold, size: 22),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'Unlock unlimited rewinds, daily Elite 90+ picks, and priority visibility in Discover.',
                style: GoogleFonts.outfit(
                  color: VynkColors.textSecondary,
                  fontSize: 14,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 20),
              VynkButton(
                label: 'Got It',
                onPressed: () => Navigator.pop(ctx),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: VynkColors.background,
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            floating: true,
            pinned: false,
            backgroundColor: VynkColors.background.withValues(alpha: 0.96),
            surfaceTintColor: Colors.transparent,
            titleSpacing: 20,
            centerTitle: false,
            title: const VynkLogo(height: 28),
            actions: [
              _AppBarIconAction(
                icon: Icons.chat_bubble_outline_rounded,
                color: VynkColors.primaryLight,
                tooltip: 'Messages',
                onTap: () => context.push('/chat'),
              ),
              _AppBarIconAction(
                icon: Icons.insights_rounded,
                color: VynkColors.accentLight,
                tooltip: 'Personality Insights',
                onTap: () => context.push('/analytics'),
              ),
              _AppBarIconAction(
                icon: Icons.logout_rounded,
                color: VynkColors.textSecondary,
                tooltip: 'Log out',
                onTap: _confirmLogout,
              ),
              const SizedBox(width: 12),
            ],
          ),
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                const SizedBox(height: 8),
                _buildHeroCard(context),
                const SizedBox(height: 24),
                _buildStoriesRow(context),
                const SizedBox(height: 24),
                VynkButton(
                  label: 'Start Discovering Matches',
                  icon: Icons.swipe_rounded,
                  onPressed: () => context.go('/home/matches'),
                  variant: VynkButtonVariant.primary,
                  height: 56,
                ),
                const SizedBox(height: 24),
                _buildDailyMissions(),
                const SizedBox(height: 20),
                _buildCalculatorBanner(context),
                const SizedBox(height: 24),
                Text(
                  'Moments Happening Now',
                  style: GoogleFonts.outfit(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: VynkColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 14),
                _buildMomentsCarousel(context),
                const SizedBox(height: 24),
                _buildQuickActions(context),
                const SizedBox(height: 24),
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
    );
  }

  Widget _buildStoriesRow(BuildContext context) {
    final names = ['Alex', 'Jordan', 'Taylor', 'Sam', 'Robin', 'Morgan'];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                'Who Liked You',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.outfit(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: VynkColors.textPrimary,
                ),
              ),
            ),
            const SizedBox(width: 8),
            VynkScaleTap(
              semanticLabel: 'View all likes',
              onTap: () => context.go('/home/likes'),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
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
          height: 92,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: names.length,
            separatorBuilder: (_, index) => const SizedBox(width: 14),
            itemBuilder: (context, index) {
              final isNew = index < 3;
              return VynkScaleTap(
                semanticLabel: '${names[index]}, ${isNew ? "new like" : "like"}',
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
                        fontWeight: isNew ? FontWeight.w700 : FontWeight.w400,
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildDailyMissions() {
    final completedCount = _missionDone.where((e) => e).length;
    final progress = completedCount / _missions.length;

    return VynkGlassCard(
      padding: const EdgeInsets.all(20),
      borderRadius: 22,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  'Daily Missions',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.outfit(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: VynkColors.textPrimary,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  gradient: VynkColors.heroGradient,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    VynkAnimatedCounter(
                      value: completedCount,
                      style: GoogleFonts.outfit(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                    Text(
                      ' / ${_missions.length}',
                      style: GoogleFonts.outfit(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: progress, end: progress),
              duration: VynkMotion.resolve(context, VynkMotion.normal),
              curve: VynkMotion.easeOut,
              builder: (context, val, _) {
                return LinearProgressIndicator(
                  value: val,
                  minHeight: 6,
                  backgroundColor: VynkColors.surfaceLight,
                  valueColor: const AlwaysStoppedAnimation(VynkColors.primary),
                );
              },
            ),
          ),
          const SizedBox(height: 14),
          ..._missions.asMap().entries.map((entry) {
            final idx = entry.key;
            final m = entry.value;
            final done = _missionDone[idx];
            return Semantics(
              button: true,
              toggled: done,
              label: m.$2,
              child: InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () {
                  HapticFeedback.selectionClick();
                  setState(() => _missionDone[idx] = !done);
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    children: [
                      Text(m.$1, style: const TextStyle(fontSize: 16)),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          m.$2,
                          style: GoogleFonts.outfit(
                            color: done
                                ? VynkColors.textMuted
                                : VynkColors.textSecondary,
                            decoration:
                                done ? TextDecoration.lineThrough : null,
                            fontSize: 13,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      SizedBox(
                        width: 22,
                        height: 22,
                        child: done
                            ? const VynkCheckmarkDraw(
                                size: 20,
                                color: VynkColors.success,
                                strokeWidth: 2.2,
                              )
                            : Icon(
                                Icons.circle_outlined,
                                size: 20,
                                color: VynkColors.textMuted
                                    .withValues(alpha: 0.45),
                              ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildCalculatorBanner(BuildContext context) {
    return VynkScaleTap(
      semanticLabel: 'Open MBTI Chemistry Calculator',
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
              color: VynkColors.accent.withValues(alpha: 0.14),
              blurRadius: 16,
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
            const Icon(Icons.arrow_forward_ios_rounded,
                color: VynkColors.accentLight, size: 16),
          ],
        ),
      ),
    );
  }

  Widget _buildMomentsCarousel(BuildContext context) {
    return SizedBox(
      height: 140,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: _momentIdeas.length,
        separatorBuilder: (_, index) => const SizedBox(width: 12),
        itemBuilder: (context, index) {
          final item = _momentIdeas[index];
          return VynkScaleTap(
            semanticLabel: '${item.title}: ${item.subtitle}',
            onTap: () => context.go('/home/matches'),
            child: ClipRRect(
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
                            Colors.black.withValues(alpha: 0.85),
                            Colors.transparent,
                          ],
                        ),
                      ),
                    ),
                    Positioned(
                      top: 10,
                      left: 10,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 4),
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
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.outfit(
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                              fontSize: 15,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            item.subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.outfit(
                              fontSize: 12,
                              color: Colors.white.withValues(alpha: 0.82),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildQuickActions(BuildContext context) {
    return Column(
      children: [
        VynkScaleTap(
          semanticLabel: 'Curated Personality Matches',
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
                  child: const Icon(Icons.favorite_rounded,
                      color: VynkColors.primary),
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
                const Icon(Icons.arrow_forward_ios_rounded,
                    size: 15, color: VynkColors.textMuted),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        VynkScaleTap(
          semanticLabel: 'Retake Personality Assessment',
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
                  child: const Icon(Icons.psychology_outlined,
                      color: VynkColors.accentLight),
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
                const Icon(Icons.arrow_forward_ios_rounded,
                    size: 15, color: VynkColors.textMuted),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPlusBanner() {
    return VynkScaleTap(
      semanticLabel: 'Vynk Plus Upgrade',
      onTap: _showPlusSheet,
      child: Container(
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
                      const Icon(Icons.bolt_rounded,
                          color: VynkColors.gold, size: 18),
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
            const SizedBox(width: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                gradient: VynkColors.heroGradient,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                'Upgrade',
                maxLines: 1,
                softWrap: false,
                style: GoogleFonts.outfit(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                  fontSize: 12,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AppBarIconAction extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String tooltip;
  final VoidCallback onTap;

  const _AppBarIconAction({
    required this.icon,
    required this.color,
    required this.tooltip,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: tooltip,
      child: Tooltip(
        message: tooltip,
        child: VynkScaleTap(
          onTap: onTap,
          child: SizedBox(
            width: 44,
            height: 48,
            child: Center(
              child: Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: VynkColors.surfaceLight.withValues(alpha: 0.85),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.08),
                  ),
                ),
                child: Icon(icon, color: color, size: 19),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
