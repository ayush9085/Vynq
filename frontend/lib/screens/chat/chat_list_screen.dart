import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../models/api_models.dart';
import '../../motion.dart';
import '../../services/api_service.dart';
import '../../services/notification_service.dart';
import '../../services/realtime_service.dart';
import '../../theme.dart';
import '../../utils/vynk_images.dart';
import '../../widgets/vynk_components.dart';

class ChatListScreen extends StatefulWidget {
  const ChatListScreen({super.key});

  @override
  State<ChatListScreen> createState() => _ChatListScreenState();
}

class _ChatListScreenState extends State<ChatListScreen> {
  final _api = ApiService();
  List<Conversation> _conversations = [];
  List<MatchItem> _mutualMatches = [];
  List<MatchItem> _suggestedMatches = [];
  final Set<String> _archivedIds = {};
  Map<String, String> _drafts = {};

  bool _loading = true;
  String? _error;

  bool _searchOpen = false;
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocus = FocusNode();
  String _query = '';
  Timer? _pollTimer;
  Timer? _searchDebounce;
  StreamSubscription<Map<String, dynamic>>? _wsSub;
  List<MatchItem> _peopleSearchResults = [];
  bool _searchingPeople = false;

  Future<void> _loadArchived() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final list = prefs.getStringList('vynk_archived_chats') ?? const [];
      if (mounted && list.isNotEmpty) {
        setState(() => _archivedIds.addAll(list));
      }
    } catch (_) {}
  }

  Future<void> _saveArchived() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList('vynk_archived_chats', _archivedIds.toList());
    } catch (_) {}
  }

  @override
  void initState() {
    super.initState();
    _loadArchived();
    _loadData();
    _wsSub = RealtimeService.instance.events.listen((event) {
      final t = event['type'];
      if (t == 'message' ||
          t == 'notification' ||
          t == 'message_edited' ||
          t == 'message_deleted' ||
          t == 'match_removed') {
        _loadData(silent: true);
      }
    });
    _pollTimer = Timer.periodic(const Duration(seconds: 6), (_) {
      _loadData(silent: true);
    });
  }

  @override
  void dispose() {
    _wsSub?.cancel();
    _pollTimer?.cancel();
    _searchDebounce?.cancel();
    _searchController.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  Future<void> _loadData({bool silent = false}) async {
    if (!silent) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }

    try {
      final convs = await _api.getConversations();
      List<MatchItem> mutuals = [];
      try {
        mutuals = await _api.getMutualMatches();
      } catch (_) {}
      List<MatchItem> matches = [];
      if (convs.isEmpty && mutuals.isEmpty) {
        try {
          matches = await _api.findMatches();
        } catch (_) {}
      }
      if (!mounted) return;
      final drafts = await _loadDrafts();
      if (!mounted) return;
      setState(() {
        _conversations = convs;
        _mutualMatches = mutuals;
        _suggestedMatches = matches;
        _drafts = drafts;
        _loading = false;
        _error = null;
      });
    } catch (e) {
      final msg = e.toString().replaceAll('Exception: ', '');
      if (msg.contains('expired session') || msg.contains('401')) {
        _pollTimer?.cancel();
        if (mounted) context.go('/auth/login');
        return;
      }
      if (!mounted || silent) return;
      setState(() {
        _loading = false;
        _error = msg;
      });
    }
  }

  Future<Map<String, String>> _loadDrafts() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final result = <String, String>{};
      for (final k in prefs.getKeys()) {
        if (k.startsWith('vynk_draft_')) {
          final text = (prefs.getString(k) ?? '').trim();
          if (text.isNotEmpty) {
            result[k.substring('vynk_draft_'.length)] = text;
          }
        }
      }
      return result;
    } catch (_) {
      return {};
    }
  }

  void _toggleSearch() {
    HapticFeedback.selectionClick();
    setState(() {
      _searchOpen = !_searchOpen;
      if (!_searchOpen) {
        _searchDebounce?.cancel();
        _searchController.clear();
        _query = '';
        _peopleSearchResults = [];
        _searchingPeople = false;
        _searchFocus.unfocus();
      } else {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _searchFocus.requestFocus();
        });
      }
    });
  }

  void _onSearchQueryChanged(String v) {
    _searchDebounce?.cancel();
    final trimmed = v.trim();
    setState(() {
      _query = v;
      if (trimmed.isEmpty) {
        _peopleSearchResults = [];
        _searchingPeople = false;
      } else {
        _searchingPeople = true;
      }
    });
    if (trimmed.isEmpty) return;

    _searchDebounce = Timer(const Duration(milliseconds: 300), () async {
      try {
        final people = await _api.searchUsers(trimmed, limit: 15);
        if (!mounted || _searchController.text.trim() != trimmed) return;
        setState(() {
          _peopleSearchResults = people;
          _searchingPeople = false;
        });
      } catch (_) {
        if (!mounted) return;
        setState(() => _searchingPeople = false);
      }
    });
  }

  void _archiveConversation(Conversation conv) {
    HapticFeedback.lightImpact();
    setState(() => _archivedIds.add(conv.userId));
    unawaited(_saveArchived());
    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Hidden chat with ${conv.name}',
          style: GoogleFonts.outfit(fontWeight: FontWeight.w600),
        ),
        duration: const Duration(seconds: 3),
        action: SnackBarAction(
          label: 'Undo',
          textColor: VynkColors.primary,
          onPressed: () {
            if (!mounted) return;
            setState(() => _archivedIds.remove(conv.userId));
            unawaited(_saveArchived());
          },
        ),
      ),
    );
  }

  void _unarchiveAll() {
    setState(() => _archivedIds.clear());
    unawaited(_saveArchived());
  }

  Future<void> _openChat({
    required String userId,
    required String name,
    required String mbti,
    String? username,
    String? photoVersion,
  }) async {
    await context.push('/chat/$userId', extra: {
      'name': name,
      'mbti': mbti,
      'username': ?username,
      'photoVersion': ?photoVersion,
    });
    if (mounted) {
      _loadData(silent: true);
      NotificationService.instance.refreshNow();
    }
  }

  String _formatTimestamp(String raw) {
    final dt = DateTime.tryParse(raw)?.toLocal();
    if (dt == null) return raw;
    final diff = DateTime.now().difference(dt);
    if (diff.inSeconds < 60) return 'Now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays == 1) return 'Yesterday';
    if (diff.inDays < 7) return '${diff.inDays}d ago';
    return '${dt.month}/${dt.day}';
  }

  @override
  Widget build(BuildContext context) {
    if (TickerMode.valuesOf(context).enabled) {
      Theme.of(context);
    }
    final reduce = VynkMotion.reduceMotion(context);
    final canPop = Navigator.of(context).canPop();
    final qNormalized = _query.trim().replaceFirst(RegExp(r'^@+'), '').toLowerCase();
    final visible = _conversations
        .where((c) => !_archivedIds.contains(c.userId))
        .where((c) {
      if (qNormalized.isEmpty) return true;
      return c.name.toLowerCase().contains(qNormalized) ||
          (c.username ?? '').toLowerCase().contains(qNormalized) ||
          c.mbti.toLowerCase().contains(qNormalized) ||
          c.lastMessage.toLowerCase().contains(qNormalized);
    }).toList();

    final existingIds = _conversations.map((c) => c.userId).toSet();
    final extraPeople = qNormalized.isEmpty
        ? const <MatchItem>[]
        : _peopleSearchResults
            .where((p) => !existingIds.contains(p.matchUserId))
            .toList();

    return Scaffold(
      backgroundColor: VynkColors.background,
      appBar: AppBar(
        backgroundColor: VynkColors.background,
        elevation: 0,
        automaticallyImplyLeading: false,
        titleSpacing: canPop ? 8 : 20,
        leadingWidth: canPop ? 64 : 0,
        leading: canPop
            ? Padding(
                padding: const EdgeInsets.only(left: 12),
                child: VynkBackButton(
                  onPressed: () => Navigator.of(context).maybePop(),
                ),
              )
            : null,
        title: AnimatedSwitcher(
          duration: VynkMotion.resolve(context, VynkMotion.normal),
          switchInCurve: VynkMotion.easeOut,
          switchOutCurve: VynkMotion.easeIn,
          transitionBuilder: (child, anim) {
            if (reduce) return child;
            return FadeTransition(
              opacity: anim,
              child: SizeTransition(
                sizeFactor: anim,
                axis: Axis.horizontal,
                axisAlignment: 1.0,
                child: child,
              ),
            );
          },
          child: _searchOpen
              ? TextField(
                  key: const ValueKey('search_field'),
                  controller: _searchController,
                  focusNode: _searchFocus,
                  onChanged: _onSearchQueryChanged,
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
              : Align(
                  key: const ValueKey('title_text'),
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Messages',
                    style: GoogleFonts.outfit(
                      color: VynkColors.textPrimary,
                      fontWeight: FontWeight.w800,
                      fontSize: 22,
                    ),
                  ),
                ),
        ),
        actions: [
          Semantics(
            button: true,
            label: _searchOpen ? 'Close search' : 'Search messages',
            child: IconButton(
              onPressed: _toggleSearch,
              tooltip: _searchOpen ? 'Close search' : 'Search messages',
              icon: VynkMorphIcon(
                icon: _searchOpen ? Icons.close_rounded : Icons.search_rounded,
                color: VynkColors.textPrimary,
                size: 22,
              ),
            ),
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: AnimatedSwitcher(
        duration: VynkMotion.resolve(context, VynkMotion.normal),
        child: _loading
            ? _buildSkeleton()
            : _error != null
                ? _buildError()
                : RefreshIndicator(
                    color: VynkColors.primary,
                    backgroundColor: VynkColors.surface,
                    onRefresh: () => _loadData(silent: true),
                    child: (visible.isEmpty &&
                            extraPeople.isEmpty &&
                            _newUnchattedMatches().isEmpty &&
                            !_searchingPeople)
                        ? _buildEmptyOrSuggestions()
                        : _buildConversationList(visible, extraPeople, reduce),
                  ),
      ),
    );
  }

  Widget _buildSkeleton() {
    return ListView.builder(
      key: const ValueKey('chat_list_skeleton'),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      itemCount: 4,
      itemBuilder: (_, _) => Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: VynkColors.surface,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          children: const [
            VynkSkeletonBox(width: 52, height: 52, borderRadius: 26),
            SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  VynkSkeletonBox(width: 140, height: 16, borderRadius: 6),
                  SizedBox(height: 8),
                  VynkSkeletonBox(
                      width: double.infinity, height: 12, borderRadius: 6),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildError() {
    return Center(
      key: const ValueKey('chat_list_error'),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.wifi_off_rounded,
              color: VynkColors.primary,
              size: 48,
            ),
            const SizedBox(height: 12),
            Text(
              'Could not load conversations',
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
            const SizedBox(height: 18),
            VynkButton(
              label: 'Retry',
              icon: Icons.refresh_rounded,
              width: 150,
              height: 48,
              variant: VynkButtonVariant.secondary,
              onPressed: _loadData,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyOrSuggestions() {
    return ListView(
      key: const ValueKey('chat_list_empty'),
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      children: [
        const SizedBox(height: 36),
        Center(
          child: Column(
            children: [
              Icon(
                _query.isNotEmpty
                    ? Icons.search_off_rounded
                    : Icons.chat_bubble_outline_rounded,
                size: 52,
                color: VynkColors.textMuted,
              ),
              const SizedBox(height: 12),
              Text(
                _query.isNotEmpty
                    ? 'No matching conversations'
                    : 'No conversations yet',
                style: GoogleFonts.outfit(
                  color: VynkColors.textPrimary,
                  fontWeight: FontWeight.w700,
                  fontSize: 18,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                _query.isNotEmpty
                    ? 'Try a different name or personality type.'
                    : 'Start a chat with one of your compatible matches below.',
                textAlign: TextAlign.center,
                style: GoogleFonts.outfit(
                  color: VynkColors.textMuted,
                  fontSize: 13,
                ),
              ),
            ],
          ),
        ),
        if (_query.isEmpty && _archivedIds.isNotEmpty) ...[
          const SizedBox(height: 12),
          Center(
            child: TextButton.icon(
              onPressed: _unarchiveAll,
              icon: const Icon(Icons.unarchive_outlined, size: 17),
              label: Text('Show ${_archivedIds.length} hidden chat${_archivedIds.length == 1 ? '' : 's'}'),
            ),
          ),
        ],
        if (_query.isEmpty && (_mutualMatches.isNotEmpty || _suggestedMatches.isNotEmpty)) ...[
          const SizedBox(height: 28),
          Text(
            _mutualMatches.isNotEmpty
                ? 'Your Matches — Say Hi'
                : 'Start a Conversation',
            style: GoogleFonts.outfit(
              color: VynkColors.textPrimary,
              fontWeight: FontWeight.w800,
              fontSize: 16,
            ),
          ),
          const SizedBox(height: 12),
          ...(_mutualMatches.isNotEmpty ? _mutualMatches : _suggestedMatches)
              .take(6)
              .map(
            (m) => Column(
              children: [
                InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => _openChat(
                    userId: m.matchUserId,
                    name: m.name,
                    mbti: m.mbti,
                    username: m.username,
                    photoVersion: m.photoVersion,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Row(
                      children: [
                        _avatarWithPresence(
                          userId: m.matchUserId,
                          photoVersion: m.photoVersion,
                          name: m.name,
                          isOnline: m.isOnline,
                          radius: 25,
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                m.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.outfit(
                                  color: VynkColors.textPrimary,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 15,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                m.mbti != '----'
                                    ? '${m.compatibilityScore.toInt()}% match · ${m.mbti}'
                                    : '${m.compatibilityScore.toInt()}% compatibility',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.outfit(
                                  color: VynkColors.textSecondary,
                                  fontSize: 12.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        Icon(
                          Icons.chat_bubble_outline_rounded,
                          color: VynkColors.textSecondary,
                          size: 19,
                        ),
                      ],
                    ),
                  ),
                ),
                Divider(
                  height: 1,
                  indent: 64,
                  color: VynkColors.borderSubtle,
                ),
              ],
            ),
          ),
        ] else if (_query.isEmpty) ...[
          const SizedBox(height: 24),
          Center(
            child: VynkButton(
              label: 'Discover Matches',
              icon: Icons.explore_rounded,
              width: 210,
              height: 48,
              onPressed: () => context.go('/home/matches'),
            ),
          ),
        ],
      ],
    );
  }

  List<MatchItem> _newUnchattedMatches() {
    if (_query.trim().isNotEmpty) return const [];
    final convIds = _conversations.map((c) => c.userId).toSet();
    return _mutualMatches
        .where((m) => !convIds.contains(m.matchUserId))
        .toList();
  }

  Widget _avatarWithPresence({
    required String userId,
    required String? photoVersion,
    required String name,
    required bool isOnline,
    double radius = 26,
  }) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        CircleAvatar(
          radius: radius,
          backgroundColor: VynkColors.surfaceLight,
          backgroundImage: CachedNetworkImageProvider(
            VynkImages.userPhoto(
              userId: userId,
              photoVersion: photoVersion,
              fallbackSeed: name,
            ),
          ),
        ),
        if (isOnline)
          Positioned(
            right: -1,
            bottom: -1,
            child: Container(
              width: 13,
              height: 13,
              decoration: BoxDecoration(
                color: VynkColors.success,
                shape: BoxShape.circle,
                border: Border.all(color: VynkColors.surface, width: 2.2),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildNewMatchesStrip(List<MatchItem> newMatches) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14, top: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 2, bottom: 10),
            child: Text(
              'New Matches (${newMatches.length})',
              style: GoogleFonts.outfit(
                color: VynkColors.textSecondary,
                fontSize: 12,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.4,
              ),
            ),
          ),
          SizedBox(
            height: 88,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: newMatches.length,
              separatorBuilder: (_, _) => const SizedBox(width: 14),
              itemBuilder: (_, idx) {
                final m = newMatches[idx];
                return VynkScaleTap(
                  onTap: () => _openChat(
                    userId: m.matchUserId,
                    name: m.name,
                    mbti: m.mbti,
                    username: m.username,
                    photoVersion: m.photoVersion,
                  ),
                  child: SizedBox(
                    width: 64,
                    child: Column(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(2.4),
                          decoration: const BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: VynkColors.heroGradient,
                          ),
                          child: Container(
                            padding: const EdgeInsets.all(2),
                            decoration: BoxDecoration(
                              color: VynkColors.background,
                              shape: BoxShape.circle,
                            ),
                            child: _avatarWithPresence(
                              userId: m.matchUserId,
                              photoVersion: m.photoVersion,
                              name: m.name,
                              isOnline: m.isOnline,
                              radius: 25,
                            ),
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          m.name.split(' ').first,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: GoogleFonts.outfit(
                            color: VynkColors.textPrimary,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildConversationList(
    List<Conversation> visible,
    List<MatchItem> extraPeople,
    bool reduce,
  ) {
    final newMatches = _newUnchattedMatches();
    final hasMatchesHeader = newMatches.isNotEmpty;
    final offset = hasMatchesHeader ? 1 : 0;
    final showPeopleSection = extraPeople.isNotEmpty || _searchingPeople;
    final hiddenCount = _conversations
        .where((c) => _archivedIds.contains(c.userId))
        .length;
    final hasHiddenFooter = hiddenCount > 0;
    final totalCount = offset +
        visible.length +
        (showPeopleSection ? 1 + extraPeople.length : 0) +
        (hasHiddenFooter ? 1 : 0);

    return ListView.builder(
      key: const ValueKey('chat_list_items'),
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.symmetric(vertical: 6),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      itemCount: totalCount,
      itemBuilder: (context, rawIndex) {
        if (hasHiddenFooter && rawIndex == totalCount - 1) {
          return Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
            child: Center(
              child: TextButton.icon(
                onPressed: _unarchiveAll,
                icon: const Icon(Icons.unarchive_outlined, size: 17),
                label: Text('Show $hiddenCount hidden chat${hiddenCount == 1 ? '' : 's'}'),
              ),
            ),
          );
        }
        if (hasMatchesHeader && rawIndex == 0) {
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: _buildNewMatchesStrip(newMatches),
          );
        }
        final index = rawIndex - offset;
        if (index >= visible.length) {
          final sectionIndex = index - visible.length;
          if (sectionIndex == 0) {
            return Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 6),
              child: Row(
                children: [
                  Text(
                    'People on Vynk',
                    style: GoogleFonts.outfit(
                      color: VynkColors.textSecondary,
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                  if (_searchingPeople) ...[
                    const SizedBox(width: 8),
                    const SizedBox(
                      width: 12,
                      height: 12,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  ],
                ],
              ),
            );
          }
          final person = extraPeople[sectionIndex - 1];
          return Column(
            children: [
              InkWell(
                onTap: () => _openChat(
                  userId: person.matchUserId,
                  name: person.name,
                  mbti: person.mbti,
                  username: person.username,
                  photoVersion: person.photoVersion,
                ),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 25,
                        backgroundColor: VynkColors.surfaceLight,
                        backgroundImage: CachedNetworkImageProvider(
                          VynkImages.userPhoto(
                            userId: person.matchUserId,
                            photoVersion: person.photoVersion,
                            fallbackSeed: person.name,
                          ),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              person.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.outfit(
                                color: VynkColors.textPrimary,
                                fontWeight: FontWeight.w700,
                                fontSize: 15,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              person.username != null &&
                                      person.username!.isNotEmpty
                                  ? '@${person.username}'
                                  : '${person.compatibilityScore.toInt()}% match',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.outfit(
                                color: VynkColors.textSecondary,
                                fontSize: 12.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (person.mbti != '----') ...[
                        VynkPersonalityBadge(mbti: person.mbti, fontSize: 10),
                        const SizedBox(width: 10),
                      ],
                      Icon(
                        Icons.chat_bubble_outline_rounded,
                        color: VynkColors.textSecondary,
                        size: 19,
                      ),
                    ],
                  ),
                ),
              ),
              Divider(
                height: 1,
                indent: 84,
                color: VynkColors.borderSubtle,
              ),
            ],
          );
        }

        final chat = visible[index];
        final draft = _drafts[chat.userId];
        final preview = draft != null && draft.isNotEmpty
            ? 'Draft: $draft'
            : (chat.isSender ? 'You: ${chat.lastMessage}' : chat.lastMessage);

        Widget row = Dismissible(
          key: ValueKey('chat_${chat.userId}'),
          direction: DismissDirection.endToStart,
          resizeDuration: VynkMotion.resolve(context, VynkMotion.medium),
          movementDuration: VynkMotion.resolve(context, VynkMotion.normal),
          onDismissed: (_) => _archiveConversation(chat),
          background: Container(
            padding: const EdgeInsets.only(right: 24),
            color: VynkColors.nope.withValues(alpha: 0.14),
            alignment: Alignment.centerRight,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Hide',
                  style: GoogleFonts.outfit(
                    color: VynkColors.nope,
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(width: 8),
                const Icon(
                  Icons.archive_outlined,
                  color: VynkColors.nope,
                  size: 20,
                ),
              ],
            ),
          ),
          child: InkWell(
            onTap: () => _openChat(
              userId: chat.userId,
              name: chat.name,
              mbti: chat.mbti,
              username: chat.username,
              photoVersion: chat.photoVersion,
            ),
            child: Column(
              children: [
                Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 20, vertical: 13),
                  child: Row(
                    children: [
                      _avatarWithPresence(
                        userId: chat.userId,
                        photoVersion: chat.photoVersion,
                        name: chat.name,
                        isOnline: chat.isOnline,
                        radius: 27,
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    chat.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: GoogleFonts.outfit(
                                      color: VynkColors.textPrimary,
                                      fontWeight: chat.unreadCount > 0
                                          ? FontWeight.w800
                                          : FontWeight.w700,
                                      fontSize: 16,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  _formatTimestamp(chat.timestamp),
                                  style: GoogleFonts.outfit(
                                    color: chat.unreadCount > 0
                                        ? VynkColors.primary
                                        : VynkColors.textMuted,
                                    fontWeight: chat.unreadCount > 0
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                    fontSize: 11.5,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    preview,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: GoogleFonts.outfit(
                                      color: draft != null && draft.isNotEmpty
                                          ? VynkColors.primary
                                          : (chat.unreadCount > 0
                                              ? VynkColors.textPrimary
                                              : VynkColors.textSecondary),
                                      fontStyle:
                                          draft != null && draft.isNotEmpty
                                              ? FontStyle.italic
                                              : FontStyle.normal,
                                      fontWeight:
                                          (draft != null && draft.isNotEmpty) ||
                                                  chat.unreadCount > 0
                                              ? FontWeight.w600
                                              : FontWeight.normal,
                                      fontSize: 13.5,
                                    ),
                                  ),
                                ),
                                if (chat.unreadCount > 0) ...[
                                  const SizedBox(width: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 7,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: VynkColors.primary,
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Text(
                                      '${chat.unreadCount}',
                                      style: GoogleFonts.outfit(
                                        color: Colors.white,
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                ] else if (chat.yourTurn) ...[
                                  const SizedBox(width: 8),
                                  Text(
                                    'Your turn',
                                    style: GoogleFonts.outfit(
                                      color: VynkColors.primary,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                Divider(
                  height: 1,
                  indent: 88,
                  endIndent: 20,
                  color: VynkColors.borderSubtle,
                ),
              ],
            ),
          ),
        );

        if (!reduce) {
          row = row
              .animate()
              .fadeIn(
                delay: VynkMotion.staggerDelay(context, index),
                duration: VynkMotion.normal,
                curve: VynkMotion.easeOut,
              )
              .slideY(begin: 0.04, end: 0, curve: VynkMotion.easeOut);
        }
        return row;
      },
    );
  }
}
