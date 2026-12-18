import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../models/api_models.dart';
import '../../motion.dart';
import '../../services/api_service.dart';
import '../../services/notification_service.dart';
import '../../theme.dart';
import '../../utils/vynk_images.dart';
import '../../widgets/vynk_components.dart';

class LikesScreen extends StatefulWidget {
  const LikesScreen({super.key});

  @override
  State<LikesScreen> createState() => _LikesScreenState();
}

class _LikesScreenState extends State<LikesScreen> {
  final _api = ApiService();
  List<LikeReceivedItem> _likes = [];
  bool _loading = true;
  String? _error;
  Timer? _pollTimer;

  @override
  void initState() {
    super.initState();
    _loadLikes();
    _pollTimer = Timer.periodic(
      const Duration(seconds: 6),
      (_) => _loadLikes(silent: true),
    );
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    super.dispose();
  }

  Future<void> _loadLikes({bool silent = false}) async {
    if (!silent && mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }

    try {
      final token = await _api.token();
      if (token == null || token.isEmpty) {
        if (!mounted) return;
        setState(() {
          _likes = [];
          _loading = false;
          _error = null;
        });
        return;
      }

      final items = await _api.getLikesReceived();
      if (!mounted) return;
      setState(() {
        _likes = items;
        _loading = false;
        _error = null;
      });
      NotificationService.instance.markRead(type: 'likes');
    } catch (e) {
      final msg = e.toString().replaceAll('Exception: ', '');
      if (msg.contains('401') || msg.contains('expired session')) {
        _pollTimer?.cancel();
      }
      if (!mounted || silent) return;
      setState(() {
        _loading = false;
        _error = msg;
      });
    }
  }

