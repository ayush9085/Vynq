import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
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
import '../../widgets/date_planner_sheets.dart';
import '../../widgets/product_tour_overlay.dart';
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
  StreamSubscription<Map<String, dynamic>>? _wsSub;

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
      if (me != null) {
        unawaited(VynkTourController.instance.init(serverState: me.tourState));
      }
      setState(() {
        _me = me;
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

  Future<void> _openMatchDetail(
    MatchItem m, {
    String heroScope = 'home_top',
  }) async {
    final changed = await context.push<bool>(
      '/home/match-detail',
      extra: {
        'match': m,
        'heroTag': VynkHeroTags.profilePhoto(m.matchUserId, scope: heroScope),
      },
    );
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
          _openMatchDetail(m, heroScope: 'home_saved');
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
                          color: VynkColors.surface,
                          borderRadius: BorderRadius.circular(VynkRadii.md),
                          border: Border.all(
                            color: VynkColors.success.withValues(alpha: 0.4),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Icon(
                                  Icons.shield_outlined,
                                  color: VynkColors.success,
                                  size: 19,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'Home safe?',
                                    style: GoogleFonts.outfit(
                                      color: VynkColors.textPrimary,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 15,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 3),
                            Text(
                              'Check-in after your date with $who',
                              style: VynkText.metadata(context),
                            ),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                Expanded(
                                  child: VynkButton(
                                    label: "I'm good",
                                    height: 40,
                                    variant: VynkButtonVariant.secondary,
                                    onPressed: () =>
                                        NotificationService.instance
                                            .markHomeSafe(status: 'good'),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: OutlinedButton(
                                    style: OutlinedButton.styleFrom(
                                      minimumSize: const Size.fromHeight(40),
                                      foregroundColor: VynkColors.nope,
                                      side: BorderSide(
                                        color: VynkColors.nope
                                            .withValues(alpha: 0.45),
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(
                                          VynkRadii.md,
                                        ),
                                      ),
                                    ),
                                    onPressed: () => showHomeSafeHelpSheet(
                                      context,
                                      checkIn: checkIn,
                                    ),
                                    child: Text(
                                      'I need help',
                                      style: GoogleFonts.outfit(
                                        fontWeight: FontWeight.w600,
                                        fontSize: 13.5,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                  ValueListenableBuilder<Map<String, dynamic>?>(
                    valueListenable:
                        NotificationService.instance.duePostDateFeedback,
                    builder: (_, fb, _) {
                      if (fb == null) return const SizedBox.shrink();
                      final who =
                          (fb['match_name'] as String?) ?? 'your match';
                      final dateId = (fb['date_id'] as String?) ?? '';
                      if (dateId.isEmpty) return const SizedBox.shrink();
                      return Container(
                        margin: const EdgeInsets.only(bottom: 14),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: VynkColors.surface,
                          borderRadius: BorderRadius.circular(VynkRadii.md),
                          border: Border.all(color: VynkColors.borderSubtle),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'How did it go with ${who.split(' ').first}?',
                                    style: VynkText.body(
                                      context,
                                      color: VynkColors.textPrimary,
                                    ).copyWith(fontWeight: FontWeight.w600),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'Private reflection · Never shared',
                                    style: VynkText.caption(context),
                                  ),
                                ],
                              ),
                            ),
                            TextButton(
                              onPressed: () => showPrivatePostDateFeedbackSheet(
                                context,
                                dateId: dateId,
                                partnerName: who,
                              ),
                              child: const Text('Reflect'),
                            ),
                            IconButton(
                              tooltip: 'Dismiss',
                              icon: const Icon(Icons.close_rounded, size: 18),
                              onPressed: () => NotificationService.instance
                                  .dismissPostDateFeedback(dateId),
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
                    style: VynkText.display(context).copyWith(fontSize: 25),
                  ),
                  if (_me?.isPaused == true) ...[
                    const SizedBox(height: 4),
                    Text(
                      'Discovery is paused — only active chats see you',
                      style: VynkText.metadata(context),
                    ),
                  ],
                  const SizedBox(height: 22),

                  // Today's Top Pick
                  VynkSectionHeader(
                    title: "Today's Top Pick",
                    actionLabel: 'Discover all',
                    onAction: () => context.go('/home/matches'),
                  ),
                  const SizedBox(height: 12),
                  _loading
                      ? const VynkSkeletonBox(
                          height: 340,
                          borderRadius: 18,
                        )
                      : _buildTopPickCard(context),
                  if (!_loading && _curatedMatches.isNotEmpty) ...[
                    const SizedBox(height: 28),
                    VynkSectionHeader(
                      title: 'Curated For You',
                      actionLabel: 'See deck',
                      onAction: () => context.go('/home/matches'),
                    ),
                    const SizedBox(height: 12),
                    _buildCuratedStrip(context),
                  ],
                  const SizedBox(height: 28),

                  // Who Liked You (Quiet summary — zero circular avatar strip)
                  VynkSectionHeader(
                    title: 'Who Liked You',
                    actionLabel: _likes.isNotEmpty
                        ? '${_likes.length} waiting'
                        : 'Open Likes',
                    onAction: () => context.go('/home/likes'),
                  ),
                  const SizedBox(height: 10),
                  _buildLikesSummary(context),
                  const SizedBox(height: 28),

                  // Recent Conversations
                  if (_recentChats.isNotEmpty) ...[
                    VynkSectionHeader(
                      title: 'Continue Chatting',
                      actionLabel: 'All chats',
                      onAction: () => context.go('/home/chat'),
                    ),
                    const SizedBox(height: 8),
                    ..._recentChats.take(3).map(_buildRecentChatTile),
                    const SizedBox(height: 24),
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

    final whyReason = pick.reasons.isNotEmpty
        ? pick.reasons.first
        : (pick.explanation.isNotEmpty ? pick.explanation : quote);

    return Container(
      decoration: BoxDecoration(
        color: VynkColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: VynkColors.borderSubtle),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          GestureDetector(
            onTap: () => _openMatchDetail(pick, heroScope: 'home_top'),
            child: SizedBox(
              height: 320,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Hero(
                    tag: VynkHeroTags.profilePhoto(
                      pick.matchUserId,
                      scope: 'home_top',
                    ),
                    child: VynkBlindRevealPhoto(
                      blurred: blurPhoto,
                      child: CachedNetworkImage(
                        imageUrl: photoUrl,
                        fit: BoxFit.cover,
                        placeholder: (_, _) => Container(
                          color: VynkColors.surfaceLight,
                        ),
                      ),
                    ),
                  ),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Color(0x300D0D0D),
                          Colors.transparent,
                          Color(0xCC0D0D0D),
                          Color(0xF50D0D0D),
                        ],
                        stops: [0.0, 0.4, 0.74, 1.0],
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
                          suffixLabel: 'Vynk',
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
                                        fontWeight: FontWeight.w700,
                                        fontSize: 23,
                                        letterSpacing: -0.3,
                                      ),
                                    ),
                                  ),
                                  if (pick.isVerified) ...[
                                    const SizedBox(width: 6),
                                    const Icon(
                                      Icons.verified_rounded,
                                      color: VynkColors.superLike,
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
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                        const SizedBox(height: 8),
                        Text(
                          whyReason,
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
                    height: 48,
                    variant: VynkButtonVariant.secondary,
                    onPressed: () =>
                        _openMatchDetail(pick, heroScope: 'home_top'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: VynkButton(
                    label: 'Message',
                    icon: Icons.chat_bubble_outline_rounded,
                    height: 48,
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

  Widget _buildCuratedStrip(BuildContext context) {
    return SizedBox(
      height: 204,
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
            onTap: () => _openMatchDetail(m, heroScope: 'home_curated'),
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
                  Hero(
                    tag: VynkHeroTags.profilePhoto(
                      m.matchUserId,
                      scope: 'home_curated',
                    ),
                    child: VynkBlindRevealPhoto(
                      blurred: m.shouldBlurPhoto,
                      maxSigma: 12,
                      child: CachedNetworkImage(
                        imageUrl: photoUrl,
                        fit: BoxFit.cover,
                        placeholder: (_, _) =>
                            Container(color: VynkColors.surfaceLight),
                      ),
                    ),
                  ),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.transparent,
                          Color(0xDD0D0D0D),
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

  Widget _buildLikesSummary(BuildContext context) {
    if (_likes.isEmpty) {
      return Text(
        'People who like your profile will appear here.',
        style: VynkText.metadata(context),
      );
    }

    final first = _likes.first.match;
    final others = _likes.length - 1;
    final subtitle = others > 0
        ? '${first.name} and $others other${others == 1 ? '' : 's'} liked you'
        : '${first.name} liked your profile';

    return InkWell(
      borderRadius: BorderRadius.circular(VynkRadii.md),
      onTap: () => context.go('/home/likes'),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        decoration: BoxDecoration(
          color: VynkColors.surface,
          borderRadius: BorderRadius.circular(VynkRadii.md),
          border: Border.all(color: VynkColors.borderSubtle),
        ),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: VynkColors.primary.withValues(alpha: 0.14),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.favorite_rounded,
                color: VynkColors.primary,
                size: 18,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.outfit(
                      color: VynkColors.textPrimary,
                      fontWeight: FontWeight.w600,
                      fontSize: 14.5,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Review incoming likes & compliments',
                    style: VynkText.caption(context),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              color: VynkColors.textMuted,
              size: 20,
            ),
          ],
        ),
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
