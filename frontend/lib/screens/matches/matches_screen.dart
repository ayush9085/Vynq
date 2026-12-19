import 'dart:async';
import 'dart:math' as math;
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
      if (_filter == 'Nearby') {
        return m.distanceKm != null ||
            (m.locationTag ?? '').trim().isNotEmpty;
      }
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
    if (_filter == 'Nearby') {
      filtered.sort(
        (a, b) => (a.distanceKm ?? 9999).compareTo(b.distanceKm ?? 9999),
      );
    }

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
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    gradient: _boosting ? VynkColors.heroGradient : null,
                    color: _boosting ? null : VynkColors.surfaceLight,
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: _boosting
                        ? VynkColors.primaryGlow(opacity: 0.25)
                        : null,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.bolt_rounded,
                        size: 16,
                        color: _boosting ? Colors.white : VynkColors.gold,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        _boostText(),
                        maxLines: 1,
                        softWrap: false,
                        style: GoogleFonts.outfit(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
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
          // Filter chips
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: SizedBox(
              height: 44,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: const [
                  'All',
                  'Nearby',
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
                    padding: const EdgeInsets.only(right: 8),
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
                            horizontal: 18,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            gradient: selected ? VynkColors.heroGradient : null,
                            color: selected ? null : VynkColors.surface,
                            borderRadius: BorderRadius.circular(22),
                            border: selected
                                ? null
                                : Border.all(
                                    color: Colors.white.withValues(alpha: 0.08),
                                  ),
                            boxShadow: selected
                                ? [
                                    BoxShadow(
                                      color: VynkColors.primary.withValues(alpha: 0.25),
                                      blurRadius: 10,
                                    ),
                                  ]
                                : null,
                          ),
                          child: Center(
                            child: Text(
                              f,
                              maxLines: 1,
                              softWrap: false,
                              style: GoogleFonts.outfit(
                                color: selected
                                    ? Colors.white
                                    : VynkColors.textSecondary,
                                fontWeight: selected
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                fontSize: 13,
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
          const SizedBox(height: 8),
          // Stats row with rolling odometer counters
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: [
                _StatChip(
                  icon: Icons.favorite_rounded,
                  count: _liked,
                  semanticPrefix: 'Liked',
                  color: VynkColors.like,
                ),
                const SizedBox(width: 10),
                _StatChip(
                  icon: Icons.close_rounded,
                  count: _passed,
                  semanticPrefix: 'Passed',
                  color: VynkColors.pass,
                ),
                const SizedBox(width: 10),
                _StatChip(
                  icon: Icons.star_rounded,
                  count: _superLiked,
                  semanticPrefix: 'Super liked',
                  color: VynkColors.superLike,
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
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
                            padding: EdgeInsets.symmetric(horizontal: 16),
                            child: _SwipeCardSkeleton(),
                          )
                        : _error != null
                            ? _buildErrorState()
                            : _deck.isEmpty
                                ? _buildEmptyState()
                                : Padding(
                                    key: const ValueKey('deck'),
                                    padding:
                                        const EdgeInsets.symmetric(horizontal: 16),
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
          // Action Buttons Bar
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 14),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                _ActionCircle(
                  icon: Icons.replay_rounded,
                  color: const Color(0xFFF59E0B),
                  borderColor: const Color(0xFFF59E0B).withValues(alpha: 0.7),
                  size: 52,
                  iconSize: 24,
                  tooltip: 'Rewind last swipe',
                  enabled: _history.isNotEmpty && !_loading,
                  onTap: _rewind,
                ),
                _ActionCircle(
                  icon: Icons.close_rounded,
                  color: const Color(0xFFFF3B5C),
                  borderColor: const Color(0xFFFF3B5C),
                  size: 62,
                  iconSize: 32,
                  tooltip: 'Pass',
                  enabled: _deck.isNotEmpty && !_loading,
                  onTap: () => _triggerSwipe('pass'),
                ),
                _ActionCircle(
                  icon: Icons.star_rounded,
                  color: const Color(0xFF38BDF8),
                  gradientColors: const [Color(0xFF38BDF8), Color(0xFF6366F1)],
                  size: 54,
                  iconSize: 28,
                  gradient: true,
                  tooltip: 'Super Like',
                  enabled: _deck.isNotEmpty && !_loading,
                  onTap: () => _triggerSwipe('super'),
                ),
                _ActionCircle(
                  icon: Icons.favorite_rounded,
                  color: const Color(0xFFFF4D67),
                  gradientColors: const [Color(0xFFFF4D67), Color(0xFF8B5CF6)],
                  size: 66,
                  iconSize: 34,
                  gradient: true,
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
    final enableBlur = widget.enableBlur;
    final elevationProgress = widget.elevationProgress;
    final photos = VynkImages.userPhotos(
      userId: match.matchUserId,
      photos: match.photos,
      photoVersion: match.photoVersion,
      fallbackSeed: match.name,
    );
    final activeIdx = _photoIndex.clamp(0, photos.length - 1);

    final shadowBlur = 22.0 + (14.0 * elevationProgress);
    final shadowOffsetY = 10.0 + (8.0 * elevationProgress);
    final shadowAlpha = 0.42 + (0.16 * elevationProgress);

    final infoPanel = Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: enableBlur ? 0.48 : 0.72),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.15),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  match.age != null
                      ? '${match.name}, ${match.age}'
                      : match.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.outfit(
                    fontSize: 26,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              VynkCompatibilityBadge(
                score: match.compatibilityScore.toInt(),
              ),
            ],
          ),
          if ((match.username != null && match.username!.isNotEmpty) ||
              match.isOnline ||
              match.moodTag?.isNotEmpty == true) ...[
            const SizedBox(height: 3),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (match.username != null && match.username!.isNotEmpty)
                  Text(
                    '@${match.username}',
                    style: GoogleFonts.outfit(
                      color: VynkColors.primaryLight,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                if (match.isOnline)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 7,
                        height: 7,
                        decoration: const BoxDecoration(
                          color: VynkColors.success,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        'Active now',
                        style: GoogleFonts.outfit(
                          color: VynkColors.success,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                if (match.moodTag != null && match.moodTag!.isNotEmpty)
                  Text(
                    match.moodTag!,
                    style: GoogleFonts.outfit(
                      color: Colors.white.withValues(alpha: 0.9),
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                if ((match.intent ?? '').isNotEmpty)
                  Text(
                    '· ${match.intent!}',
                    style: GoogleFonts.outfit(
                      color: Colors.white.withValues(alpha: 0.86),
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                if ((match.work ?? '').isNotEmpty)
                  Text(
                    '· ${match.work!}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.outfit(
                      color: Colors.white.withValues(alpha: 0.8),
                      fontSize: 11,
                    ),
                  ),
                if (match.distanceKm != null ||
                    (match.locationTag ?? '').trim().isNotEmpty)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.location_on_outlined,
                        color: Colors.white70,
                        size: 12,
                      ),
                      const SizedBox(width: 2),
                      Text(
                        [
                          if ((match.locationTag ?? '').trim().isNotEmpty)
                            match.locationTag!.trim(),
                          if (match.distanceKm != null)
                            match.distanceKm! < 1
                                ? '<1 km away'
                                : '${match.distanceKm!.round()} km',
                        ].join(' · '),
                        style: GoogleFonts.outfit(
                          color: Colors.white.withValues(alpha: 0.85),
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ],
          const SizedBox(height: 6),
          Row(
            children: [
              VynkPersonalityBadge(
                mbti: match.mbti,
                fontSize: 11,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '${match.sharedInterests.length} shared interests',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.outfit(
                    color: Colors.white.withValues(alpha: 0.8),
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: match.sharedInterests.take(3).map((i) {
              return Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.18),
                  ),
                ),
                child: Text(
                  i,
                  style: GoogleFonts.outfit(
                    color: Colors.white.withValues(alpha: 0.95),
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              );
            }).toList(),
          ),
          if (match.explanation.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              match.explanation,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.outfit(
                color: Colors.white.withValues(alpha: 0.72),
                fontSize: 12,
                height: 1.35,
              ),
            ),
          ],
        ],
      ),
    );

    return Semantics(
      button: true,
      label: '${match.name}, ${match.mbti}, ${match.compatibilityScore.toInt()}% compatibility. Tap to view full profile.',
      child: GestureDetector(
        onTap: widget.onOpen,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(28),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.12),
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
            borderRadius: BorderRadius.circular(28),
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
                      decoration: BoxDecoration(
                        gradient: VynkColors.cardGradient,
                      ),
                      child: const Icon(
                        Icons.favorite_rounded,
                        size: 72,
                        color: VynkColors.primary,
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
                        borderRadius: BorderRadius.circular(14),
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
                      stops: const [0.35, 0.65, 1.0],
                      colors: [
                        Colors.transparent,
                        Colors.black.withValues(alpha: 0.4),
                        Colors.black.withValues(alpha: 0.92),
                      ],
                    ),
                  ),
                ),
                if (photos.length > 1) ...[
                  Positioned(
                    top: 12,
                    left: 16,
                    right: 16,
                    child: Row(
                      children: List.generate(photos.length, (i) {
                        final active = i == activeIdx;
                        return Expanded(
                          child: Container(
                            height: 3.5,
                            margin: EdgeInsets.only(
                              right: i == photos.length - 1 ? 0 : 4,
                            ),
                            decoration: BoxDecoration(
                              color: active
                                  ? Colors.white
                                  : Colors.white.withValues(alpha: 0.32),
                              borderRadius: BorderRadius.circular(2),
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
                  left: 14,
                  right: 14,
                  bottom: 14,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(22),
                    child: enableBlur
                        ? BackdropFilter(
                            filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                            child: infoPanel,
                          )
                        : infoPanel,
                  ),
                ),
              ],
            ),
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
        color: VynkColors.card,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.end,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: VynkColors.surface.withValues(alpha: 0.7),
                borderRadius: BorderRadius.circular(22),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: const [
                      VynkSkeletonBox(width: 150, height: 26, borderRadius: 8),
                      VynkSkeletonBox(width: 62, height: 26, borderRadius: 14),
                    ],
                  ),
                  const SizedBox(height: 10),
                  const VynkSkeletonBox(width: 180, height: 18, borderRadius: 8),
                  const SizedBox(height: 12),
                  Row(
                    children: const [
                      VynkSkeletonBox(width: 64, height: 22, borderRadius: 10),
                      SizedBox(width: 8),
                      VynkSkeletonBox(width: 72, height: 22, borderRadius: 10),
                    ],
                  ),
                  const SizedBox(height: 10),
                  const VynkSkeletonBox(width: double.infinity, height: 14, borderRadius: 6),
                ],
              ),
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
  final bool gradient;
  final Color? borderColor;
  final List<Color>? gradientColors;
  final String tooltip;
  final bool enabled;

  const _ActionCircle({
    required this.icon,
    required this.color,
    this.size = 56,
    this.iconSize = 26,
    required this.onTap,
    this.gradient = false,
    this.borderColor,
    this.gradientColors,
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
    final effectiveBorder = widget.borderColor ??
        (widget.gradient ? Colors.transparent : widget.color.withValues(alpha: 0.6));
    final effectiveGradient = widget.gradient
        ? LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: widget.gradientColors ??
                [widget.color, widget.color.withValues(alpha: 0.8)],
          )
        : null;

    return Semantics(
      button: true,
      enabled: widget.enabled,
      label: widget.tooltip,
      child: Tooltip(
        message: widget.tooltip,
        child: AnimatedOpacity(
          opacity: widget.enabled ? 1.0 : 0.4,
          duration: VynkMotion.resolve(context, VynkMotion.fast),
          child: AnimatedScale(
            scale: _pressed && widget.enabled ? 0.91 : 1.0,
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
              child: Container(
                width: math.max(widget.size, 48),
                height: math.max(widget.size, 48),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: widget.gradient ? null : const Color(0xFF1E1D2E),
                  gradient: effectiveGradient,
                  border: Border.all(
                    color: effectiveBorder,
                    width: widget.gradient ? 0 : 2,
                  ),
                  boxShadow: widget.enabled
                      ? [
                          BoxShadow(
                            color: widget.color
                                .withValues(alpha: widget.gradient ? 0.4 : 0.22),
                            blurRadius: widget.gradient ? 18 : 12,
                            spreadRadius: widget.gradient ? 1 : 0,
                            offset: const Offset(0, 4),
                          ),
                        ]
                      : null,
                ),
                child: Center(
                  child: Icon(
                    widget.icon,
                    color: widget.gradient ? Colors.white : widget.color,
                    size: widget.iconSize,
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
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: color.withValues(alpha: 0.25)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: color),
            const SizedBox(width: 6),
            VynkAnimatedCounter(
              value: count,
              style: GoogleFonts.outfit(
                color: color,
                fontWeight: FontWeight.w700,
                fontSize: 12,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SwipeRecord {
  final MatchItem match;
  final String action;

  const _SwipeRecord({required this.match, required this.action});
}
