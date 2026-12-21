import 'dart:async';
import 'dart:ui';

import 'package:audioplayers/audioplayers.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../models/api_models.dart';
import '../../motion.dart';
import '../../services/api_service.dart';
import '../../theme.dart';
import '../../utils/vynk_images.dart';
import '../../utils/vynk_time.dart';
import '../../widgets/anthem_card.dart';
import '../../widgets/mbti_spectrum_card.dart';
import '../../widgets/vynk_components.dart';
import '../../widgets/vynk_photo_gallery.dart';

class MatchDetailScreen extends StatefulWidget {
  final MatchItem match;

  const MatchDetailScreen({super.key, required this.match});

  @override
  State<MatchDetailScreen> createState() => _MatchDetailScreenState();
}

class _MatchDetailScreenState extends State<MatchDetailScreen> {
  final _api = ApiService();
  List<String> _dynamicIcebreakers = [];
  bool _loadingIcebreakers = true;
  bool _saved = false;
  int? _copiedIndex;
  Timer? _copyResetTimer;
  String? _myMbti;
  AudioPlayer? _voicePlayer;
  bool _playingVoiceBio = false;

  MatchItem get match => widget.match;

  @override
  void initState() {
    super.initState();
    _saved = widget.match.isSaved;
    _loadIcebreakers();
  }

  @override
  void dispose() {
    _copyResetTimer?.cancel();
    try {
      _voicePlayer?.dispose();
    } catch (_) {}
    super.dispose();
  }

  Future<void> _loadIcebreakers() async {
    _api.myProfile().then((me) {
      if (mounted && me.mbti != null) {
        setState(() => _myMbti = me.mbti);
      }
    }).catchError((_) {});
    try {
      final icebreakers = await _api.getIcebreakers(match.matchUserId);
      if (mounted) {
        setState(() {
          _dynamicIcebreakers = icebreakers;
          _loadingIcebreakers = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loadingIcebreakers = false);
    }
  }

  Future<void> _toggleVoiceBio() async {
    final vid = match.voiceBioId;
    if (vid == null) return;
    final p = _voicePlayer ??= AudioPlayer();
    if (_playingVoiceBio) {
      await p.pause();
      if (mounted) setState(() => _playingVoiceBio = false);
      return;
    }
    setState(() => _playingVoiceBio = true);
    p.onPlayerComplete.first.then((_) {
      if (mounted) setState(() => _playingVoiceBio = false);
    });
    await p.play(UrlSource(VynkImages.chatAudioUrl(vid)));
  }

  Future<void> _openComplimentSheet({
    required String targetType,
    required String targetLabel,
  }) async {
    final ctrl = TextEditingController();
    final comment = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
        child: Container(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          decoration: BoxDecoration(
            color: VynkColors.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Send Compliment to ${match.name}',
                style: GoogleFonts.outfit(
                  color: VynkColors.textPrimary,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'On: $targetLabel',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.outfit(
                  color: VynkColors.primaryLight,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: ctrl,
                autofocus: true,
                maxLines: 2,
                maxLength: 200,
                style: TextStyle(color: VynkColors.textPrimary),
                decoration: const InputDecoration(
                  hintText: 'Write a thoughtful opener...',
                ),
              ),
              const SizedBox(height: 12),
              VynkButton(
                label: 'Like & Send Compliment',
                icon: Icons.favorite_rounded,
                onPressed: () {
                  final text = ctrl.text.trim();
                  if (text.isNotEmpty) Navigator.pop(ctx, text);
                },
              ),
            ],
          ),
        ),
      ),
    );
    ctrl.dispose();
    if (comment == null || comment.isEmpty) return;
    try {
      await _api.sendCompliment(
        targetUserId: match.matchUserId,
        targetType: targetType,
        targetLabel: targetLabel,
        comment: comment,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Compliment sent to ${match.name}!')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    }
  }

  Future<void> _showReportDialog() async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => _ReportProfileDialog(
        matchName: match.name,
        onSubmit: (reason) => _api.reportUser(
          reportedUserId: match.matchUserId,
          reason: reason,
        ),
      ),
    );
  }