  Future<void> _likeBack(LikeReceivedItem item) async {
    HapticFeedback.mediumImpact();
    final m = item.match;
    final matched = await _api
        .recordSwipe(targetUserId: m.matchUserId, action: 'like')
        .catchError((_) => false);
    if (!mounted) return;
    setState(() {
      final idx = _likes.indexWhere(
        (x) => x.match.matchUserId == m.matchUserId,
      );
      if (idx != -1) {
        _likes[idx] = LikeReceivedItem(
          match: item.match,
          age: item.age,
          action: item.action,
          timestamp: item.timestamp,
          isMatch: true,
        );
      }
    });
    NotificationService.instance.refreshNow();
    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          matched || item.isMatch
              ? "It's a Match with ${m.name}! Tap Message to say hi."
              : 'Liked ${m.name} back!',
          style: GoogleFonts.outfit(fontWeight: FontWeight.w600),
        ),
        action: SnackBarAction(
          label: 'Message',
          textColor: VynkColors.primaryLight,
          onPressed: () => _openChat(m),
        ),
      ),
    );
  }

  void _openChat(MatchItem m) {
    context.push(
      '/chat/${m.matchUserId}',
      extra: {
        'name': m.name,
        'mbti': m.mbti,
        if (m.photoVersion != null) 'photoVersion': m.photoVersion!,
        if (m.username != null) 'username': m.username!,
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    if (TickerMode.valuesOf(context).enabled) {
      Theme.of(context);
    }
    final reduce = VynkMotion.reduceMotion(context);

    return Scaffold(
      backgroundColor: VynkColors.background,
      appBar: AppBar(
        backgroundColor: VynkColors.background,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        centerTitle: false,
        titleSpacing: 20,
        title: Row(
          children: [
            Text(
              'Likes You',
              style: GoogleFonts.outfit(
                color: VynkColors.textPrimary,
                fontWeight: FontWeight.w800,
                fontSize: 22,
                letterSpacing: -0.4,
              ),
            ),
            const SizedBox(width: 8),
            Text(
              '${_likes.length}',
              style: GoogleFonts.outfit(
                color: VynkColors.textMuted,
                fontWeight: FontWeight.w700,
                fontSize: 15,
              ),
            ),
          ],
        ),
      ),
      body: _loading
          ? GridView.builder(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              itemCount: 4,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                childAspectRatio: 0.72,
                crossAxisSpacing: 14,
                mainAxisSpacing: 14,
              ),
              itemBuilder: (_, _) => const VynkSkeletonBox(
                height: double.infinity,
                borderRadius: 24,
              ),
            )
          : _error != null && _likes.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 32),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.wifi_off_rounded,
                          size: 48,
                          color: VynkColors.primary,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Could not load incoming likes',
                          style: GoogleFonts.outfit(
                            color: VynkColors.textPrimary,
                            fontWeight: FontWeight.w700,
                            fontSize: 17,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          _error!,
                          textAlign: TextAlign.center,
                          style: GoogleFonts.outfit(
                            color: VynkColors.textMuted,
                            fontSize: 13,
                          ),
                        ),
                        const SizedBox(height: 16),
                        VynkButton(
                          label: 'Retry',
                          icon: Icons.refresh_rounded,
                          width: 150,
                          height: 48,
                          variant: VynkButtonVariant.secondary,
                          onPressed: _loadLikes,
                        ),
                      ],
                    ),
                  ),
                )
              : RefreshIndicator(
                  color: VynkColors.primary,
                  backgroundColor: VynkColors.surface,
                  onRefresh: () => _loadLikes(silent: true),
                  child: _likes.isEmpty
                      ? ListView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          children: [
                            const SizedBox(height: 120),
                            Center(
                              child: Padding(
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 32),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.favorite_border_rounded,
                                      size: 56,
                                      color: VynkColors.textMuted,
                                    ),
                                    const SizedBox(height: 14),
                                    Text(
                                      'No likes yet',
                                      style: GoogleFonts.outfit(
                                        color: VynkColors.textPrimary,
                                        fontWeight: FontWeight.w700,
                                        fontSize: 18,
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      'Upload a profile photo and swipe in Discover to start getting matches!',
                                      textAlign: TextAlign.center,
                                      style: GoogleFonts.outfit(
                                        color: VynkColors.textMuted,
                                        fontSize: 13,
                                      ),
                                    ),
                                    const SizedBox(height: 20),
                                    VynkButton(
                                      label: 'Discover Profiles',
                                      icon: Icons.style_rounded,
                                      width: 210,
                                      height: 48,
                                      onPressed: () =>
                                          context.go('/home/matches'),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        )
                      : GridView.builder(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                          itemCount: _likes.length,
                          gridDelegate:
                              const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 2,
                            childAspectRatio: 0.68,
                            crossAxisSpacing: 14,
                            mainAxisSpacing: 14,
                          ),
                          itemBuilder: (context, index) {
                            final item = _likes[index];
                            final m = item.match;
                            final score = m.compatibilityScore.toInt();
                            final photoUrl = VynkImages.userPhoto(
                              userId: m.matchUserId,
                              photoVersion: m.photoVersion,
                              fallbackSeed: m.name,
                            );

                            Widget card = VynkScaleTap(
                              semanticLabel:
                                  '${m.name}, ${m.mbti}, $score% compatibility',
                              onTap: () async {
                                final blocked = await context.push<bool>(
                                  '/home/match-detail',
                                  extra: m,
                                );
                                if (blocked == true && mounted) {
                                  _loadLikes(silent: true);
                                }
                              },
                              child: Container(
                                decoration: BoxDecoration(
                                  color: VynkColors.card,
                                  borderRadius: BorderRadius.circular(20),
                                  boxShadow: VynkColors.surfaceShadow(
                                    opacity: 0.24,
                                    blurRadius: 14,
                                    offset: const Offset(0, 6),
                                  ),
                                ),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(20),
                                  child: Stack(
                                    children: [
                                      Positioned.fill(
                                        child: CachedNetworkImage(
                                          imageUrl: photoUrl,
                                          fit: BoxFit.cover,
                                          placeholder: (ctx, url) =>
                                              const VynkSkeletonBox(
                                            height: double.infinity,
                                            borderRadius: 20,
                                          ),
                                          errorWidget: (ctx, url, err) =>
                                              Container(
                                            color: VynkColors.surfaceLight,
                                            child: const Icon(
                                              Icons.person_rounded,
                                              color: VynkColors.primary,
                                              size: 40,
                                            ),
                                          ),
                                        ),
                                      ),
                                      Positioned.fill(
                                        child: DecoratedBox(
                                          decoration: BoxDecoration(
                                            gradient: LinearGradient(
                                              begin: Alignment.topCenter,
                                              end: Alignment.bottomCenter,
                                              stops: const [0.42, 0.72, 1.0],
                                              colors: [
                                                Colors.transparent,
                                                Colors.black
                                                    .withValues(alpha: 0.32),
                                                Colors.black
                                                    .withValues(alpha: 0.88),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                      if (item.isMatch ||
                                          item.action == 'super')
                                        Positioned(
                                          top: 10,
                                          left: 10,
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 9,
                                              vertical: 4,
                                            ),
                                            decoration: BoxDecoration(
                                              color: item.isMatch
                                                  ? VynkColors.primary
                                                  : VynkColors.superLike,
                                              borderRadius:
                                                  BorderRadius.circular(10),
                                            ),
                                            child: Text(
                                              item.isMatch
                                                  ? 'Matched'
                                                  : 'Super Like',
                                              style: GoogleFonts.outfit(
                                                color: Colors.white,
                                                fontSize: 10.5,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          ),
                                        ),
                                      Positioned(
                                        bottom: 12,
                                        left: 12,
                                        right: 12,
                                        child: Row(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.end,
                                          children: [
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Text(
                                                    item.age != null
                                                        ? '${m.name}, ${item.age}'
                                                        : m.name,
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: GoogleFonts.outfit(
                                                      color: Colors.white,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                      fontSize: 15,
                                                    ),
                                                  ),
                                                  const SizedBox(height: 2),
                                                  Text(
                                                    m.mbti != '----'
                                                        ? '${m.mbti} · $score% match'
                                                        : '$score% match',
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: GoogleFonts.outfit(
                                                      color: Colors.white70,
                                                      fontSize: 11.5,
                                                      fontWeight:
                                                          FontWeight.w500,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            VynkScaleTap(
                                              semanticLabel: item.isMatch
                                                  ? 'Message ${m.name}'
                                                  : 'Like ${m.name} back',
                                              onTap: item.isMatch
                                                  ? () => _openChat(m)
                                                  : () => _likeBack(item),
                                              child: Container(
                                                width: 36,
                                                height: 36,
                                                decoration: BoxDecoration(
                                                  color: item.isMatch
                                                      ? Colors.white
                                                      : VynkColors.primary,
                                                  shape: BoxShape.circle,
                                                ),
                                                child: Icon(
                                                  item.isMatch
                                                      ? Icons
                                                          .chat_bubble_rounded
                                                      : Icons.favorite_rounded,
                                                  color: item.isMatch
                                                      ? VynkColors.primary
                                                      : Colors.white,
                                                  size: 17,
                                                ),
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

                            if (!reduce) {
                              card = card
                                  .animate()
                                  .fadeIn(
                                    delay:
                                        VynkMotion.staggerDelay(context, index),
                                    duration: VynkMotion.normal,
                                    curve: VynkMotion.easeOut,
                                  )
                                  .slideY(
                                      begin: 0.05,
                                      end: 0,
                                      curve: VynkMotion.easeOut);
                            }
                            return card;
                          },
                        ),
                ),
    );
  }
}
