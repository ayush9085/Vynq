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
import '../../theme.dart';
import '../../utils/vynk_images.dart';
import '../../widgets/vynk_components.dart';

class MatchesScreen extends StatefulWidget {
  const MatchesScreen({super.key});

  @override
  State<MatchesScreen> createState() => _MatchesScreenState();
}

class _MatchesScreenState extends State<MatchesScreen>
    with SingleTickerProviderStateMixin {
  final _api = ApiService();
  final List<MatchItem> _allMatches = [];
  final List<MatchItem> _deck = [];
  final List<_SwipeRecord> _history = [];
  Timer? _boostTimer;

  // Isolated drag & release animation state so 60fps gestures never rebuild the Scaffold.
  final ValueNotifier<Offset> _dragOffset = ValueNotifier<Offset>(Offset.zero);
  late final AnimationController _cardAnimController;
  Animation<Offset>? _cardOffsetAnim;
  bool _isAnimatingCard = false;
  bool _crossedThreshold = false;
  String? _pendingAction;

  bool _loading = true;
  String? _error;
  String _filter = 'All';
  bool _boosting = false;
  int _boostSeconds = 0;

  int _liked = 0;
  int _passed = 0;
  int _superLiked = 0;

  // Name / @username search state
  bool _searchOpen = false;
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocus = FocusNode();
  Timer? _searchDebounce;
  Timer? _actionToastTimer;
  ({String text, IconData icon, Color color})? _actionToast;
  String _searchQuery = '';
  bool _searchLoading = false;
  String? _searchError;
  List<MatchItem> _searchResults = [];

  @override
  void initState() {
    super.initState();
    _cardAnimController = AnimationController(
      vsync: this,
      duration: VynkMotion.normal,
    )..addListener(_onCardAnimTick)
     ..addStatusListener(_onCardAnimStatus);
    _loadMatches();
  }

  @override
  void dispose() {
    _boostTimer?.cancel();
    _searchDebounce?.cancel();
    _actionToastTimer?.cancel();
    _searchController.dispose();
    _searchFocus.dispose();
    _cardAnimController.dispose();
    _dragOffset.dispose();
    super.dispose();
  }

  void _toggleSearch() {
    HapticFeedback.selectionClick();
    setState(() {
      _searchOpen = !_searchOpen;
      if (!_searchOpen) {
        _searchDebounce?.cancel();
        _searchController.clear();
        _searchQuery = '';
        _searchResults = [];
        _searchError = null;
        _searchLoading = false;
        _searchFocus.unfocus();
      } else {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _searchFocus.requestFocus();
        });
      }
    });
  }

  void _onSearchChanged(String raw) {
    _searchDebounce?.cancel();
    final trimmed = raw.trim();
    setState(() {
      _searchQuery = raw;
      if (trimmed.isEmpty) {
        _searchResults = [];
        _searchLoading = false;
        _searchError = null;
      } else {
        _searchLoading = true;
        _searchError = null;
      }
    });
    if (trimmed.isEmpty) return;

    _searchDebounce = Timer(const Duration(milliseconds: 300), () async {
      try {
        final results = await _api.searchUsers(trimmed);
        if (!mounted || _searchController.text.trim() != trimmed) return;
        setState(() {
          _searchResults = results;
          _searchLoading = false;
          _searchError = null;
        });
      } catch (e) {
        if (!mounted) return;
        setState(() {
          _searchLoading = false;
          _searchError = e.toString().replaceAll('Exception: ', '');
        });
      }
    });
  }

  void _onCardAnimTick() {
    final anim = _cardOffsetAnim;
    if (anim != null) {
      _dragOffset.value = anim.value;
    }
  }

  void _onCardAnimStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed) {
      final action = _pendingAction;
      _pendingAction = null;
      _isAnimatingCard = false;
      _crossedThreshold = false;
      if (action != null) {
        _commitTopSwipe(action);
      } else {
        _dragOffset.value = Offset.zero;
      }
    }
  }

  Future<void> _loadMatches() async {
    final token = await _api.token();
    if (token == null || token.isEmpty) {
      if (mounted) {
        context.go('/auth/login');
      }
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final matches = await _api.findMatches();
      _allMatches
        ..clear()
        ..addAll(matches);
      _applyFilter();
    } catch (e) {
      final errStr = e.toString();
      if (errStr.contains('Session expired') ||
          errStr.contains('Unauthorized') ||
          errStr.contains('401')) {
        if (mounted) {
          context.go('/auth/login');
          return;
        }
      }
      setState(() => _error = errStr);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _applyFilter() {
    const groups = {
      'Analysts': ['INTJ', 'INTP', 'ENTJ', 'ENTP'],
      'Diplomats': ['INFJ', 'INFP', 'ENFJ', 'ENFP'],
      'Sentinels': ['ISTJ', 'ISFJ', 'ESTJ', 'ESFJ'],
      'Explorers': ['ISTP', 'ISFP', 'ESTP', 'ESFP'],
    };
    final filtered = _allMatches.where((m) {
      if (_filter == 'All') return true;
      if (_filter == 'Top Picks') return m.compatibilityScore >= 80;
      if (_filter == 'Active Now') return m.isOnline;
      if (_filter == 'Elite 90+') return m.compatibilityScore >= 90;
      if (_filter == 'Long-term' || _filter == 'New friends') {
        return (m.intent ?? '').toLowerCase() == _filter.toLowerCase();
      }
      if (groups.containsKey(_filter)) {
        return groups[_filter]!.contains(m.mbti.toUpperCase());
      }
      return true;
    }).toList();

    _cardAnimController.stop();
    _isAnimatingCard = false;
    _pendingAction = null;
    _dragOffset.value = Offset.zero;

    setState(() {
      _deck
        ..clear()
        ..addAll(filtered);
    });
  }

  void _triggerSwipe(String action) {
    if (_deck.isEmpty || _isAnimatingCard) return;

    if (VynkMotion.reduceMotion(context)) {
      _commitTopSwipe(action);
      return;
    }

    final width = MediaQuery.sizeOf(context).width;
    final targetOffset = switch (action) {
      'like' => Offset(width * 1.25, 42),
      'pass' => Offset(-width * 1.25, 42),
      'super' => Offset(_dragOffset.value.dx * 0.4, -MediaQuery.sizeOf(context).height * 0.9),
      _ => Offset.zero,
    };

    _pendingAction = action;
    _isAnimatingCard = true;
    _cardOffsetAnim = Tween<Offset>(
      begin: _dragOffset.value,
      end: targetOffset,
    ).animate(CurvedAnimation(
      parent: _cardAnimController,
      curve: VynkMotion.easeIn,
    ));
    _cardAnimController.duration = const Duration(milliseconds: 210);
    _cardAnimController.forward(from: 0);
  }

  void _springBack() {
    if (VynkMotion.reduceMotion(context)) {
      _dragOffset.value = Offset.zero;
      _crossedThreshold = false;
      return;
    }
    _pendingAction = null;
    _isAnimatingCard = true;
    _cardOffsetAnim = Tween<Offset>(
      begin: _dragOffset.value,
      end: Offset.zero,
    ).animate(CurvedAnimation(
      parent: _cardAnimController,
      curve: VynkMotion.settle,
    ));
    _cardAnimController.duration = VynkMotion.normal;
    _cardAnimController.forward(from: 0);
  }

  void _commitTopSwipe(String action) {
    if (_deck.isEmpty) return;
    final current = _deck.removeAt(0);
    _history.add(_SwipeRecord(match: current, action: action));

    if (action == 'like') {
      _liked++;
      HapticFeedback.mediumImpact();
    } else if (action == 'pass') {
      _passed++;
      HapticFeedback.lightImpact();
    } else if (action == 'super') {
      _superLiked++;
      HapticFeedback.heavyImpact();
    }

    _dragOffset.value = Offset.zero;
    setState(() {});

    // Persist swipe & check if it created a mutual match.
    var dialogShown = false;
    final highCompatMatch =
        (action == 'like' || action == 'super') && current.compatibilityScore >= 84;

    if (highCompatMatch) {
      dialogShown = true;
      _dismissActionToast();
      _showItsAMatchDialog(current, action == 'super');
    } else {
      _showActionSnack(current, action);
    }

    _api.recordSwipe(targetUserId: current.matchUserId, action: action).then((mutualMatch) {
      if (mutualMatch && !dialogShown && mounted) {
        _dismissActionToast();
        _showItsAMatchDialog(current, action == 'super');
      }
    }).catchError((_) {});
  }

  void _dismissActionToast() {
    _actionToastTimer?.cancel();
    _actionToastTimer = null;
    if (_actionToast != null && mounted) {
      setState(() => _actionToast = null);
    }
  }

  void _rewind() {
    if (_history.isEmpty || _isAnimatingCard) return;
    HapticFeedback.selectionClick();
    final last = _history.removeLast();
    _deck.insert(0, last.match);

    if (last.action == 'like' && _liked > 0) _liked--;
    if (last.action == 'pass' && _passed > 0) _passed--;
    if (last.action == 'super' && _superLiked > 0) _superLiked--;

    _dragOffset.value = Offset.zero;
    setState(() {});
    unawaited(_api.undoSwipe(last.match.matchUserId));
  }

  void _toggleBoost() {
    HapticFeedback.lightImpact();
    if (_boosting) {
      _boostTimer?.cancel();
      setState(() {
        _boosting = false;
        _boostSeconds = 0;
      });
      return;
    }

    setState(() {
      _boosting = true;
      _boostSeconds = 30 * 60;
    });
    unawaited(_api.activateBoost().catchError((_) => null));

    _boostTimer?.cancel();
    _boostTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_boostSeconds <= 1) {
        timer.cancel();
        setState(() {
          _boosting = false;
          _boostSeconds = 0;
        });
        return;
      }
      setState(() => _boostSeconds--);
    });
  }

  String _boostText() {
    if (!_boosting) return 'Boost';
    final min = (_boostSeconds ~/ 60).toString().padLeft(2, '0');
    final sec = (_boostSeconds % 60).toString().padLeft(2, '0');
    return '$min:$sec';
  }

  void _showActionSnack(MatchItem match, String action) {
    final (text, icon, color) = switch (action) {
      'like' => ('Liked ${match.name}', Icons.favorite_rounded, VynkColors.like),
      'super' => (
          'Super liked ${match.name}',
          Icons.star_rounded,
          VynkColors.superLike,
        ),
      _ => ('Passed ${match.name}', Icons.close_rounded, VynkColors.pass),
    };

    _actionToastTimer?.cancel();
    setState(() {
      _actionToast = (text: text, icon: icon, color: color);
    });
    _actionToastTimer = Timer(const Duration(milliseconds: 1600), () {
      _dismissActionToast();
    });
  }

  Future<void> _showItsAMatchDialog(MatchItem match, bool isSuperLike) async {
    final reduce = VynkMotion.reduceMotion(context);
    await showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Match notification',
      barrierColor: Colors.black.withValues(alpha: 0.72),
      transitionDuration: VynkMotion.resolve(context, VynkMotion.slow),
      pageBuilder: (ctx, animation, secondaryAnimation) {
        return Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Material(
              color: Colors.transparent,
              child: VynkGlassCard(
                enableBlur: true,
                padding: const EdgeInsets.all(28),
                borderRadius: 28,
                borderColor: VynkColors.primary.withValues(alpha: 0.4),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Avatar pairing fan-out
                    SizedBox(
                      height: 88,
                      width: 148,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          Transform.translate(
                            offset: const Offset(-26, 0),
                            child: Transform.rotate(
                              angle: -0.08,
                              child: Container(
                                padding: const EdgeInsets.all(3),
                                decoration: const BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: VynkColors.heroGradient,
                                ),
                                child: CircleAvatar(
                                  radius: 34,
                                  backgroundColor: VynkColors.surfaceLight,
                                  backgroundImage: CachedNetworkImageProvider(
                                    VynkImages.profileThumb('you_vynk'),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          Transform.translate(
                            offset: const Offset(26, 0),
                            child: Transform.rotate(
                              angle: 0.08,
                              child: Container(
                                padding: const EdgeInsets.all(3),
                                decoration: const BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: VynkColors.heroGradient,
                                ),
                                child: CircleAvatar(
                                  radius: 34,
                                  backgroundColor: VynkColors.surfaceLight,
                                  backgroundImage: CachedNetworkImageProvider(
                                    VynkImages.userPhoto(
                                      userId: match.matchUserId,
                                      photoVersion: match.photoVersion,
                                      fallbackSeed: match.name,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: VynkColors.heroGradient,
                              boxShadow: VynkColors.primaryGlow(opacity: 0.45),
                            ),
                            child: Icon(
                              isSuperLike
                                  ? Icons.auto_awesome_rounded
                                  : Icons.favorite_rounded,
                              size: 18,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                    ShaderMask(
                      shaderCallback: (bounds) =>
                          VynkColors.heroGradient.createShader(bounds),
                      child: Text(
                        "It's a Match!",
                        style: GoogleFonts.outfit(
                          fontSize: 32,
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'You and ${match.name} share an incredible ${match.compatibilityScore.toStringAsFixed(0)}% chemistry vibe.',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.outfit(
                        color: VynkColors.textSecondary,
                        fontSize: 14,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 24),
                    Row(
                      children: [
                        Expanded(
                          child: VynkButton(
                            label: 'Keep Swiping',
                            onPressed: () => Navigator.of(ctx).pop(),
                            variant: VynkButtonVariant.secondary,
                            height: 48,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: VynkButton(
                            label: 'Message',
                            icon: Icons.chat_bubble_rounded,
                            onPressed: () {
                              Navigator.of(ctx).pop();
                              context.push(
                                '/chat/${match.matchUserId}',
                                extra: {
                                  'name': match.name,
                                  'mbti': match.mbti,
                                  if (match.photoVersion != null)
                                    'photoVersion': match.photoVersion!,
                                  if (match.username != null)
                                    'username': match.username!,
                                },
                              );
                            },
                            variant: VynkButtonVariant.primary,
                            height: 48,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
      transitionBuilder: (ctx, anim, secondAnim, child) {
        if (reduce) return child;
        final curved = CurvedAnimation(
          parent: anim,
          curve: VynkMotion.matchSpring,
          reverseCurve: VynkMotion.easeIn,
        );
        return FadeTransition(
          opacity: CurvedAnimation(parent: anim, curve: Curves.easeOut),
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.9, end: 1.0).animate(curved),
            child: child,
          ),
        );
      },
    );
  }

  /// Rubber-band damping for extreme drag distances.
  Offset _applyResistance(Offset raw) {
    final dx = raw.dx;
    // Downward pull resists strongly because down is not an action; upward pull leads to Super Like.
    final dy = raw.dy > 0 ? raw.dy * 0.35 : raw.dy * 0.85;
    const maxVertical = 220.0;
    final clampedY = dy.clamp(-maxVertical, 70.0).toDouble();
    return Offset(dx, clampedY);
  }

  void _onPanUpdate(DragUpdateDetails details) {
    if (_isAnimatingCard || _deck.isEmpty) return;
    final next = _applyResistance(
      Offset(
        _dragOffset.value.dx + details.delta.dx,
        _dragOffset.value.dy + details.delta.dy,
      ),
    );
    _dragOffset.value = next;

    final overThreshold =
        next.dx.abs() > 115 || next.dy < -110;
    if (overThreshold && !_crossedThreshold) {
      _crossedThreshold = true;
      HapticFeedback.selectionClick();
    } else if (!overThreshold && _crossedThreshold) {
      _crossedThreshold = false;
    }
  }

  void _onPanEnd(DragEndDetails details) {
    if (_isAnimatingCard || _deck.isEmpty) return;
    final offset = _dragOffset.value;
    final vx = details.velocity.pixelsPerSecond.dx;
    final vy = details.velocity.pixelsPerSecond.dy;

    if (offset.dy < -110 || (vy < -700 && offset.dy < -36)) {
      _triggerSwipe('super');
    } else if (offset.dx > 115 || (vx > 700 && offset.dx > 36)) {
      _triggerSwipe('like');
    } else if (offset.dx < -115 || (vx < -700 && offset.dx < -36)) {
      _triggerSwipe('pass');
    } else {
      _springBack();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (TickerMode.valuesOf(context).enabled) {
      Theme.of(context);
    }
    return Scaffold(
      backgroundColor: VynkColors.background,
      appBar: AppBar(
        backgroundColor: VynkColors.background,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        titleSpacing: 20,
        title: AnimatedSwitcher(
          duration: VynkMotion.resolve(context, VynkMotion.normal),
          switchInCurve: VynkMotion.easeOut,
          switchOutCurve: VynkMotion.easeIn,
          child: _searchOpen
              ? TextField(
                  key: const ValueKey('discover_search_field'),
                  controller: _searchController,
                  focusNode: _searchFocus,
                  onChanged: _onSearchChanged,
                  style: GoogleFonts.outfit(
                    color: VynkColors.textPrimary,
                    fontSize: 15,
                  ),
                  decoration: InputDecoration(
                    hintText: 'Search name or @username...',
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    prefixIcon: const Icon(Icons.search_rounded, size: 19),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(18),
                      borderSide: BorderSide.none,
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(18),
                      borderSide:
                          BorderSide(color: VynkColors.borderSubtle),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(18),
                      borderSide: const BorderSide(
                        color: VynkColors.primary,
                        width: 1.4,
                      ),
                    ),
                  ),
                )
              : Row(
                  key: const ValueKey('discover_title'),
                  children: [
                    const VynkAppIcon(
                      size: 28,
                      variant: VynkIconVariant.gradient,
                      borderRadius: 8,
                    ),
                    const SizedBox(width: 10),
                    Text(
                      'Discover',
                      style: GoogleFonts.outfit(
                        color: VynkColors.textPrimary,
                        fontWeight: FontWeight.w800,
                        fontSize: 22,
                        letterSpacing: -0.5,
                      ),
                    ),
                  ],
                ),
        ),
        actions: [
          Semantics(
            button: true,
            label: _searchOpen ? 'Close search' : 'Search people',
            child: IconButton(
              onPressed: _toggleSearch,
              tooltip: _searchOpen ? 'Close search' : 'Search people',
              icon: VynkMorphIcon(
                icon: _searchOpen ? Icons.close_rounded : Icons.search_rounded,
                color: VynkColors.textPrimary,
                size: 22,
              ),
            ),
          ),
          if (!_searchOpen)
            Semantics(
              button: true,
              toggled: _boosting,
              label: _boosting
                  ? 'Boost active ${_boostText()}'
                  : 'Activate profile boost',
              child: VynkScaleTap(
                onTap: _toggleBoost,
                child: AnimatedContainer(
                  duration: VynkMotion.resolve(context, VynkMotion.normal),
                  curve: VynkMotion.easeOut,
                  margin: const EdgeInsets.only(right: 16),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                  decoration: BoxDecoration(
                    color: _boosting
                        ? VynkColors.primary
                        : VynkColors.surfaceLight,
                    borderRadius: BorderRadius.circular(VynkRadius.sm),
                    border: _boosting
                        ? null
                        : Border.all(color: VynkColors.borderSubtle),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.bolt_rounded,
                        size: 15,
                        color: _boosting ? Colors.white : VynkColors.gold,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        _boostText(),
                        maxLines: 1,
                        softWrap: false,
                        style: GoogleFonts.outfit(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: _boosting
                              ? Colors.white
                              : VynkColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            )
          else
            const SizedBox(width: 8),
        ],
      ),
      body: _searchOpen && _searchQuery.trim().isNotEmpty
          ? _buildSearchBody()
          : Column(
        children: [
          // Compact horizontal filters
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: SizedBox(
              height: 34,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: const [
                  'All',
                  'Top Picks',
                  'Active Now',
                  'Long-term',
                  'New friends',
                  'Analysts',
                  'Diplomats',
                  'Sentinels',
                  'Explorers',
                  'Elite 90+',
                ].map((f) {
                  final selected = _filter == f;
                  return Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: Semantics(
                      button: true,
                      selected: selected,
                      label: 'Filter: $f',
                      child: VynkScaleTap(
                        onTap: () {
                          setState(() => _filter = f);
                          _applyFilter();
                        },
                        child: AnimatedContainer(
                          duration: VynkMotion.resolve(context, VynkMotion.fast),
                          curve: VynkMotion.easeOut,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: selected
                                ? VynkColors.primary.withValues(alpha: 0.14)
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(VynkRadius.sm),
                            border: Border.all(
                              color: selected
                                  ? VynkColors.primary.withValues(alpha: 0.45)
                                  : VynkColors.borderSubtle,
                            ),
                          ),
                          child: Center(
                            child: Text(
                              f,
                              maxLines: 1,
                              softWrap: false,
                              style: GoogleFonts.outfit(
                                color: selected
                                    ? VynkColors.primary
                                    : VynkColors.textSecondary,
                                fontWeight: selected
                                    ? FontWeight.w600
                                    : FontWeight.w500,
                                fontSize: 12.5,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
          ),
          const SizedBox(height: 6),
          // Subtle inline session counters (never dominate photography)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: Row(
              children: [
                _StatChip(
                  icon: Icons.favorite_rounded,
                  count: _liked,
                  semanticPrefix: 'Liked',
                  color: VynkColors.textSecondary,
                ),
                const SizedBox(width: 12),
                _StatChip(
                  icon: Icons.close_rounded,
                  count: _passed,
                  semanticPrefix: 'Passed',
                  color: VynkColors.textMuted,
                ),
                const SizedBox(width: 12),
                _StatChip(
                  icon: Icons.star_rounded,
                  count: _superLiked,
                  semanticPrefix: 'Super liked',
                  color: VynkColors.textMuted,
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          // Card stack with smooth skeleton -> content handoff
          Expanded(
            child: Stack(
              children: [
                Positioned.fill(
                  child: AnimatedSwitcher(
                    duration: VynkMotion.resolve(context, VynkMotion.normal),
                    switchInCurve: VynkMotion.easeOut,
                    switchOutCurve: VynkMotion.easeIn,
                    child: _loading
                        ? const Padding(
                            key: ValueKey('skeleton'),
                            padding: EdgeInsets.symmetric(horizontal: 10),
                            child: _SwipeCardSkeleton(),
                          )
                        : _error != null
                            ? _buildErrorState()
                            : _deck.isEmpty
                                ? _buildEmptyState()
                                : Padding(
                                    key: const ValueKey('deck'),
                                    padding:
                                        const EdgeInsets.symmetric(horizontal: 10),
                                    child: _buildDeck(),
                                  ),
                  ),
                ),
                if (_actionToast != null)
                  Positioned(
                    left: 22,
                    right: 22,
                    bottom: 8,
                    child: Dismissible(
                      key: ValueKey(_actionToast!.text),
                      onDismissed: (_) => _dismissActionToast(),
                      child: Material(
                        color: VynkColors.surface.withValues(alpha: 0.96),
                        elevation: 8,
                        borderRadius: BorderRadius.circular(14),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 9,
                          ),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.1),
                            ),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                _actionToast!.icon,
                                color: _actionToast!.color,
                                size: 18,
                              ),
                              const SizedBox(width: 9),
                              Expanded(
                                child: Text(
                                  _actionToast!.text,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.outfit(
                                    color: VynkColors.textPrimary,
                                    fontWeight: FontWeight.w600,
                                    fontSize: 13,
                                  ),
                                ),
                              ),
                              TextButton(
                                onPressed: () {
                                  _rewind();
                                  _dismissActionToast();
                                },
                                style: TextButton.styleFrom(
                                  minimumSize: const Size(48, 32),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                  ),
                                ),
                                child: Text(
                                  'Undo',
                                  style: GoogleFonts.outfit(
                                    color: VynkColors.primaryLight,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 13,
                                  ),
                                ),
                              ),
                              IconButton(
                                onPressed: _dismissActionToast,
                                tooltip: 'Dismiss',
                                constraints: const BoxConstraints(
                                  minWidth: 32,
                                  minHeight: 32,
                                ),
                                padding: EdgeInsets.zero,
                                icon: Icon(
                                  Icons.close_rounded,
                                  color: VynkColors.textMuted,
                                  size: 18,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          // Action Buttons Bar (clear visual hierarchy: Like primary > Pass crisp > Rewind/Star secondary)
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 10, 24, 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                _ActionCircle(
                  icon: Icons.replay_rounded,
                  color: VynkColors.textSecondary,
                  borderColor: VynkColors.borderSubtle,
                  size: 46,
                  iconSize: 20,
                  tooltip: 'Rewind last swipe',
                  enabled: _history.isNotEmpty && !_loading,
                  onTap: _rewind,
                ),
                _ActionCircle(
                  icon: Icons.close_rounded,
                  color: VynkColors.textPrimary,
                  borderColor: VynkColors.borderSubtle,
                  size: 54,
                  iconSize: 26,
                  tooltip: 'Pass',
                  enabled: _deck.isNotEmpty && !_loading,
                  onTap: () => _triggerSwipe('pass'),
                ),
                _ActionCircle(
                  icon: Icons.star_rounded,
                  color: VynkColors.superLike,
                  borderColor: VynkColors.borderSubtle,
                  size: 46,
                  iconSize: 22,
                  tooltip: 'Super Like',
                  enabled: _deck.isNotEmpty && !_loading,
                  onTap: () => _triggerSwipe('super'),
                ),
                _ActionCircle(
                  icon: Icons.favorite_rounded,
                  color: VynkColors.primary,
                  filledColor: VynkColors.primary,
                  size: 58,
                  iconSize: 27,
                  tooltip: 'Like',
                  enabled: _deck.isNotEmpty && !_loading,
                  onTap: () => _triggerSwipe('like'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchBody() {
    if (_searchLoading) {
      return ListView.builder(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        itemCount: 4,
        itemBuilder: (_, _) => Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: VynkColors.surface,
            borderRadius: BorderRadius.circular(18),
          ),
          child: const Row(
            children: [
              VynkSkeletonBox(width: 50, height: 50, borderRadius: 25),
              SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    VynkSkeletonBox(width: 140, height: 15, borderRadius: 6),
                    SizedBox(height: 8),
                    VynkSkeletonBox(width: 90, height: 12, borderRadius: 6),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (_searchError != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Text(
            _searchError!,
            textAlign: TextAlign.center,
            style: GoogleFonts.outfit(color: VynkColors.textSecondary),
          ),
        ),
      );
    }

    if (_searchResults.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.person_search_rounded,
                size: 52,
                color: VynkColors.textMuted,
              ),
              const SizedBox(height: 12),
              Text(
                'No people matched "${_searchQuery.trim()}"',
                textAlign: TextAlign.center,
                style: GoogleFonts.outfit(
                  color: VynkColors.textPrimary,
                  fontWeight: FontWeight.w700,
                  fontSize: 17,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Try searching by first name, full name, or @username.',
                textAlign: TextAlign.center,
                style: GoogleFonts.outfit(
                  color: VynkColors.textMuted,
                  fontSize: 13,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      itemCount: _searchResults.length,
      itemBuilder: (context, index) {
        final person = _searchResults[index];
        final photoUrl = VynkImages.userPhoto(
          userId: person.matchUserId,
          photoVersion: person.photoVersion,
          fallbackSeed: person.name,
        );
        return Container(
          margin: const EdgeInsets.only(bottom: 10),
          decoration: BoxDecoration(
            color: VynkColors.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: VynkColors.borderSubtle),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: () async {
              final blocked = await context.push<bool>(
                '/home/match-detail',
                extra: person,
              );
              if (blocked == true && mounted) {
                setState(() {
                  _allMatches.removeWhere((m) => m.matchUserId == person.matchUserId);
                  _deck.removeWhere((m) => m.matchUserId == person.matchUserId);
                  _searchResults.removeWhere((m) => m.matchUserId == person.matchUserId);
                });
              }
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 26,
                    backgroundColor: VynkColors.surfaceLight,
                    backgroundImage: CachedNetworkImageProvider(photoUrl),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                person.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.outfit(
                                  color: VynkColors.textPrimary,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 15,
                                ),
                              ),
                            ),
                            if (person.mbti != '----') ...[
                              const SizedBox(width: 6),
                              VynkPersonalityBadge(
                                mbti: person.mbti,
                                fontSize: 10,
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 3),
                        Text(
                          person.username != null && person.username!.isNotEmpty
                              ? '@${person.username} • ${person.compatibilityScore.toInt()}% match'
                              : '${person.compatibilityScore.toInt()}% compatibility',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.outfit(
                            color: VynkColors.textSecondary,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    tooltip: 'Message ${person.name}',
                    icon: const Icon(
                      Icons.chat_bubble_rounded,
                      color: VynkColors.primaryLight,
                      size: 20,
                    ),
                    onPressed: () => context.push(
                      '/chat/${person.matchUserId}',
                      extra: {
                        'name': person.name,
                        'mbti': person.mbti,
                        if (person.photoVersion != null)
                          'photoVersion': person.photoVersion!,
                        if (person.username != null)
                          'username': person.username!,
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildErrorState() {
    return Center(
      key: const ValueKey('error'),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.wifi_off_rounded,
            color: VynkColors.primary,
            size: 48,
          ),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Text(
              _error!,
              style: GoogleFonts.outfit(color: VynkColors.textSecondary),
              textAlign: TextAlign.center,
            ),
          ),
          const SizedBox(height: 20),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              VynkButton(
                label: 'Retry',
                icon: Icons.refresh_rounded,
                onPressed: _loadMatches,
                variant: VynkButtonVariant.secondary,
                width: 130,
                height: 48,
              ),
              const SizedBox(width: 12),
              VynkButton(
                label: 'Log In',
                onPressed: () => context.go('/auth/login'),
                variant: VynkButtonVariant.primary,
                width: 130,
                height: 48,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      key: const ValueKey('empty'),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.search_off_rounded,
            size: 56,
            color: VynkColors.textMuted,
          ),
          const SizedBox(height: 12),
          Text(
            'No more profiles in this filter',
            style: GoogleFonts.outfit(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: VynkColors.textPrimary,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Switch filter or tap refresh to reload cards.',
            style: GoogleFonts.outfit(color: VynkColors.textMuted, fontSize: 13),
          ),
          const SizedBox(height: 20),
          VynkButton(
            label: 'Refresh Profiles',
            icon: Icons.refresh_rounded,
            onPressed: _loadMatches,
            variant: VynkButtonVariant.secondary,
            width: 200,
            height: 48,
          ),
        ],
      ),
    );
  }

  Widget _buildDeck() {
    final topMatch = _deck[0];
    final nextMatch = _deck.length > 1 ? _deck[1] : null;

    return ValueListenableBuilder<Offset>(
      valueListenable: _dragOffset,
      builder: (context, offset, _) {
        final dragDistance = offset.distance;
        final progress = (dragDistance / 150.0).clamp(0.0, 1.0);
        final bgScale = 0.94 + (0.06 * progress);
        final bgOpacity = 0.50 + (0.50 * progress);

        // Subtle curved arc deflection & clamped tilt for natural throw physics
        final arcDrop = (offset.dx * offset.dx) / 2600.0;
        final effectiveOffset = Offset(offset.dx, offset.dy + arcDrop);
        final rotation = (offset.dx / 1150.0).clamp(-0.24, 0.24);
        final liftScale = 1.0 + (0.02 * progress);

        // Progressive stamp calculation
        String? stampLabel;
        Color? stampColor;
        double stampProgress = 0.0;

        if (offset.dy < -24 && offset.dy.abs() > offset.dx.abs() * 0.9) {
          stampLabel = 'SUPER LIKE';
          stampColor = VynkColors.superLike;
          stampProgress = ((-offset.dy - 24) / 86.0).clamp(0.0, 1.0);
        } else if (offset.dx > 20) {
          stampLabel = 'LIKE';
          stampColor = VynkColors.like;
          stampProgress = ((offset.dx - 20) / 95.0).clamp(0.0, 1.0);
        } else if (offset.dx < -20) {
          stampLabel = 'NOPE';
          stampColor = VynkColors.nope;
          stampProgress = ((-offset.dx - 20) / 95.0).clamp(0.0, 1.0);
        }

        return Stack(
          clipBehavior: Clip.none,
          children: [
            if (nextMatch != null)
              Positioned.fill(
                child: RepaintBoundary(
                  child: Opacity(
                    opacity: bgOpacity,
                    child: Transform.scale(
                      scale: bgScale,
                      child: _SwipeCard(
                        key: ValueKey('card_${nextMatch.matchUserId}'),
                        match: nextMatch,
                        enableBlur: false,
                        elevationProgress: 0,
                        onOpen: () {},
                      ),
                    ),
                  ),
                ),
              ),
            Positioned.fill(
              child: GestureDetector(
                onPanUpdate: _onPanUpdate,
                onPanEnd: _onPanEnd,
                onPanCancel: _springBack,
                child: Transform.translate(
                  offset: effectiveOffset,
                  child: Transform.rotate(
                    angle: rotation,
                    alignment: const Alignment(0, 0.35),
                    child: Transform.scale(
                      scale: liftScale,
                      child: RepaintBoundary(
                        child: Stack(
                          children: [
                            _SwipeCard(
                              key: ValueKey('card_${topMatch.matchUserId}'),
                              match: topMatch,
                              enableBlur: true,
                              elevationProgress: progress,
                              onOpen: () async {
                                final blocked = await context.push<bool>(
                                  '/home/match-detail',
                                  extra: topMatch,
                                );
                                if (blocked == true && mounted) {
                                  setState(() {
                                    _allMatches.removeWhere(
                                      (m) => m.matchUserId == topMatch.matchUserId,
                                    );
                                    _deck.removeWhere(
                                      (m) => m.matchUserId == topMatch.matchUserId,
                                    );
                                    _searchResults.removeWhere(
                                      (m) => m.matchUserId == topMatch.matchUserId,
                                    );
                                  });
                                }
                              },
                            ),
                            if (stampLabel != null && stampProgress > 0.02)
                              Positioned(
                                top: 32,
                                left: offset.dx > 0 ? 24 : null,
                                right: offset.dx <= 0 ? 24 : null,
                                child: IgnorePointer(
                                  child: Opacity(
                                    opacity: stampProgress,
                                    child: Transform.scale(
                                      scale: 0.85 + (0.15 * stampProgress),
                                      child: Transform.rotate(
                                        angle: offset.dx > 0 ? -0.14 : 0.14,
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 18,
                                            vertical: 10,
                                          ),
                                          decoration: BoxDecoration(
                                            color: stampColor!.withValues(alpha: 0.92),
                                            borderRadius: BorderRadius.circular(14),
                                            border: Border.all(
                                              color: Colors.white.withValues(alpha: 0.5),
                                              width: 2,
                                            ),
                                            boxShadow: [
                                              BoxShadow(
                                                color: stampColor.withValues(alpha: 0.35),
                                                blurRadius: 14,
                                              ),
                                            ],
                                          ),
                                          child: Text(
                                            stampLabel,
                                            style: GoogleFonts.outfit(
                                              fontWeight: FontWeight.w900,
                                              color: Colors.white,
                                              fontSize: 22,
                                              letterSpacing: 2,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _SwipeCard extends StatefulWidget {
  final MatchItem match;
  final VoidCallback onOpen;
  final bool enableBlur;
  final double elevationProgress;

  const _SwipeCard({
    super.key,
    required this.match,
    required this.onOpen,
    this.enableBlur = true,
    this.elevationProgress = 0.0,
  });

  @override
  State<_SwipeCard> createState() => _SwipeCardState();
}

class _SwipeCardState extends State<_SwipeCard> {
  int _photoIndex = 0;

  @override
  void didUpdateWidget(covariant _SwipeCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.match.matchUserId != widget.match.matchUserId) {
      _photoIndex = 0;
    }
  }

  @override
  Widget build(BuildContext context) {
    final match = widget.match;
    final elevationProgress = widget.elevationProgress;
    final photos = VynkImages.userPhotos(
      userId: match.matchUserId,
      photos: match.photos,
      photoVersion: match.photoVersion,
      fallbackSeed: match.name,
    );
    final activeIdx = _photoIndex.clamp(0, photos.length - 1);

    final shadowBlur = 16.0 + (10.0 * elevationProgress);
    final shadowOffsetY = 6.0 + (6.0 * elevationProgress);
    final shadowAlpha = (VynkColors.isDark ? 0.34 : 0.14) + (0.12 * elevationProgress);

    final overlayInfo = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Row(
                children: [
                  Flexible(
                    child: Text(
                      match.age != null
                          ? '${match.name}, ${match.age}'
                          : match.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.outfit(
                        fontSize: 27,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.4,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  if (match.isVerified) ...[
                    const SizedBox(width: 6),
                    const Icon(
                      Icons.verified_rounded,
                      color: Color(0xFF60A5FA),
                      size: 19,
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            VynkCompatibilityBadge(
              score: match.compatibilityScore.toInt(),
              overMedia: true,
              showWhyLabel: match.reasons.isNotEmpty || match.explanation.isNotEmpty,
              onTap: (match.reasons.isNotEmpty || match.explanation.isNotEmpty)
                  ? () => _showWhyYouVynkSheet(context, match)
                  : null,
            ),
          ],
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            VynkPersonalityBadge(
              mbti: match.mbti,
              fontSize: 10.5,
              overMedia: true,
            ),
            if (match.isOnline)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 6,
                    height: 6,
                    decoration: const BoxDecoration(
                      color: VynkColors.success,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    'Active now',
                    style: GoogleFonts.outfit(
                      color: Colors.white.withValues(alpha: 0.9),
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            if (match.username != null && match.username!.isNotEmpty)
              Text(
                '@${match.username}',
                style: GoogleFonts.outfit(
                  color: Colors.white.withValues(alpha: 0.72),
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
            if ((match.intent ?? '').isNotEmpty)
              Text(
                match.intent!,
                style: GoogleFonts.outfit(
                  color: Colors.white.withValues(alpha: 0.8),
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              )
            else if ((match.work ?? '').isNotEmpty)
              Text(
                match.work!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.outfit(
                  color: Colors.white.withValues(alpha: 0.8),
                  fontSize: 12,
                ),
              ),
          ],
        ),
        if (match.sharedInterests.isNotEmpty) ...[
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: match.sharedInterests.take(3).map((i) {
              return Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 9,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.42),
                  borderRadius: BorderRadius.circular(VynkRadius.xs),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.16),
                  ),
                ),
                child: Text(
                  i,
                  style: GoogleFonts.outfit(
                    color: Colors.white.withValues(alpha: 0.92),
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              );
            }).toList(),
          ),
        ] else if (match.explanation.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(
            match.explanation,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.outfit(
              color: Colors.white.withValues(alpha: 0.8),
              fontSize: 12.5,
              height: 1.35,
            ),
          ),
        ],
      ],
    );

    return Semantics(
      button: true,
      label: '${match.name}, ${match.mbti}, ${match.compatibilityScore.toInt()}% Vynk. Tap to view full profile.',
      child: GestureDetector(
        onTap: widget.onOpen,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(VynkRadius.xl),
            border: Border.all(
              color: VynkColors.borderSubtle,
              width: 1,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: shadowAlpha),
                blurRadius: shadowBlur,
                offset: Offset(0, shadowOffsetY),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(VynkRadius.xl),
            child: Stack(
              fit: StackFit.expand,
              children: [
                ImageFiltered(
                  imageFilter: match.shouldBlurPhoto
                      ? ImageFilter.blur(sigmaX: 16, sigmaY: 16)
                      : ImageFilter.blur(sigmaX: 0, sigmaY: 0),
                  child: CachedNetworkImage(
                    imageUrl: photos[activeIdx],
                    fit: BoxFit.cover,
                    placeholder: (ctx, url) => Container(
                      color: VynkColors.surfaceLight,
                    ),
                    errorWidget: (ctx, url, err) => Container(
                      color: VynkColors.surfaceLight,
                      child: Icon(
                        Icons.person_outline_rounded,
                        size: 64,
                        color: VynkColors.textMuted,
                      ),
                    ),
                  ),
                ),
                if (match.shouldBlurPhoto)
                  Positioned(
                    top: photos.length > 1 ? 24 : 14,
                    left: 16,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.65),
                        borderRadius: BorderRadius.circular(VynkRadius.sm),
                      ),
                      child: Text(
                        'Blind Vibe • Unblurs after 3 messages',
                        style: GoogleFonts.outfit(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      stops: const [0.42, 0.72, 1.0],
                      colors: [
                        Colors.transparent,
                        Colors.black.withValues(alpha: 0.42),
                        Colors.black.withValues(alpha: 0.90),
                      ],
                    ),
                  ),
                ),
                if (photos.length > 1) ...[
                  Positioned(
                    top: 12,
                    left: 14,
                    right: 14,
                    child: Row(
                      children: List.generate(photos.length, (i) {
                        final active = i == activeIdx;
                        return Expanded(
                          child: Container(
                            height: 3,
                            margin: EdgeInsets.only(
                              right: i == photos.length - 1 ? 0 : 4,
                            ),
                            decoration: BoxDecoration(
                              color: active
                                  ? Colors.white
                                  : Colors.white.withValues(alpha: 0.34),
                              borderRadius: BorderRadius.circular(1.5),
                            ),
                          ),
                        );
                      }),
                    ),
                  ),
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    bottom: 180,
                    child: Row(
                      children: [
                        Expanded(
                          child: GestureDetector(
                            behavior: HitTestBehavior.translucent,
                            onTap: () {
                              if (_photoIndex > 0) {
                                HapticFeedback.selectionClick();
                                setState(() => _photoIndex--);
                              }
                            },
                          ),
                        ),
                        Expanded(
                          child: GestureDetector(
                            behavior: HitTestBehavior.translucent,
                            onTap: () {
                              if (_photoIndex < photos.length - 1) {
                                HapticFeedback.selectionClick();
                                setState(() => _photoIndex++);
                              } else {
                                HapticFeedback.selectionClick();
                                setState(() => _photoIndex = 0);
                              }
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                Positioned(
                  left: 18,
                  right: 18,
                  bottom: 18,
                  child: overlayInfo,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showWhyYouVynkSheet(BuildContext context, MatchItem match) {
    final score = match.compatibilityScore.toInt();
    showModalBottomSheet(
      context: context,
      backgroundColor: VynkColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(VynkRadius.xl)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: VynkColors.borderSubtle,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Text(
                    '$score% Vynk',
                    style: GoogleFonts.outfit(
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                      color: VynkColors.textPrimary,
                    ),
                  ),
                  const SizedBox(width: 10),
                  VynkPersonalityBadge(mbti: match.mbti, fontSize: 11),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                'Why you and ${match.name.split(' ').first} align',
                style: VynkTypography.bodySecondary(ctx),
              ),
              if (match.explanation.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(
                  match.explanation,
                  style: VynkTypography.body(ctx),
                ),
              ],
              if (match.reasons.isNotEmpty) ...[
                const SizedBox(height: 14),
                ...match.reasons.map(
                  (reason) => Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 6,
                          height: 6,
                          margin: const EdgeInsets.only(top: 7, right: 10),
                          decoration: const BoxDecoration(
                            color: VynkColors.primary,
                            shape: BoxShape.circle,
                          ),
                        ),
                        Expanded(
                          child: Text(
                            reason,
                            style: VynkTypography.bodySecondary(ctx).copyWith(
                              color: VynkColors.textPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
              if (match.sharedInterests.isNotEmpty) ...[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: match.sharedInterests.take(5).map((tag) {
                    return Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: VynkColors.surfaceLight,
                        borderRadius: BorderRadius.circular(VynkRadius.xs),
                        border: Border.all(color: VynkColors.borderSubtle),
                      ),
                      child: Text(
                        tag,
                        style: VynkTypography.metadata(ctx).copyWith(
                          color: VynkColors.textPrimary,
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _SwipeCardSkeleton extends StatelessWidget {
  const _SwipeCardSkeleton();

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: VynkColors.surface,
        borderRadius: BorderRadius.circular(VynkRadius.xl),
        border: Border.all(color: VynkColors.borderSubtle),
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.end,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: const [
                VynkSkeletonBox(width: 150, height: 26, borderRadius: 8),
                VynkSkeletonBox(width: 78, height: 24, borderRadius: 8),
              ],
            ),
            const SizedBox(height: 10),
            const VynkSkeletonBox(width: 170, height: 16, borderRadius: 6),
            const SizedBox(height: 12),
            Row(
              children: const [
                VynkSkeletonBox(width: 64, height: 22, borderRadius: 6),
                SizedBox(width: 8),
                VynkSkeletonBox(width: 72, height: 22, borderRadius: 6),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ActionCircle extends StatefulWidget {
  final IconData icon;
  final Color color;
  final double size;
  final double iconSize;
  final VoidCallback onTap;
  final Color? borderColor;
  final Color? filledColor;
  final String tooltip;
  final bool enabled;

  const _ActionCircle({
    required this.icon,
    required this.color,
    this.size = 54,
    this.iconSize = 24,
    required this.onTap,
    this.borderColor,
    this.filledColor,
    required this.tooltip,
    this.enabled = true,
  });

  @override
  State<_ActionCircle> createState() => _ActionCircleState();
}

class _ActionCircleState extends State<_ActionCircle> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final isFilled = widget.filledColor != null;
    final effectiveBorder = widget.borderColor ?? VynkColors.borderSubtle;

    return Semantics(
      button: true,
      enabled: widget.enabled,
      label: widget.tooltip,
      child: Tooltip(
        message: widget.tooltip,
        child: AnimatedOpacity(
          opacity: widget.enabled ? 1.0 : 0.36,
          duration: VynkMotion.resolve(context, VynkMotion.fast),
          child: AnimatedScale(
            scale: _pressed && widget.enabled ? 0.92 : 1.0,
            duration: VynkMotion.resolve(context, VynkMotion.instant),
            curve: VynkMotion.easeOut,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown: widget.enabled
                  ? (_) => setState(() => _pressed = true)
                  : null,
              onTapUp: widget.enabled
                  ? (_) => setState(() => _pressed = false)
                  : null,
              onTapCancel: widget.enabled
                  ? () => setState(() => _pressed = false)
                  : null,
              onTap: widget.enabled ? widget.onTap : null,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                child: Center(
                  child: Container(
                    width: widget.size,
                    height: widget.size,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: isFilled
                          ? widget.filledColor
                          : VynkColors.surfaceLight,
                      border: isFilled
                          ? null
                          : Border.all(
                              color: effectiveBorder,
                              width: 1,
                            ),
                      boxShadow: widget.enabled && isFilled
                          ? [
                              BoxShadow(
                                color: widget.color.withValues(alpha: 0.2),
                                blurRadius: 12,
                                offset: const Offset(0, 4),
                              ),
                            ]
                          : null,
                    ),
                    child: Center(
                      child: Icon(
                        widget.icon,
                        color: isFilled ? Colors.white : widget.color,
                        size: widget.iconSize,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _StatChip extends StatelessWidget {
  final IconData icon;
  final int count;
  final String semanticPrefix;
  final Color color;

  const _StatChip({
    required this.icon,
    required this.count,
    required this.semanticPrefix,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '$semanticPrefix $count',
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: color),
          const SizedBox(width: 4),
          VynkAnimatedCounter(
            value: count,
            style: GoogleFonts.outfit(
              color: color,
              fontWeight: FontWeight.w600,
              fontSize: 11.5,
            ),
          ),
        ],
      ),
    );
  }
}

class _SwipeRecord {
  final MatchItem match;
  final String action;

  const _SwipeRecord({required this.match, required this.action});
}
