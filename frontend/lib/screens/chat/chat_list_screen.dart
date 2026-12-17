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
  List<MatchItem> _suggestedMatches = [];
  final Set<String> _archivedIds = {};

  bool _loading = true;
  String? _error;

  bool _searchOpen = false;
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocus = FocusNode();
  String _query = '';
  Timer? _pollTimer;

  @override
  void initState() {
    super.initState();
    _loadData();
    _pollTimer = Timer.periodic(const Duration(seconds: 4), (_) {
      _loadData(silent: true);
    });
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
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
      List<MatchItem> matches = [];
      if (convs.isEmpty) {
        try {
          matches = await _api.findMatches();
        } catch (_) {}
      }
      if (!mounted) return;
      setState(() {
        _conversations = convs;
        _suggestedMatches = matches;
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

  void _toggleSearch() {
    HapticFeedback.selectionClick();
    setState(() {
      _searchOpen = !_searchOpen;
      if (!_searchOpen) {
        _searchController.clear();
        _query = '';
        _searchFocus.unfocus();
      } else {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _searchFocus.requestFocus();
        });
      }
    });
  }

  void _archiveConversation(Conversation conv) {
    HapticFeedback.lightImpact();
    setState(() => _archivedIds.add(conv.userId));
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
          },
        ),
      ),
    );
  }

  Future<void> _openChat({
    required String userId,
    required String name,
    required String mbti,
  }) async {
    await context.push('/chat/$userId', extra: {
      'name': name,
      'mbti': mbti,
    });
    if (mounted) {
      _loadData(silent: true);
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
    final reduce = VynkMotion.reduceMotion(context);
    final visible = _conversations
        .where((c) => !_archivedIds.contains(c.userId))
        .where((c) {
      if (_query.trim().isEmpty) return true;
      final q = _query.trim().toLowerCase();
      return c.name.toLowerCase().contains(q) ||
          c.mbti.toLowerCase().contains(q) ||
          c.lastMessage.toLowerCase().contains(q);
    }).toList();

    return Scaffold(
      backgroundColor: VynkColors.background,
      appBar: AppBar(
        backgroundColor: VynkColors.background,
        elevation: 0,
        leadingWidth: 64,
        leading: Padding(
          padding: const EdgeInsets.only(left: 12),
          child: VynkBackButton(
            onPressed: () => Navigator.of(context).maybePop(),
          ),
        ),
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
                  onChanged: (v) => setState(() => _query = v),
                  style: GoogleFonts.outfit(
                    color: VynkColors.textPrimary,
                    fontSize: 15,
                  ),
                  decoration: InputDecoration(
                    hintText: 'Search name, MBTI, message...',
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
                          const BorderSide(color: VynkColors.borderSubtle),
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
                      color: Colors.white,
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
                    child: visible.isEmpty
                        ? _buildEmptyOrSuggestions()
                        : _buildConversationList(visible, reduce),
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
        if (_query.isEmpty && _suggestedMatches.isNotEmpty) ...[
          const SizedBox(height: 28),
          Text(
            'Start a Conversation',
            style: GoogleFonts.outfit(
              color: VynkColors.textPrimary,
              fontWeight: FontWeight.w800,
              fontSize: 16,
            ),
          ),
          const SizedBox(height: 12),
          ..._suggestedMatches.take(6).map(
            (m) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: VynkScaleTap(
                onTap: () => _openChat(
                  userId: m.matchUserId,
                  name: m.name,
                  mbti: m.mbti,
                ),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 14, vertical: 12),
                  decoration: BoxDecoration(
                    color: VynkColors.surface,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: VynkColors.borderSubtle),
                  ),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 22,
                        backgroundColor: VynkColors.surfaceLight,
                        backgroundImage: CachedNetworkImageProvider(
                          VynkImages.profileThumb(m.name),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              m.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.outfit(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                                fontSize: 15,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${m.compatibilityScore.toInt()}% compatibility',
                              style: GoogleFonts.outfit(
                                color: VynkColors.textSecondary,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                      VynkPersonalityBadge(mbti: m.mbti, fontSize: 10),
                      const SizedBox(width: 10),
                      const Icon(
                        Icons.send_rounded,
                        color: VynkColors.primary,
                        size: 18,
                      ),
                    ],
                  ),
                ),
              ),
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

  Widget _buildConversationList(List<Conversation> visible, bool reduce) {
    return ListView.builder(
      key: const ValueKey('chat_list_items'),
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      itemCount: visible.length,
      itemBuilder: (context, index) {
        final chat = visible[index];
        final preview =
            chat.isSender ? 'You: ${chat.lastMessage}' : chat.lastMessage;

        Widget row = Dismissible(
          key: ValueKey('chat_${chat.userId}'),
          direction: DismissDirection.endToStart,
          resizeDuration: VynkMotion.resolve(context, VynkMotion.medium),
          movementDuration: VynkMotion.resolve(context, VynkMotion.normal),
          onDismissed: (_) => _archiveConversation(chat),
          background: Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.only(right: 22),
            decoration: BoxDecoration(
              color: VynkColors.nope.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: VynkColors.nope.withValues(alpha: 0.35),
              ),
            ),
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
          child: VynkScaleTap(
            pressedScale: 0.985,
            semanticLabel: '${chat.name}, ${chat.mbti}, $preview',
            onTap: () => _openChat(
              userId: chat.userId,
              name: chat.name,
              mbti: chat.mbti,
            ),
            child: Container(
              margin: const EdgeInsets.only(bottom: 10),
              decoration: BoxDecoration(
                color: VynkColors.surface,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.06),
                ),
                boxShadow: VynkColors.surfaceShadow(
                  opacity: 0.22,
                  blurRadius: 10,
                  offset: const Offset(0, 3),
                ),
              ),
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 26,
                      backgroundColor: VynkColors.surfaceLight,
                      backgroundImage: CachedNetworkImageProvider(
                        VynkImages.profileThumb(chat.name),
                      ),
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
                                    color: Colors.white,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 16,
                                  ),
                                ),
                              ),
                              if (chat.mbti.isNotEmpty) ...[
                                const SizedBox(width: 8),
                                VynkPersonalityBadge(
                                  mbti: chat.mbti,
                                  fontSize: 10,
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 5),
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  preview,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.outfit(
                                    color: VynkColors.textSecondary,
                                    fontSize: 13,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                _formatTimestamp(chat.timestamp),
                                style: GoogleFonts.outfit(
                                  color: VynkColors.textMuted,
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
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
