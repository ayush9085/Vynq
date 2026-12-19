import 'dart:async';
import 'dart:ui';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../models/api_models.dart';
import '../../motion.dart';
import '../../services/api_service.dart';
import '../../services/notification_service.dart';
import '../../services/realtime_service.dart';
import '../../theme.dart';
import '../../utils/vynk_images.dart';
import '../../utils/vynk_time.dart';
import '../../widgets/vynk_components.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _api = ApiService();

  bool _loading = true;
  UserProfile? _me;
  MatchItem? _topPick;
  List<MatchItem> _curatedMatches = [];
  List<LikeReceivedItem> _likes = [];
  List<Conversation> _recentChats = [];
  String? _selectedMood;
  StreamSubscription<Map<String, dynamic>>? _wsSub;

  static const _moodOptions = [
    '☕ Coffee run',
    '🎧 Late-night talk',
    '🎬 Movie night',
    '🚶 Sunset walk',
    '📚 Study date',
    '✨ Open to chat',
  ];

  @override
  void initState() {
    super.initState();
    _loadDashboard();
    _wsSub = RealtimeService.instance.events.listen((event) {
      final t = event['type'];
      if (t == 'message' || t == 'notification') {
        _loadDashboard(silent: true);
      }
    });
  }

  @override
  void dispose() {
    _wsSub?.cancel();
    super.dispose();
  }

  Future<void> _loadDashboard({bool silent = false}) async {
    if (!silent && mounted) {
      setState(() => _loading = true);
    }

    try {
      final token = await _api.token();
      if (token == null || token.isEmpty) {
        if (mounted) setState(() => _loading = false);
        return;
      }

      final meFuture = _api.myProfile().catchError((_) => throw Exception());
      final matchesFuture = _api.findMatches().catchError((_) => <MatchItem>[]);
      final likesFuture =
          _api.getLikesReceived().catchError((_) => <LikeReceivedItem>[]);
      final chatsFuture =
          _api.getConversations().catchError((_) => <Conversation>[]);

      UserProfile? me;
      try {
        me = await meFuture;
      } catch (_) {}
      final matches = await matchesFuture;
      final likes = await likesFuture;
      final chats = await chatsFuture;

      if (!mounted) return;
      setState(() {
        _me = me;
        _selectedMood = me?.moodTag;
        _topPick = matches.isNotEmpty ? matches.first : null;
        _curatedMatches = matches.length > 1 ? matches.skip(1).take(6).toList() : [];
        _likes = likes;
        _recentChats = chats;
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _greeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good morning';
    if (hour < 17) return 'Good afternoon';
    return 'Good evening';
  }

  Future<void> _setMood(String mood) async {
    HapticFeedback.selectionClick();
    final next = _selectedMood == mood ? '' : mood;
    setState(() => _selectedMood = next.isEmpty ? null : next);
    try {
      await _api.updateProfile(moodTag: next);
    } catch (_) {}
  }

  void _openActivitySheet() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => _ActivitySheet(
        onTapEvent: (e) {
          Navigator.pop(ctx);
          NotificationService.instance.markRead(ids: [e.id]);
          if ((e.type == 'message' || e.type == 'match') &&
              e.actorId.isNotEmpty) {
            context.push(
              '/chat/${e.actorId}',
              extra: {
                'name': e.actorName,
                'mbti': e.actorMbti,
                if (e.actorPhotoVersion != null)
                  'photoVersion': e.actorPhotoVersion!,
                if (e.actorUsername != null) 'username': e.actorUsername!,
              },
            );
          } else {
            context.go('/home/likes');
          }
        },
      ),
    );
  }

  Future<void> _openMatchDetail(MatchItem m) async {
    final changed = await context.push<bool>('/home/match-detail', extra: m);
    if (changed == true && mounted) {
      _loadDashboard(silent: true);
    }
  }

  void _openSavedProfilesSheet() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => _SavedProfilesSheet(
        onOpenMatch: (m) {
          Navigator.pop(ctx);
          _openMatchDetail(m);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (TickerMode.valuesOf(context).enabled) {
      Theme.of(context);
    }
    final firstName = _me?.firstName.trim();
    final greetingLine = (firstName != null && firstName.isNotEmpty)
        ? '${_greeting()}, $firstName'
        : _greeting();

    return Scaffold(
      backgroundColor: VynkColors.background,
      body: RefreshIndicator(
        color: VynkColors.primary,
        backgroundColor: VynkColors.surface,
        onRefresh: () => _loadDashboard(silent: true),
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverAppBar(
              floating: true,
              pinned: false,
              backgroundColor: VynkColors.background.withValues(alpha: 0.96),
              surfaceTintColor: Colors.transparent,
              titleSpacing: 20,
              centerTitle: false,
              title: const VynkLogo(height: 26),
              actions: [
                ValueListenableBuilder<int>(
                  valueListenable: NotificationService.instance.unreadTotal,
                  builder: (_, count, _) => _HeaderIconButton(
                    icon: Icons.notifications_none_rounded,
                    tooltip: 'Activity',
                    badgeCount: count,
                    onTap: _openActivitySheet,
                  ),
                ),
                _HeaderIconButton(
                  icon: Icons.bookmark_outline_rounded,
                  tooltip: 'Saved profiles',
                  onTap: _openSavedProfilesSheet,
                ),
                _HeaderIconButton(
                  icon: Icons.insights_rounded,
                  tooltip: 'Personality Insights',
                  onTap: () => context.push('/analytics'),
                ),
                const SizedBox(width: 12),
              ],
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 36),
              sliver: SliverList(
                delegate: SliverChildListDelegate([
                  ValueListenableBuilder<Map<String, dynamic>?>(
                    valueListenable:
                        NotificationService.instance.dueSafetyCheckIn,
                    builder: (_, checkIn, _) {
                      if (checkIn == null) return const SizedBox.shrink();
                      final who =
                          (checkIn['match_name'] as String?) ?? 'your match';
                      return Container(
                        margin: const EdgeInsets.only(bottom: 14),
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: VynkColors.success.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: VynkColors.success.withValues(alpha: 0.35),
                          ),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.shield_rounded,
                              color: VynkColors.success,
                              size: 22,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Did you get home safe?',
                                    style: GoogleFonts.outfit(
                                      color: VynkColors.textPrimary,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 14,
                                    ),
                                  ),
                                  Text(
                                    'Scheduled check-in after meeting $who',
                                    style: GoogleFonts.outfit(
                                      color: VynkColors.textSecondary,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            TextButton(
                              onPressed: () =>
                                  NotificationService.instance.markHomeSafe(),
                              child: const Text("I'm Safe"),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                  // Personal Header
                  Text(
                    greetingLine,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.outfit(
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                      color: VynkColors.textPrimary,
                      letterSpacing: -0.4,
                    ),
                  ),
                  if (_me?.isPaused == true) ...[
                    const SizedBox(height: 3),
                    Text(
                      'Discovery is paused — only active chats see you',
                      style: GoogleFonts.outfit(
                        fontSize: 12.5,
                        color: VynkColors.textSecondary,
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),

                  // Quick Mood / Vibe Strip
                  SizedBox(
                    height: 36,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: _moodOptions.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 8),
                      itemBuilder: (context, idx) {
                        final m = _moodOptions[idx];
                        final active = _selectedMood == m;
                        return VynkScaleTap(
                          onTap: () => _setMood(m),
                          child: AnimatedContainer(
                            duration:
                                VynkMotion.resolve(context, VynkMotion.fast),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 13,
                              vertical: 7,
                            ),
                            decoration: BoxDecoration(
                              color: active
                                  ? VynkColors.primary.withValues(alpha: 0.14)
                                  : VynkColors.surface,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: active
                                    ? VynkColors.primary.withValues(alpha: 0.45)
                                    : VynkColors.borderSubtle,
                              ),
                            ),
                            child: Text(
                              m,
                              style: GoogleFonts.outfit(
                                color: active
                                    ? VynkColors.primary
                                    : VynkColors.textSecondary,
                                fontSize: 12.5,
                                fontWeight:
                                    active ? FontWeight.w700 : FontWeight.w500,
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  if (!_loading &&
                      (_curatedMatches.isNotEmpty || _likes.isNotEmpty)) ...[
                    const SizedBox(height: 18),
                    _buildActiveStoriesBar(context),
                  ],
                  const SizedBox(height: 20),

                  // Today's Top Pick
                  _sectionHeader(
                    title: "Today's Top Pick",
                    actionLabel: 'Discover all',
                    onAction: () => context.go('/home/matches'),
                  ),
                  const SizedBox(height: 12),
                  _loading
                      ? const VynkSkeletonBox(
                          height: 360,
                          borderRadius: 20,
                        )
                      : _buildTopPickCard(context),
                  if (!_loading && _curatedMatches.isNotEmpty) ...[
                    const SizedBox(height: 24),
                    _sectionHeader(
                      title: 'Curated For You',
                      actionLabel: 'See deck',
                      onAction: () => context.go('/home/matches'),
                    ),
                    const SizedBox(height: 12),
                    _buildCuratedStrip(context),
                  ],
                  const SizedBox(height: 26),

                  // Who Liked You (Real incoming likes)
                  _sectionHeader(
                    title: 'Who Liked You',
                    actionLabel: _likes.isNotEmpty
                        ? '${_likes.length} waiting'
                        : 'Open Likes',
                    onAction: () => context.go('/home/likes'),
                  ),
                  const SizedBox(height: 12),
                  _buildLikesStrip(context),
                  const SizedBox(height: 26),

                  // Recent Conversations
                  if (_recentChats.isNotEmpty) ...[
                    _sectionHeader(
                      title: 'Continue Chatting',
                      actionLabel: 'All chats',
                      onAction: () => context.go('/home/chat'),
                    ),
                    const SizedBox(height: 10),
                    ..._recentChats.take(3).map(_buildRecentChatTile),
                    const SizedBox(height: 22),
                  ],

                  // Clean inline shortcut (replaces boxy SaaS card grid)
                  InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () => context.push('/calculator'),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 10,
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: VynkColors.surfaceLight,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Icon(
                              Icons.bolt_rounded,
                              color: VynkColors.primary,
                              size: 20,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Chemistry Lab',
                                  style: GoogleFonts.outfit(
                                    color: VynkColors.textPrimary,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 15,
                                  ),
                                ),
                                Text(
                                  'Compare personality fit with @username or type',
                                  style: GoogleFonts.outfit(
                                    color: VynkColors.textSecondary,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Icon(
                            Icons.chevron_right_rounded,
                            color: VynkColors.textMuted,
                          ),
                        ],
                      ),
                    ),
                  ),
                ]),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sectionHeader({
    required String title,
    required String actionLabel,
    required VoidCallback onAction,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.outfit(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: VynkColors.textPrimary,
            ),
          ),
        ),
        TextButton(
          onPressed: onAction,
          style: TextButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            minimumSize: const Size(44, 36),
          ),
          child: Text(
            actionLabel,
            style: GoogleFonts.outfit(
              color: VynkColors.primaryLight,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildTopPickCard(BuildContext context) {
    final pick = _topPick;
    if (pick == null) {
      return Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: VynkColors.surface,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: VynkColors.borderSubtle),
        ),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: VynkColors.surfaceLight,
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Icon(
                Icons.explore_rounded,
                color: VynkColors.primaryLight,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Ready to explore profiles',
                    style: GoogleFonts.outfit(
                      color: VynkColors.textPrimary,
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Open Discover to swipe or search by @username.',
                    style: GoogleFonts.outfit(
                      color: VynkColors.textSecondary,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            VynkButton(
              label: 'Explore',
              width: 96,
              height: 40,
              onPressed: () => context.go('/home/matches'),
            ),
          ],
        ),
      );
    }

    final photoUrl = VynkImages.userPhoto(
      userId: pick.matchUserId,
      photoVersion: pick.photoVersion,
      fallbackSeed: pick.name,
    );
    final blurPhoto = pick.shouldBlurPhoto;
    final quote = pick.prompts.isNotEmpty
        ? '"${pick.prompts.first['answer'] ?? ''}"'
        : (pick.bio?.isNotEmpty == true ? pick.bio! : pick.explanation);

    return Container(
      decoration: BoxDecoration(
        color: VynkColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: VynkColors.borderSubtle),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          GestureDetector(
            onTap: () => _openMatchDetail(pick),
            child: SizedBox(
              height: 344,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  ImageFiltered(
                    imageFilter: blurPhoto
                        ? ImageFilter.blur(sigmaX: 16, sigmaY: 16)
                        : ImageFilter.blur(sigmaX: 0, sigmaY: 0),
                    child: CachedNetworkImage(
                      imageUrl: photoUrl,
                      fit: BoxFit.cover,
                      placeholder: (_, _) => Container(
                        color: VynkColors.surfaceLight,
                      ),
                    ),
                  ),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Color(0x3809090C),
                          Colors.transparent,
                          Color(0xCE09090C),
                          Color(0xF509090C),
                        ],
                        stops: [0.0, 0.42, 0.76, 1.0],
                      ),
                    ),
                  ),
                  Positioned(
                    top: 14,
                    left: 14,
                    right: 14,
                    child: Row(
                      children: [
                        if (pick.isOnline)
                          _OverlayChip(
                            icon: Icons.circle,
                            iconSize: 8,
                            iconColor: VynkColors.success,
                            label: 'Online now',
                          )
                        else if ((pick.locationTag ?? '').trim().isNotEmpty)
                          _OverlayChip(
                            icon: Icons.location_on_rounded,
                            iconSize: 13,
                            iconColor: Colors.white,
                            label: pick.locationTag!.trim(),
                          ),
                        const Spacer(),
                        VynkCompatibilityBadge(
                          score: pick.compatibilityScore.toInt(),
                        ),
                      ],
                    ),
                  ),
                  Positioned(
                    left: 16,
                    right: 16,
                    bottom: 14,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      pick.age != null
                                          ? '${pick.name}, ${pick.age}'
                                          : pick.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: GoogleFonts.outfit(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w800,
                                        fontSize: 23,
                                        letterSpacing: -0.3,
                                      ),
                                    ),
                                  ),
                                  if (pick.isVerified) ...[
                                    const SizedBox(width: 6),
                                    const Icon(
                                      Icons.verified_rounded,
                                      color: VynkColors.success,
                                      size: 18,
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            VynkPersonalityBadge(
                              mbti: pick.mbti,
                              fontSize: 11,
                            ),
                          ],
                        ),
                        if ((pick.username ?? '').isNotEmpty ||
                            (pick.moodTag ?? '').isNotEmpty) ...[
                          const SizedBox(height: 3),
                          Text(
                            [
                              if ((pick.username ?? '').isNotEmpty)
                                '@${pick.username}',
                              if ((pick.moodTag ?? '').isNotEmpty)
                                pick.moodTag!,
                            ].join(' · '),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.outfit(
                              color: Colors.white70,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                        const SizedBox(height: 8),
                        Text(
                          quote,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.outfit(
                            color: Colors.white.withValues(alpha: 0.9),
                            fontSize: 13.5,
                            height: 1.35,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
            child: Row(
              children: [
                Expanded(
                  child: VynkButton(
                    label: 'View Profile',
                    height: 44,
                    variant: VynkButtonVariant.secondary,
                    onPressed: () => _openMatchDetail(pick),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: VynkButton(
                    label: 'Message',
                    icon: Icons.chat_bubble_rounded,
                    height: 44,
                    onPressed: () => context.push(
                      '/chat/${pick.matchUserId}',
                      extra: {
                        'name': pick.name,
                        'mbti': pick.mbti,
                        if (pick.photoVersion != null)
                          'photoVersion': pick.photoVersion!,
                        if (pick.username != null) 'username': pick.username!,
                      },
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActiveStoriesBar(BuildContext context) {
    final seen = <String>{};
    final people = <MatchItem>[];
    for (final item in _likes) {
      if (seen.add(item.match.matchUserId)) {
        people.add(item.match);
      }
    }
    for (final m in _curatedMatches) {
      if (seen.add(m.matchUserId)) {
        people.add(m);
      }
    }
    if (people.isEmpty) return const SizedBox.shrink();

    return SizedBox(
      height: 88,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: people.length.clamp(0, 12),
        separatorBuilder: (_, _) => const SizedBox(width: 14),
        itemBuilder: (context, index) {
          final m = people[index];
          final photoUrl = VynkImages.userPhoto(
            userId: m.matchUserId,
            photoVersion: m.photoVersion,
            fallbackSeed: m.name,
          );
          final highlightRing = m.isOnline || m.compatibilityScore >= 80;
          return VynkScaleTap(
            onTap: () => _openMatchDetail(m),
            child: SizedBox(
              width: 64,
              child: Column(
                children: [
                  Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(2.4),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: highlightRing ? VynkColors.heroGradient : null,
                          border: highlightRing
                              ? null
                              : Border.all(
                                  color: VynkColors.borderSubtle,
                                  width: 1.5,
                                ),
                        ),
                        child: Container(
                          padding: const EdgeInsets.all(2),
                          decoration: BoxDecoration(
                            color: VynkColors.background,
                            shape: BoxShape.circle,
                          ),
                          child: ClipOval(
                            child: SizedBox(
                              width: 52,
                              height: 52,
                              child: ImageFiltered(
                                imageFilter: m.shouldBlurPhoto
                                    ? ImageFilter.blur(sigmaX: 10, sigmaY: 10)
                                    : ImageFilter.blur(sigmaX: 0, sigmaY: 0),
                                child: CachedNetworkImage(
                                  imageUrl: photoUrl,
                                  fit: BoxFit.cover,
                                  placeholder: (_, _) => Container(
                                    color: VynkColors.surfaceLight,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      if (m.isOnline)
                        Positioned(
                          right: 2,
                          bottom: 2,
                          child: Container(
                            width: 12,
                            height: 12,
                            decoration: BoxDecoration(
                              color: VynkColors.success,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: VynkColors.background,
                                width: 2,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  Text(
                    m.name.split(' ').first,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: GoogleFonts.outfit(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: VynkColors.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildCuratedStrip(BuildContext context) {
    return SizedBox(
      height: 212,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: _curatedMatches.length,
        separatorBuilder: (_, _) => const SizedBox(width: 12),
        itemBuilder: (context, index) {
          final m = _curatedMatches[index];
          final photoUrl = VynkImages.userPhoto(
            userId: m.matchUserId,
            photoVersion: m.photoVersion,
            fallbackSeed: m.name,
          );
          return VynkScaleTap(
            onTap: () => _openMatchDetail(m),
            child: Container(
              width: 152,
              decoration: BoxDecoration(
                color: VynkColors.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: VynkColors.borderSubtle),
              ),
              clipBehavior: Clip.antiAlias,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  ImageFiltered(
                    imageFilter: m.shouldBlurPhoto
                        ? ImageFilter.blur(sigmaX: 12, sigmaY: 12)
                        : ImageFilter.blur(sigmaX: 0, sigmaY: 0),
                    child: CachedNetworkImage(
                      imageUrl: photoUrl,
                      fit: BoxFit.cover,
                      placeholder: (_, _) =>
                          Container(color: VynkColors.surfaceLight),
                    ),
                  ),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.transparent,
                          Color(0xE009090C),
                        ],
                        stops: [0.45, 1.0],
                      ),
                    ),
                  ),
                  Positioned(
                    top: 10,
                    right: 10,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.58),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        '${m.compatibilityScore.toInt()}%',
                        style: GoogleFonts.outfit(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: 12,
                    right: 12,
                    bottom: 10,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          m.age != null ? '${m.name}, ${m.age}' : m.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.outfit(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                            fontSize: 14,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          [
                            m.mbti,
                            if (m.isOnline) 'Online',
                          ].join(' · '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.outfit(
                            color: Colors.white70,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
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
    );
  }

  Widget _buildLikesStrip(BuildContext context) {
    if (_likes.isEmpty) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: VynkColors.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: VynkColors.borderSubtle),
        ),
        child: Row(
          children: [
            Icon(
              Icons.favorite_border_rounded,
              color: VynkColors.textMuted,
              size: 22,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'People who like your profile appear here.',
                style: GoogleFonts.outfit(
                  color: VynkColors.textSecondary,
                  fontSize: 13,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return SizedBox(
      height: 92,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: _likes.length,
        separatorBuilder: (_, _) => const SizedBox(width: 14),
        itemBuilder: (context, index) {
          final item = _likes[index];
          final m = item.match;
          final url = VynkImages.userPhoto(
            userId: m.matchUserId,
            photoVersion: m.photoVersion,
            fallbackSeed: m.name,
          );
          return VynkScaleTap(
            onTap: () => _openMatchDetail(m),
            child: Column(
              children: [
                Container(
                  padding: const EdgeInsets.all(2.5),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: item.isMatch ? VynkColors.heroGradient : null,
                    border: item.isMatch
                        ? null
                        : Border.all(
                            color: VynkColors.primary.withValues(alpha: 0.5),
                            width: 1.8,
                          ),
                  ),
                  child: ClipOval(
                    child: SizedBox(
                      width: 56,
                      height: 56,
                      child: ImageFiltered(
                        imageFilter: m.shouldBlurPhoto
                            ? ImageFilter.blur(sigmaX: 10, sigmaY: 10)
                            : ImageFilter.blur(sigmaX: 0, sigmaY: 0),
                        child: CachedNetworkImage(
                          imageUrl: url,
                          fit: BoxFit.cover,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                SizedBox(
                  width: 66,
                  child: Text(
                    m.name.split(' ').first,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: GoogleFonts.outfit(
                      fontSize: 12,
                      color: VynkColors.textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildRecentChatTile(Conversation chat) {
    final url = VynkImages.userPhoto(
      userId: chat.userId,
      photoVersion: chat.photoVersion,
      fallbackSeed: chat.name,
    );
    return Column(
      children: [
        ListTile(
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 2, vertical: 4),
          onTap: () => context.push(
            '/chat/${chat.userId}',
            extra: {
              'name': chat.name,
              'mbti': chat.mbti,
              if (chat.photoVersion != null) 'photoVersion': chat.photoVersion!,
              if (chat.username != null) 'username': chat.username!,
            },
          ),
          leading: Stack(
            clipBehavior: Clip.none,
            children: [
              CircleAvatar(
                radius: 23,
                backgroundColor: VynkColors.surfaceLight,
                backgroundImage: CachedNetworkImageProvider(url),
              ),
              if (chat.isOnline)
                Positioned(
                  right: 0,
                  bottom: 0,
                  child: Container(
                    width: 11,
                    height: 11,
                    decoration: BoxDecoration(
                      color: VynkColors.success,
                      shape: BoxShape.circle,
                      border:
                          Border.all(color: VynkColors.background, width: 2),
                    ),
                  ),
                ),
            ],
          ),
          title: Text(
            chat.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.outfit(
              color: VynkColors.textPrimary,
              fontWeight: FontWeight.w700,
              fontSize: 15.5,
            ),
          ),
          subtitle: Text(
            chat.isSender ? 'You: ${chat.lastMessage}' : chat.lastMessage,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.outfit(
              color: chat.unreadCount > 0
                  ? VynkColors.textPrimary
                  : VynkColors.textSecondary,
              fontWeight:
                  chat.unreadCount > 0 ? FontWeight.w600 : FontWeight.normal,
              fontSize: 13,
            ),
          ),
          trailing: Text(
            VynkTime.formatShortAgo(chat.timestamp),
            style: GoogleFonts.outfit(
              color: VynkColors.textMuted,
              fontSize: 11,
            ),
          ),
        ),
        Divider(height: 1, indent: 60, color: VynkColors.borderSubtle),
      ],
    );
  }
}

class _HeaderIconButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final int badgeCount;
  final VoidCallback onTap;

  const _HeaderIconButton({
    required this.icon,
    required this.tooltip,
    this.badgeCount = 0,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: tooltip,
      child: IconButton(
        tooltip: tooltip,
        onPressed: onTap,
        icon: Stack(
          clipBehavior: Clip.none,
          children: [
            Icon(icon, color: VynkColors.textPrimary, size: 22),
            if (badgeCount > 0)
              Positioned(
                right: -5,
                top: -4,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                  constraints: const BoxConstraints(minWidth: 15, minHeight: 15),
                  decoration: BoxDecoration(
                    color: VynkColors.primary,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Center(
                    child: Text(
                      badgeCount > 9 ? '9+' : '$badgeCount',
                      style: GoogleFonts.outfit(
                        color: Colors.white,
                        fontSize: 9,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _ActivitySheet extends StatelessWidget {
  final void Function(NotificationEventModel event) onTapEvent;

  const _ActivitySheet({required this.onTapEvent});

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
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
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Activity',
                    style: GoogleFonts.outfit(
                      color: VynkColors.textPrimary,
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: () => NotificationService.instance.markRead(),
                  child: Text(
                    'Mark all read',
                    style: GoogleFonts.outfit(
                      color: VynkColors.primaryLight,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(context).height * 0.55,
              ),
              child: ValueListenableBuilder<List<NotificationEventModel>>(
                valueListenable: NotificationService.instance.events,
                builder: (_, list, _) {
                  if (list.isEmpty) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 32),
                      child: Center(
                        child: Text(
                          'No recent notifications yet.',
                          style: GoogleFonts.outfit(color: VynkColors.textMuted),
                        ),
                      ),
                    );
                  }
                  return ListView.separated(
                    shrinkWrap: true,
                    itemCount: list.length,
                    separatorBuilder: (_, _) => Divider(
                      color: VynkColors.borderSubtle,
                      height: 1,
                    ),
                    itemBuilder: (_, idx) {
                      final e = list[idx];
                      final url = VynkImages.userPhoto(
                        userId: e.actorId,
                        photoVersion: e.actorPhotoVersion,
                        fallbackSeed: e.actorName,
                      );
                      return ListTile(
                        contentPadding: const EdgeInsets.symmetric(vertical: 4),
                        onTap: () => onTapEvent(e),
                        leading: CircleAvatar(
                          radius: 22,
                          backgroundColor: VynkColors.surfaceLight,
                          backgroundImage: CachedNetworkImageProvider(url),
                        ),
                        title: Text(
                          e.title,
                          style: GoogleFonts.outfit(
                            color: VynkColors.textPrimary,
                            fontWeight:
                                e.read ? FontWeight.w600 : FontWeight.w800,
                            fontSize: 14,
                          ),
                        ),
                        subtitle: Text(
                          e.body,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.outfit(
                            color: VynkColors.textSecondary,
                            fontSize: 12.5,
                          ),
                        ),
                        trailing: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              VynkTime.formatShortAgo(e.createdAt),
                              style: GoogleFonts.outfit(
                                color: VynkColors.textMuted,
                                fontSize: 11,
                              ),
                            ),
                            if (!e.read) ...[
                              const SizedBox(height: 4),
                              Container(
                                width: 8,
                                height: 8,
                                decoration: const BoxDecoration(
                                  color: VynkColors.primary,
                                  shape: BoxShape.circle,
                                ),
                              ),
                            ],
                          ],
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
class _SavedProfilesSheet extends StatefulWidget {
  final void Function(MatchItem match) onOpenMatch;

  const _SavedProfilesSheet({required this.onOpenMatch});

  @override
  State<_SavedProfilesSheet> createState() => _SavedProfilesSheetState();
}

class _SavedProfilesSheetState extends State<_SavedProfilesSheet> {
  final _api = ApiService();
  late Future<List<MatchItem>> _future;

  @override
  void initState() {
    super.initState();
    _future = _api.getSavedProfiles();
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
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
            const SizedBox(height: 16),
            Text(
              'Saved Profiles',
              style: GoogleFonts.outfit(
                color: VynkColors.textPrimary,
                fontSize: 20,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 10),
            ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(context).height * 0.55,
              ),
              child: FutureBuilder<List<MatchItem>>(
                future: _future,
                builder: (_, snap) {
                  if (snap.connectionState == ConnectionState.waiting) {
                    return const Padding(
                      padding: EdgeInsets.all(24),
                      child: Center(child: CircularProgressIndicator()),
                    );
                  }
                  final items = snap.data ?? const <MatchItem>[];
                  if (items.isEmpty) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 28),
                      child: Center(
                        child: Text(
                          'Bookmark a profile from Discover to save them here.',
                          textAlign: TextAlign.center,
                          style: GoogleFonts.outfit(color: VynkColors.textMuted),
                        ),
                      ),
                    );
                  }
                  return ListView.separated(
                    shrinkWrap: true,
                    itemCount: items.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (_, idx) {
                      final m = items[idx];
                      final url = VynkImages.userPhoto(
                        userId: m.matchUserId,
                        photoVersion: m.photoVersion,
                        fallbackSeed: m.name,
                      );
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        onTap: () => widget.onOpenMatch(m),
                        leading: CircleAvatar(
                          radius: 24,
                          backgroundColor: VynkColors.surfaceLight,
                          backgroundImage: CachedNetworkImageProvider(url),
                        ),
                        title: Text(
                          m.name,
                          style: GoogleFonts.outfit(
                            color: VynkColors.textPrimary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        subtitle: Text(
                          '${m.mbti} • ${m.compatibilityScore.toInt()}% match',
                          style: GoogleFonts.outfit(
                            color: VynkColors.textSecondary,
                            fontSize: 12,
                          ),
                        ),
                        trailing: IconButton(
                          tooltip: 'Remove bookmark',
                          icon: Icon(Icons.bookmark_remove_outlined,
                              color: VynkColors.textMuted),
                          onPressed: () async {
                            await _api.unsaveProfile(m.matchUserId);
                            if (mounted) {
                              setState(() => _future = _api.getSavedProfiles());
                            }
                          },
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OverlayChip extends StatelessWidget {
  final IconData icon;
  final double iconSize;
  final Color iconColor;
  final String label;

  const _OverlayChip({
    required this.icon,
    required this.iconSize,
    required this.iconColor,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.56),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: iconSize, color: iconColor),
          const SizedBox(width: 5),
          Text(
            label,
            style: GoogleFonts.outfit(
              color: Colors.white,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