  Future<void> _showBlockDialog() async {
    final nav = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: [
            const Icon(Icons.block_rounded, color: VynkColors.nope, size: 22),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Block ${match.name}?',
                style: GoogleFonts.outfit(
                  color: VynkColors.textPrimary,
                  fontWeight: FontWeight.w800,
                  fontSize: 19,
                ),
              ),
            ),
          ],
        ),
        content: Text(
          'They will no longer appear in your Discover stack or be able to message you.',
          style: GoogleFonts.outfit(
            color: VynkColors.textSecondary,
            fontSize: 14,
            height: 1.4,
          ),
        ),
        actionsPadding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        actions: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              VynkHoldConfirmButton(
                label: 'Hold to Block User',
                holdingLabel: 'Keep holding to block...',
                confirmedLabel: 'User Blocked',
                onConfirmed: () async {
                  try {
                    await _api.blockUser(match.matchUserId);
                  } catch (_) {}
                  await Future<void>.delayed(VynkMotion.confirmPause);
                  if (ctx.mounted) Navigator.of(ctx).pop();
                  if (mounted) {
                    nav.pop(true);
                    messenger.clearSnackBars();
                    messenger.showSnackBar(
                      SnackBar(
                        content: Text(
                          '${match.name} has been blocked',
                          style: GoogleFonts.outfit(fontWeight: FontWeight.w600),
                        ),
                        duration: const Duration(seconds: 2),
                      ),
                    );
                  }
                },
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: Text(
                  'Cancel',
                  style: GoogleFonts.outfit(
                    color: VynkColors.textSecondary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  List<String> _icebreakers() {
    final firstInterest = match.sharedInterests.isNotEmpty
        ? match.sharedInterests.first
        : 'music';
    final secondInterest = match.sharedInterests.length > 1
        ? match.sharedInterests[1]
        : firstInterest;

    return [
      'You both like $firstInterest — what\'s your current favorite track or project?',
      'What aspect of being ${match.mbti} feels most accurate to who you are?',
      'Ideal weekend vibe: $firstInterest, $secondInterest, or coffee + city exploration?',
    ];
  }

  List<Map<String, String>> _profilePrompts() {
    final interests = match.sharedInterests;
    final topInterest =
        interests.isNotEmpty ? interests.first : 'new experiences';
    final second =
        interests.length > 1 ? interests[1] : 'deep conversations';

    return [
      {
        'prompt': '☀️ Ideal Sunday',
        'answer': 'A balanced mix of $topInterest, good food, and unrushed conversations.',
      },
      {
        'prompt': '🟢 Green Flag',
        'answer': 'People who actively listen and ask curious, authentic questions.',
      },
      {
        'prompt': '💫 Perfect First Date',
        'answer': 'Something playful around $second followed by coffee or tea in a cozy spot.',
      },
    ];
  }

  Map<String, double> _compatibilityBreakdown() {
    final personality = (match.compatibilityScore / 100 * 0.52 + 0.25)
        .clamp(0.0, 1.0);
    final interests =
        ((match.sharedInterests.length / 6) + 0.2).clamp(0.0, 1.0);
    final communication =
        ((match.reasons.length / 4) + 0.25).clamp(0.0, 1.0);
    final timing =
        ((match.compatibilityScore - 50) / 50).clamp(0.0, 1.0);

    return {
      'Personality Fit': personality,
      'Shared Interests': interests,
      'Communication Dynamic': communication,
      'Timing Match': timing,
    };
  }

  List<String> _dateIdeas() {
    final first = match.sharedInterests.isNotEmpty
        ? match.sharedInterests.first
        : 'coffee';
    final second = match.sharedInterests.length > 1
        ? match.sharedInterests[1]
        : 'books';

    return [
      '🌅 Sunset walk & $first quest',
      '🎲 $second mini-date & personality banter',
      '☕ Cozy local cafe chat discussing ${match.mbti} quirks',
    ];
  }

  void _copyStarter(BuildContext context, int index, String text) {
    Clipboard.setData(ClipboardData(text: text));
    HapticFeedback.lightImpact();
    _copyResetTimer?.cancel();
    setState(() => _copiedIndex = index);
    _copyResetTimer = Timer(const Duration(milliseconds: 1400), () {
      if (mounted) setState(() => _copiedIndex = null);
    });
  }

  Future<void> _toggleSaved() async {
    HapticFeedback.selectionClick();
    final next = !_saved;
    setState(() => _saved = next);
    try {
      if (next) {
        await _api.saveProfile(match.matchUserId);
      } else {
        await _api.unsaveProfile(match.matchUserId);
      }
    } catch (_) {}
    if (!mounted) return;
    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(
              _saved ? Icons.bookmark_rounded : Icons.bookmark_remove_outlined,
              color: _saved ? VynkColors.gold : VynkColors.textSecondary,
              size: 18,
            ),
            const SizedBox(width: 8),
            Text(
              _saved
                  ? '${match.name} saved to favorites'
                  : 'Removed ${match.name} from favorites',
              style: GoogleFonts.outfit(fontWeight: FontWeight.w600),
            ),
          ],
        ),
        duration: const Duration(milliseconds: 1600),
      ),
    );
  }

  void _openChat() {
    context.push(
      '/chat/${match.matchUserId}',
      extra: {
        'name': match.name,
        'mbti': match.mbti,
        if (match.photoVersion != null) 'photoVersion': match.photoVersion!,
        if (match.username != null) 'username': match.username!,
      },
    );
  }

  int _photoIndex = 0;

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    final icebreakers =
        _dynamicIcebreakers.isNotEmpty ? _dynamicIcebreakers : _icebreakers();
    final reduce = VynkMotion.reduceMotion(context);
    final photos = VynkImages.userPhotos(
      userId: match.matchUserId,
      photos: match.photos,
      photoVersion: match.photoVersion,
      fallbackSeed: match.name,
    );

    return Scaffold(
      backgroundColor: VynkColors.background,
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: 380,
            pinned: true,
            backgroundColor: VynkColors.background,
            leadingWidth: 64,
            leading: Padding(
              padding: const EdgeInsets.only(left: 12),
              child: VynkBackButton(
                overMedia: true,
                onPressed: () => context.pop(),
              ),
            ),
            flexibleSpace: FlexibleSpaceBar(
              background: Stack(
                fit: StackFit.expand,
                children: [
                  PageView.builder(
                    itemCount: photos.length,
                    onPageChanged: (i) => setState(() => _photoIndex = i),
                    itemBuilder: (_, i) {
                      Widget photo = TweenAnimationBuilder<double>(
                        tween: Tween<double>(
                          begin: match.shouldBlurPhoto ? 16.0 : 0.0,
                          end: match.shouldBlurPhoto ? 16.0 : 0.0,
                        ),
                        duration: VynkMotion.resolve(context, VynkMotion.level3),
                        curve: VynkMotion.easeOut,
                        builder: (_, sigma, child) => ImageFiltered(
                          imageFilter:
                              ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
                          child: child,
                        ),
                        child: CachedNetworkImage(
                          imageUrl: photos[i],
                          fit: BoxFit.cover,
                          placeholder: (ctx, url) => Container(
                            color: VynkColors.surfaceLight,
                          ),
                          errorWidget: (ctx, url, err) => Container(
                            decoration: BoxDecoration(
                              gradient: VynkColors.cardGradient,
                            ),
                            child: const Icon(
                              Icons.person_rounded,
                              color: VynkColors.primary,
                              size: 64,
                            ),
                          ),
                        ),
                      );
                      if (i == 0) {
                        photo = Hero(
                          tag: VynkHeroTags.profilePhoto(match.matchUserId),
                          child: photo,
                        );
                      }
                      return GestureDetector(
                        onTap: match.shouldBlurPhoto
                            ? null
                            : () => VynkPhotoGalleryScreen.open(
                                  context,
                                  urls: photos,
                                  captions: match.photos
                                      .map((pid) => match.photoCaptions[pid] ?? '')
                                      .toList(),
                                  initialIndex: i,
                                  title: match.name,
                                ),
                        child: photo,
                      );
                    },
                  ),
                  if (!match.shouldBlurPhoto)
                    Positioned(
                      right: 16,
                      bottom: 58,
                      child: VynkScaleTap(
                        onTap: () {
                          final pid = _photoIndex < match.photos.length
                              ? match.photos[_photoIndex]
                              : '';
                          final cap = match.photoCaptions[pid] ?? '';
                          _openComplimentSheet(
                            targetType: 'photo',
                            targetLabel:
                                cap.isNotEmpty ? cap : 'Photo ${_photoIndex + 1}',
                          );
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.6),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: Colors.white24),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.favorite_rounded,
                                color: VynkColors.primaryLight,
                                size: 16,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                'Compliment photo',
                                style: GoogleFonts.outfit(
                                  color: Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  IgnorePointer(
                    child: Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          stops: const [0.3, 0.7, 1.0],
                          colors: [
                            Colors.transparent,
                            Colors.black.withValues(alpha: 0.35),
                            VynkColors.background.withValues(alpha: 0.96),
                          ],
                        ),
                      ),
                    ),
                  ),
                  if (photos.length > 1)
                    Positioned(
                      top: MediaQuery.paddingOf(context).top + 10,
                      left: 68,
                      right: 20,
                      child: Row(
                        children: List.generate(photos.length, (i) {
                          return Expanded(
                            child: Container(
                              height: 3.5,
                              margin: EdgeInsets.only(
                                right: i == photos.length - 1 ? 0 : 4,
                              ),
                              decoration: BoxDecoration(
                                color: i == _photoIndex
                                    ? Colors.white
                                    : Colors.white.withValues(alpha: 0.35),
                                borderRadius: BorderRadius.circular(2),
                              ),
                            ),
                          );
                        }),
                      ),
                    ),
                  Positioned(
                    left: 20,
                    right: 20,
                    bottom: 20,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                match.name,
                                style: GoogleFonts.outfit(
                                  fontSize: 32,
                                  fontWeight: FontWeight.w900,
                                  color: Colors.white,
                                ),
                              ),
                              if (match.username != null &&
                                  match.username!.isNotEmpty) ...[
                                const SizedBox(height: 2),
                                Text(
                                  '@${match.username}',
                                  style: GoogleFonts.outfit(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: VynkColors.primaryLight,
                                  ),
                                ),
                              ],
                              const SizedBox(height: 6),
                              Row(
                                children: [
                                  VynkPersonalityBadge(
                                    mbti: match.mbti,
                                    fontSize: 12,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      '${match.sharedInterests.length} shared interests',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: GoogleFonts.outfit(
                                        color: Colors.white.withValues(alpha: 0.8),
                                        fontSize: 13,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        VynkCompatibilityBadge(
                          score: match.compatibilityScore.toInt(),
                          size: 38,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                // Action buttons row
                Row(
                  children: [
                    Expanded(
                      child: VynkButton(
                        label: 'Send Message',
                        icon: Icons.chat_bubble_rounded,
                        onPressed: _openChat,
                        variant: VynkButtonVariant.primary,
                        height: 52,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Semantics(
                      button: true,
                      toggled: _saved,
                      label: _saved ? 'Saved to favorites' : 'Save to favorites',
                      child: VynkScaleTap(
                        onTap: _toggleSaved,
                        child: AnimatedContainer(
                          duration: VynkMotion.resolve(context, VynkMotion.fast),
                          width: 52,
                          height: 52,
                          decoration: BoxDecoration(
                            color: _saved
                                ? VynkColors.gold.withValues(alpha: 0.16)
                                : VynkColors.surfaceLight,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(
                              color: VynkColors.gold
                                  .withValues(alpha: _saved ? 0.75 : 0.4),
                              width: _saved ? 1.5 : 1.0,
                            ),
                          ),
                          child: Center(
                            child: VynkMorphIcon(
                              icon: _saved
                                  ? Icons.bookmark_rounded
                                  : Icons.bookmark_border_rounded,
                              color: VynkColors.gold,
                              size: 22,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    PopupMenuButton<String>(
                      tooltip: 'More profile options',
                      child: Container(
                        width: 52,
                        height: 52,
                        decoration: BoxDecoration(
                          color: VynkColors.surfaceLight,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.08),
                          ),
                        ),
                        child: Icon(
                          Icons.more_horiz_rounded,
                          color: VynkColors.textSecondary,
                        ),
                      ),
                      onSelected: (value) {
                        if (value == 'report') {
                          _showReportDialog();
                        } else if (value == 'block') {
                          _showBlockDialog();
                        }
                      },
                      itemBuilder: (_) => [
                        PopupMenuItem(
                          value: 'report',
                          child: Row(
                            children: [
                              const Icon(Icons.flag_outlined,
                                  color: VynkColors.nope, size: 18),
                              const SizedBox(width: 10),
                              Text('Report',
                                  style: GoogleFonts.outfit(
                                      color: VynkColors.textPrimary)),
                            ],
                          ),
                        ),
                        PopupMenuItem(
                          value: 'block',
                          child: Row(
                            children: [
                              const Icon(Icons.block_flipped,
                                  color: VynkColors.nope, size: 18),
                              const SizedBox(width: 10),
                              Text('Block',
                                  style:
                                      GoogleFonts.outfit(color: VynkColors.nope)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                if (match.shouldBlurPhoto ||
                    match.isVerified ||
                    match.isOnline ||
                    match.lastActiveAt != null ||
                    (match.moodTag ?? '').isNotEmpty ||
                    (match.locationTag ?? '').isNotEmpty ||
                    (match.anthem ?? '').isNotEmpty ||
                    match.prompts.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      if (match.isVerified)
                        const _MetaPill(
                          icon: Icons.verified_rounded,
                          color: VynkColors.success,
                          text: 'Verified',
                        ),
                      if (match.isOnline || match.lastActiveAt != null)
                        _MetaPill(
                          icon: Icons.circle,
                          color: match.isOnline
                              ? VynkColors.success
                              : VynkColors.textMuted,
                          text: VynkTime.formatPresence(
                            isOnline: match.isOnline,
                            lastActiveAt: match.lastActiveAt,
                          ),
                        ),
                      if ((match.moodTag ?? '').isNotEmpty)
                        _MetaPill(
                          icon: Icons.bolt_rounded,
                          color: VynkColors.primaryLight,
                          text: match.moodTag!,
                        ),
                      if ((match.locationTag ?? '').isNotEmpty ||
                          match.distanceKm != null)
                        _MetaPill(
                          icon: Icons.location_on_outlined,
                          color: VynkColors.accentLight,
                          text: [
                            if ((match.locationTag ?? '').trim().isNotEmpty)
                              match.locationTag!.trim(),
                            if (match.distanceKm != null)
                              match.distanceKm! < 1
                                  ? '<1 km away'
                                  : '${match.distanceKm!.round()} km away',
                          ].join(' · '),
                        ),
                      if ((match.anthem ?? '').isNotEmpty)
                        _MetaPill(
                          icon: Icons.music_note_rounded,
                          color: VynkColors.gold,
                          text: match.anthem!,
                        ),
                      if (match.shouldBlurPhoto)
                        _MetaPill(
                          icon: Icons.visibility_off_outlined,
                          color: VynkColors.textSecondary,
                          text:
                              'Blind Vibe (${3 - match.messageCount} msgs to unblur)',
                        ),
                      if ((match.intent ?? '').isNotEmpty)
                        _MetaPill(
                          icon: Icons.favorite_border_rounded,
                          color: VynkColors.primary,
                          text: match.intent!,
                        ),
                      if ((match.work ?? '').isNotEmpty)
                        _MetaPill(
                          icon: Icons.work_outline_rounded,
                          color: VynkColors.textSecondary,
                          text: match.work!,
                        ),
                      if ((match.hometown ?? '').isNotEmpty)
                        _MetaPill(
                          icon: Icons.home_outlined,
                          color: VynkColors.textSecondary,
                          text: match.hometown!,
                        ),
                      if (match.heightCm != null)
                        _MetaPill(
                          icon: Icons.height_rounded,
                          color: VynkColors.textSecondary,
                          text: '${match.heightCm} cm',
                        ),
                    ],
                  ),
                ],
                if ((match.anthem ?? '').trim().isNotEmpty) ...[
                  const SizedBox(height: 16),
                  AnthemPreviewCard(anthem: match.anthem!.trim()),
                ],
                if (match.voiceBioId != null) ...[
                  const SizedBox(height: 16),
                  VynkGlassCard(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    borderRadius: 18,
                    child: Row(
                      children: [
                        IconButton(
                          tooltip: _playingVoiceBio
                              ? 'Pause voice intro'
                              : 'Play voice intro',
                          onPressed: _toggleVoiceBio,
                          icon: Icon(
                            _playingVoiceBio
                                ? Icons.pause_circle_rounded
                                : Icons.play_circle_rounded,
                            color: VynkColors.primary,
                            size: 34,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                "${match.name}'s Voice Intro",
                                style: GoogleFonts.outfit(
                                  color: VynkColors.textPrimary,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 14,
                                ),
                              ),
                              Text(
                                _playingVoiceBio
                                    ? 'Playing audio prompt...'
                                    : 'Tap play to hear their vibe',
                                style: GoogleFonts.outfit(
                                  color: VynkColors.textMuted,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                if (match.prompts.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  ...match.prompts.map(
                    (p) => Container(
                      width: double.infinity,
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: VynkColors.surface,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: VynkColors.borderSubtle,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  p['question'] ?? '',
                                  style: GoogleFonts.outfit(
                                    color: VynkColors.primaryLight,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              IconButton(
                                tooltip: 'Compliment this prompt',
                                constraints: const BoxConstraints(
                                  minWidth: 32,
                                  minHeight: 32,
                                ),
                                padding: EdgeInsets.zero,
                                onPressed: () => _openComplimentSheet(
                                  targetType: 'prompt',
                                  targetLabel: p['question'] ?? 'Prompt',
                                ),
                                icon: const Icon(
                                  Icons.favorite_border_rounded,
                                  color: VynkColors.primary,
                                  size: 18,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            p['answer'] ?? '',
                            style: GoogleFonts.outfit(
                              color: VynkColors.textPrimary,
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              height: 1.35,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 24),
                MbtiSpectrumComparisonCard(
                  myMbti: _myMbti ?? 'ENFP',
                  theirMbti: match.mbti,
                  theirName: match.name,
                ),
                const SizedBox(height: 24),

                // Why you click
                _sectionTitle('Why You Two Click'),
                const SizedBox(height: 8),
                Text(
                  match.explanation,
                  style: GoogleFonts.outfit(
                    color: VynkColors.textSecondary,
                    height: 1.5,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 14),
                ...match.reasons.map(
                  (reason) => Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: VynkColors.surface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.06),
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ShaderMask(
                          shaderCallback: (bounds) =>
                              VynkColors.heroGradient.createShader(bounds),
                          child: const Text(
                            '•',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            reason,
                            style: GoogleFonts.outfit(
                              color: VynkColors.textSecondary,
                              fontSize: 13,
                              height: 1.35,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 24),

                // Compatibility breakdown
                _sectionTitle('Compatibility Breakdown'),
                const SizedBox(height: 14),
                ..._compatibilityBreakdown().entries.map(
                  (entry) => Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              entry.key,
                              style: GoogleFonts.outfit(
                                fontWeight: FontWeight.w600,
                                color: VynkColors.textPrimary,
                                fontSize: 14,
                              ),
                            ),
                            ShaderMask(
                              shaderCallback: (bounds) =>
                                  VynkColors.heroGradient.createShader(bounds),
                              child: Text(
                                '${(entry.value * 100).toStringAsFixed(0)}%',
                                style: GoogleFonts.outfit(
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white,
                                  fontSize: 14,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(99),
                          child: TweenAnimationBuilder<double>(
                            tween: Tween(
                              begin: reduce ? entry.value : 0,
                              end: entry.value,
                            ),
                            duration: VynkMotion.resolve(
                              context,
                              const Duration(milliseconds: 650),
                            ),
                            curve: VynkMotion.easeOut,
                            builder: (context, value, _) {
                              return LinearProgressIndicator(
                                value: value,
                                minHeight: 6,
                                backgroundColor: VynkColors.surfaceLight,
                                valueColor: const AlwaysStoppedAnimation(
                                  VynkColors.primary,
                                ),
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 24),

                // Conversation Starters
                Row(
                  children: [
                    Expanded(child: _sectionTitle('Contextual Icebreakers')),
                    if (!_loadingIcebreakers)
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: VynkColors.accent.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          'Tap to copy',
                          style: GoogleFonts.outfit(
                            color: VynkColors.accentLight,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                AnimatedSwitcher(
                  duration: VynkMotion.resolve(context, VynkMotion.normal),
                  child: _loadingIcebreakers
                      ? Column(
                          key: const ValueKey('icebreaker_skeleton'),
                          children: List.generate(
                            3,
                            (_) => Container(
                              margin: const EdgeInsets.only(bottom: 10),
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: VynkColors.surface,
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: const VynkSkeletonBox(
                                width: double.infinity,
                                height: 34,
                                borderRadius: 10,
                              ),
                            ),
                          ),
                        )
                      : Column(
                          key: const ValueKey('icebreaker_list'),
                          children: icebreakers.asMap().entries.map((entry) {
                            final idx = entry.key;
                            final starter = entry.value;
                            final isCopied = _copiedIndex == idx;

                            return VynkScaleTap(
                              onTap: () => _copyStarter(context, idx, starter),
                              semanticLabel: 'Copy icebreaker: $starter',
                              child: AnimatedContainer(
                                duration: VynkMotion.resolve(
                                    context, VynkMotion.fast),
                                margin: const EdgeInsets.only(bottom: 10),
                                padding: const EdgeInsets.fromLTRB(
                                    14, 10, 10, 10),
                                decoration: BoxDecoration(
                                  color: isCopied
                                      ? VynkColors.success.withValues(alpha: 0.10)
                                      : VynkColors.surface,
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(
                                    color: isCopied
                                        ? VynkColors.success
                                            .withValues(alpha: 0.45)
                                        : VynkColors.accent
                                            .withValues(alpha: 0.18),
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    const Icon(
                                      Icons.auto_awesome_rounded,
                                      color: VynkColors.accentLight,
                                      size: 18,
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Text(
                                        starter,
                                        style: GoogleFonts.outfit(
                                          color: VynkColors.textSecondary,
                                          fontSize: 13,
                                          height: 1.35,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Container(
                                      width: 40,
                                      height: 40,
                                      decoration: BoxDecoration(
                                        color: isCopied
                                            ? VynkColors.success
                                                .withValues(alpha: 0.18)
                                            : VynkColors.surfaceLight,
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: Center(
                                        child: VynkMorphIcon(
                                          icon: isCopied
                                              ? Icons.check_rounded
                                              : Icons.copy_rounded,
                                          size: 17,
                                          color: isCopied
                                              ? VynkColors.success
                                              : VynkColors.textPrimary,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                ),
                const SizedBox(height: 24),

                // Profile Prompts
                _sectionTitle('Profile Prompts'),
                const SizedBox(height: 10),
                ..._profilePrompts().map(
                  (entry) => Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: VynkColors.surface,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.06),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          entry['prompt']!,
                          style: GoogleFonts.outfit(
                            fontSize: 13,
                            color: VynkColors.primary,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          entry['answer']!,
                          style: GoogleFonts.outfit(
                            color: VynkColors.textSecondary,
                            fontSize: 14,
                            height: 1.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 24),

                // Date ideas
                _sectionTitle('Date Ideas & Vibes'),
                const SizedBox(height: 10),
                ..._dateIdeas().map(
                  (idea) => Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          VynkColors.primary.withValues(alpha: 0.08),
                          VynkColors.accent.withValues(alpha: 0.05),
                        ],
                      ),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: VynkColors.primary.withValues(alpha: 0.15),
                      ),
                    ),
                    child: Text(
                      idea,
                      style: GoogleFonts.outfit(
                        color: VynkColors.textSecondary,
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 24),

                // Shared interests
                _sectionTitle('Shared Interests'),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: match.sharedInterests.map((i) {
                    return Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: VynkColors.primary.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: VynkColors.primary.withValues(alpha: 0.25),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.local_fire_department_rounded,
                            size: 14,
                            color: VynkColors.primary,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            i,
                            style: GoogleFonts.outfit(
                              color: VynkColors.textPrimary,
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 36),
              ]),
            ),
          ),
        ],
      ),
      bottomNavigationBar: Container(
        padding: const EdgeInsets.fromLTRB(24, 10, 24, 14),
        decoration: BoxDecoration(
          color: VynkColors.surface.withValues(alpha: 0.96),
          border: Border(
            top: BorderSide(
              color: Colors.white.withValues(alpha: 0.1),
              width: 1,
            ),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.45),
              blurRadius: 18,
              offset: const Offset(0, -4),
            ),
          ],
        ),
        child: SafeArea(
          top: false,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              _DetailActionBtn(
                icon: Icons.close_rounded,
                color: const Color(0xFFFF3B5C),
                borderColor: const Color(0xFFFF3B5C),
                size: 54,
                iconSize: 28,
                tooltip: 'Pass',
                onTap: () {
                  HapticFeedback.lightImpact();
                  context.pop();
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Passed on ${match.name}'),
                      duration: const Duration(milliseconds: 1400),
                    ),
                  );
                },
              ),
              _DetailActionBtn(
                icon: Icons.star_rounded,
                color: const Color(0xFF38BDF8),
                gradientColors: const [Color(0xFF38BDF8), Color(0xFF6366F1)],
                size: 50,
                iconSize: 26,
                gradient: true,
                tooltip: 'Super Like',
                onTap: () {
                  HapticFeedback.mediumImpact();
                  context.pop();
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Super Liked ${match.name}!'),
                      duration: const Duration(milliseconds: 1400),
                    ),
                  );
                },
              ),
              _DetailActionBtn(
                icon: Icons.favorite_rounded,
                color: const Color(0xFFFF4D67),
                gradientColors: const [Color(0xFFFF4D67), Color(0xFF8B5CF6)],
                size: 60,
                iconSize: 32,
                gradient: true,
                tooltip: 'Like',
                onTap: () {
                  HapticFeedback.mediumImpact();
                  context.pop();
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Liked ${match.name}!'),
                      duration: const Duration(milliseconds: 1400),
                    ),
                  );
                },
              ),
              _DetailActionBtn(
                icon: Icons.chat_bubble_rounded,
                color: VynkColors.accentLight,
                borderColor: VynkColors.accentLight.withValues(alpha: 0.7),
                size: 50,
                iconSize: 24,
                tooltip: 'Send Message',
                onTap: _openChat,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _sectionTitle(String text) {
    return Text(
      text,
      style: GoogleFonts.outfit(
        fontSize: 19,
        fontWeight: FontWeight.w800,
        color: VynkColors.textPrimary,
      ),
    );
  }
}

class _ReportProfileDialog extends StatefulWidget {
  final String matchName;
  final Future<String> Function(String reason) onSubmit;

  const _ReportProfileDialog({
    required this.matchName,
    required this.onSubmit,
  });

  @override
  State<_ReportProfileDialog> createState() => _ReportProfileDialogState();
}

class _ReportProfileDialogState extends State<_ReportProfileDialog> {
  final _controller = TextEditingController();
  bool _submitting = false;
  bool _submitted = false;
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final reason = _controller.text.trim();
    if (reason.isEmpty) {
      setState(() => _error = 'Please describe the issue before submitting.');
      return;
    }

    setState(() {
      _submitting = true;
      _error = null;
    });

    try {
      await widget.onSubmit(reason);
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _submitted = true;
      });
      await Future<void>.delayed(VynkMotion.confirmPause);
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = e.toString().replaceAll('Exception: ', '');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(
        'Report ${widget.matchName}',
        style: GoogleFonts.outfit(
          color: VynkColors.textPrimary,
          fontWeight: FontWeight.w700,
        ),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: _controller,
            style: TextStyle(color: VynkColors.textPrimary),
            maxLines: 3,
            decoration: const InputDecoration(hintText: 'Describe the issue...'),
          ),
          if (_error != null) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                const Icon(Icons.info_outline_rounded,
                    color: VynkColors.nope, size: 16),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    _error!,
                    style: GoogleFonts.outfit(
                      color: VynkColors.nope,
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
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
                onPressed: _submitting ? null : () => Navigator.of(context).pop(),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: VynkButton(
                label: 'Submit',
                successLabel: 'Reported',
                loading: _submitting,
                success: _submitted,
                height: 48,
                onPressed: _submit,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _DetailActionBtn extends StatelessWidget {
  final IconData icon;
  final Color color;
  final double size;
  final double iconSize;
  final VoidCallback onTap;
  final bool gradient;
  final Color? borderColor;
  final List<Color>? gradientColors;
  final String tooltip;

  const _DetailActionBtn({
    required this.icon,
    required this.color,
    this.size = 52,
    this.iconSize = 26,
    required this.onTap,
    this.gradient = false,
    this.borderColor,
    this.gradientColors,
    required this.tooltip,
  });

  @override
  Widget build(BuildContext context) {
    final effectiveBorder = borderColor ??
        (gradient ? Colors.transparent : color.withValues(alpha: 0.6));
    final effectiveGradient = gradient
        ? LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: gradientColors ?? [color, color.withValues(alpha: 0.8)],
          )
        : null;

    return Semantics(
      button: true,
      label: tooltip,
      child: Tooltip(
        message: tooltip,
        child: VynkScaleTap(
          onTap: onTap,
          pressedScale: 0.91,
          enableHaptic: false,
          child: Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: gradient ? null : const Color(0xFF1E1D2E),
              gradient: effectiveGradient,
              border: Border.all(
                color: effectiveBorder,
                width: gradient ? 0 : 2,
              ),
              boxShadow: [
                BoxShadow(
                  color: color.withValues(alpha: gradient ? 0.42 : 0.22),
                  blurRadius: gradient ? 16 : 12,
                  spreadRadius: gradient ? 1 : 0,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Center(
              child: Icon(
                icon,
                color: gradient ? Colors.white : color,
                size: iconSize,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _MetaPill extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String text;

  const _MetaPill({
    required this.icon,
    required this.color,
    required this.text,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
      decoration: BoxDecoration(
        color: VynkColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: color, size: 13),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.outfit(
                color: VynkColors.textPrimary,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
