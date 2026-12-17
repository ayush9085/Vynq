import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../models/api_models.dart';
import '../../motion.dart';
import '../../services/api_service.dart';
import '../../services/notification_service.dart';
import '../../theme.dart';
import '../../utils/vynk_images.dart';
import '../../widgets/vynk_components.dart';

class ChatScreen extends StatefulWidget {
  final String otherUserId;
  final String otherUserName;
  final String otherUserMbti;
  final String? otherUserUsername;
  final String? otherUserPhotoVersion;

  const ChatScreen({
    super.key,
    required this.otherUserId,
    required this.otherUserName,
    required this.otherUserMbti,
    this.otherUserUsername,
    this.otherUserPhotoVersion,
  });

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _api = ApiService();
  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final FocusNode _inputFocus = FocusNode();

  bool _hasText = false;
  bool _loading = true;
  String? _loadError;
  String? _myUserId;
  String? _resolvedUsername;
  String? _resolvedPhotoVersion;
  Timer? _pollTimer;
  int _loadGeneration = 0;

  List<_UiMessage> _messages = [];
  List<String> _icebreakers = const [
    '💡 Coffee date or late night talk? ☕',
    '🔮 Tell me a deep thought 🌌',
    '🗺️ Dream road trip spot? 🚗',
    '🎵 Song on repeat right now? 🎧',
  ];

  @override
  void initState() {
    super.initState();
    _resolvedUsername = widget.otherUserUsername;
    _resolvedPhotoVersion = widget.otherUserPhotoVersion;
    NotificationService.instance.activeChatUserId = widget.otherUserId;
    _messageController.addListener(_onTextChanged);
    _initChat();
  }

  void _onTextChanged() {
    final next = _messageController.text.trim().isNotEmpty;
    if (next != _hasText) {
      setState(() => _hasText = next);
    }
  }

  @override
  void dispose() {
    if (NotificationService.instance.activeChatUserId == widget.otherUserId) {
      NotificationService.instance.activeChatUserId = null;
    }
    _pollTimer?.cancel();
    _messageController.removeListener(_onTextChanged);
    _messageController.dispose();
    _scrollController.dispose();
    _inputFocus.dispose();
    super.dispose();
  }

  Future<void> _initChat() async {
    _myUserId = await _api.userId();
    await _loadMessages();
    _loadIcebreakers();
    _loadOtherProfileMeta();
    _pollTimer = Timer.periodic(const Duration(seconds: 3), (_) {
      _loadMessages(silent: true);
    });
  }

  Future<void> _loadOtherProfileMeta() async {
    if (_resolvedPhotoVersion != null && _resolvedUsername != null) return;
    try {
      final detail = await _api.getMatchDetail(widget.otherUserId);
      if (!mounted) return;
      setState(() {
        _resolvedUsername ??= detail.username;
        _resolvedPhotoVersion ??= detail.photoVersion;
      });
    } catch (_) {}
  }

  Future<void> _loadIcebreakers() async {
    try {
      final fetched = await _api.getIcebreakers(widget.otherUserId);
      if (mounted && fetched.isNotEmpty) {
        setState(() => _icebreakers = fetched);
      }
    } catch (_) {}
  }

  Future<void> _loadMessages({bool silent = false}) async {
    if (!silent && mounted) {
      setState(() {
        _loading = true;
        _loadError = null;
      });
    }

    final gen = ++_loadGeneration;
    try {
      final serverMsgs = await _api.getConversation(widget.otherUserId);
      if (!mounted || gen != _loadGeneration) return;

      final mapped = serverMsgs.map((m) => _fromServer(m)).toList();
      final pendingOrFailed =
          _messages.where((m) => m.pending || m.failed).toList();
      final merged = [...mapped, ...pendingOrFailed];

      final hadNew = merged.length > _messages.length;
      setState(() {
        _messages = merged;
        _loading = false;
        _loadError = null;
      });
      NotificationService.instance.refreshNow();

      if (hadNew || !silent) {
        _scrollToBottom(immediate: !silent);
      }
    } catch (e) {
      final msg = e.toString().replaceAll('Exception: ', '');
      if (msg.contains('expired session') || msg.contains('401')) {
        _pollTimer?.cancel();
      }
      if (!mounted || silent) return;
      setState(() {
        _loading = false;
        _loadError = msg;
      });
    }
  }

  _UiMessage _fromServer(ChatMessage m) {
    final isMe = _myUserId != null
        ? m.senderId == _myUserId
        : m.receiverId == widget.otherUserId;
    return _UiMessage(
      id: m.id,
      isMe: isMe,
      text: m.content,
      time: _formatMessageTime(m.timestamp),
    );
  }

  String _formatMessageTime(String raw) {
    final dt = DateTime.tryParse(raw)?.toLocal();
    if (dt == null) return raw;
    if (DateTime.now().difference(dt).inSeconds < 45) return 'Just now';
    final hour12 = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
    final min = dt.minute.toString().padLeft(2, '0');
    final period = dt.hour >= 12 ? 'PM' : 'AM';
    return '$hour12:$min $period';
  }

  void _scrollToBottom({bool immediate = false}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) return;
      final target = _scrollController.position.maxScrollExtent;
      if (immediate || VynkMotion.reduceMotion(context)) {
        _scrollController.jumpTo(target);
      } else {
        _scrollController.animateTo(
          target,
          duration: VynkMotion.normal,
          curve: VynkMotion.easeOut,
        );
      }
    });
  }

  Future<void> _sendMessage() async {
    final text = _messageController.text.trim();
    if (text.isEmpty) return;

    HapticFeedback.lightImpact();
    _messageController.clear();
    await _dispatchMessage(text);
  }

  Future<void> _dispatchMessage(String text, {String? replaceLocalId}) async {
    final localId =
        replaceLocalId ?? 'local_${DateTime.now().microsecondsSinceEpoch}';

    setState(() {
      if (replaceLocalId != null) {
        final idx = _messages.indexWhere((m) => m.id == replaceLocalId);
        if (idx != -1) {
          _messages[idx] = _messages[idx].copyWith(
            pending: true,
            failed: false,
            errorText: null,
          );
        }
      } else {
        _messages.add(
          _UiMessage(
            id: localId,
            isMe: true,
            text: text,
            time: 'Sending...',
            pending: true,
          ),
        );
      }
    });
    _scrollToBottom();

    try {
      final sent = await _api.sendMessage(
        receiverId: widget.otherUserId,
        content: text,
      );
      if (!mounted) return;
      _loadGeneration++;
      setState(() {
        final idx = _messages.indexWhere((m) => m.id == localId);
        final alreadySynced = _messages.any((m) => m.id == sent.id);
        final confirmed = _fromServer(sent);
        if (alreadySynced) {
          _messages.removeWhere((m) => m.id == localId);
        } else if (idx != -1) {
          _messages[idx] = confirmed;
        } else {
          _messages.add(confirmed);
        }
      });
    } catch (e) {
      if (!mounted) return;
      final errMsg = e.toString().replaceAll('Exception: ', '');
      setState(() {
        final idx = _messages.indexWhere((m) => m.id == localId);
        if (idx != -1) {
          _messages[idx] = _messages[idx].copyWith(
            pending: false,
            failed: true,
            time: 'Not sent • Tap to retry',
            errorText: errMsg,
          );
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final reduce = VynkMotion.reduceMotion(context);

    return Scaffold(
      backgroundColor: VynkColors.background,
      appBar: AppBar(
        backgroundColor: VynkColors.surface,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        leadingWidth: 60,
        leading: Padding(
          padding: const EdgeInsets.only(left: 10),
          child: VynkBackButton(
            onPressed: () => Navigator.of(context).maybePop(),
          ),
        ),
        titleSpacing: 6,
        title: Row(
          children: [
            CircleAvatar(
              radius: 18,
              backgroundColor: VynkColors.surfaceLight,
              backgroundImage: CachedNetworkImageProvider(
                VynkImages.userPhoto(
                  userId: widget.otherUserId,
                  photoVersion: _resolvedPhotoVersion,
                  fallbackSeed: widget.otherUserName,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.otherUserName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.outfit(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                      fontSize: 16,
                    ),
                  ),
                  Row(
                    children: [
                      Container(
                        width: 7,
                        height: 7,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          color: VynkColors.success,
                        ),
                      ),
                      const SizedBox(width: 5),
                      Flexible(
                        child: Text(
                          _resolvedUsername != null &&
                                  _resolvedUsername!.isNotEmpty
                              ? '@$_resolvedUsername • Connected'
                              : 'Connected',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.outfit(
                            color: VynkColors.textSecondary,
                            fontSize: 11,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            if (widget.otherUserMbti.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(right: 16),
                child: VynkPersonalityBadge(
                  mbti: widget.otherUserMbti,
                  fontSize: 11,
                ),
              ),
          ],
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: AnimatedSwitcher(
                duration: VynkMotion.resolve(context, VynkMotion.normal),
                child: _loading
                    ? _buildMessagesSkeleton()
                    : _loadError != null && _messages.isEmpty
                        ? _buildErrorState()
                        : _messages.isEmpty
                            ? _buildEmptyState()
                            : ListView.builder(
                                key: const ValueKey('chat_messages'),
                                controller: _scrollController,
                                keyboardDismissBehavior:
                                    ScrollViewKeyboardDismissBehavior.onDrag,
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 16, vertical: 14),
                                itemCount: _messages.length,
                                itemBuilder: (context, index) {
                                  final msg = _messages[index];
                                  return _buildBubble(msg, reduce);
                                },
                              ),
              ),
            ),
            // Contextual Icebreaker Quick Chips
            Container(
              height: 48,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              decoration: BoxDecoration(
                color: VynkColors.surface.withValues(alpha: 0.65),
                border: Border(
                  top: BorderSide(
                    color: Colors.white.withValues(alpha: 0.05),
                  ),
                ),
              ),
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: _icebreakers.map(_buildIcebreakerChip).toList(),
              ),
            ),
            // Message Composer
            Container(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
              decoration: BoxDecoration(
                color: VynkColors.surface,
                border: Border(
                  top: BorderSide(
                    color: Colors.white.withValues(alpha: 0.08),
                  ),
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _messageController,
                      focusNode: _inputFocus,
                      textInputAction: TextInputAction.send,
                      style: GoogleFonts.outfit(color: Colors.white, fontSize: 14),
                      decoration: InputDecoration(
                        hintText: 'Type a message...',
                        hintStyle: GoogleFonts.outfit(
                          color: VynkColors.textMuted,
                          fontSize: 14,
                        ),
                        filled: true,
                        fillColor: VynkColors.background,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 12,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                          borderSide: BorderSide(
                            color: Colors.white.withValues(alpha: 0.08),
                          ),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                          borderSide: BorderSide(
                            color: Colors.white.withValues(alpha: 0.08),
                          ),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                          borderSide: const BorderSide(
                            color: VynkColors.primary,
                            width: 1.5,
                          ),
                        ),
                      ),
                      onSubmitted: (_) => _sendMessage(),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Semantics(
                    button: true,
                    enabled: _hasText,
                    label: 'Send message',
                    child: VynkScaleTap(
                      onTap: _hasText ? _sendMessage : null,
                      pressedScale: 0.92,
                      enableHaptic: false,
                      child: AnimatedContainer(
                        duration: VynkMotion.resolve(context, VynkMotion.fast),
                        curve: VynkMotion.easeOut,
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          gradient: _hasText ? VynkColors.heroGradient : null,
                          color: _hasText ? null : VynkColors.surfaceLight,
                          shape: BoxShape.circle,
                          boxShadow: _hasText
                              ? [
                                  BoxShadow(
                                    color: VynkColors.primary
                                        .withValues(alpha: 0.35),
                                    blurRadius: 10,
                                  ),
                                ]
                              : null,
                        ),
                        child: Icon(
                          Icons.send_rounded,
                          color: _hasText
                              ? Colors.white
                              : VynkColors.textMuted,
                          size: 20,
                        ),
                      ),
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

  Widget _buildBubble(_UiMessage msg, bool reduce) {
    final bubble = Align(
      alignment: msg.isMe ? Alignment.centerRight : Alignment.centerLeft,
      child: GestureDetector(
        onTap: msg.failed
            ? () => _dispatchMessage(msg.text, replaceLocalId: msg.id)
            : null,
        child: Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          constraints: BoxConstraints(
            maxWidth: MediaQuery.sizeOf(context).width * 0.76,
          ),
          decoration: BoxDecoration(
            gradient: msg.isMe && !msg.failed ? VynkColors.heroGradient : null,
            color: msg.failed
                ? VynkColors.nope.withValues(alpha: 0.22)
                : (msg.isMe ? null : VynkColors.surfaceLight),
            border: msg.failed
                ? Border.all(color: VynkColors.nope.withValues(alpha: 0.6))
                : null,
            borderRadius: BorderRadius.only(
              topLeft: const Radius.circular(18),
              topRight: const Radius.circular(18),
              bottomLeft: Radius.circular(msg.isMe ? 18 : 4),
              bottomRight: Radius.circular(msg.isMe ? 4 : 18),
            ),
            boxShadow: [
              BoxShadow(
                color: msg.isMe && !msg.failed
                    ? VynkColors.primary.withValues(alpha: 0.22)
                    : Colors.black.withValues(alpha: 0.2),
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment:
                msg.isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start,
            children: [
              Text(
                msg.text,
                style: GoogleFonts.outfit(
                  color: Colors.white,
                  fontSize: 14,
                  height: 1.35,
                ),
              ),
              const SizedBox(height: 4),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (msg.failed) ...[
                    const Icon(
                      Icons.error_outline_rounded,
                      color: VynkColors.nope,
                      size: 12,
                    ),
                    const SizedBox(width: 4),
                  ],
                  Flexible(
                    child: Text(
                      msg.time,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.outfit(
                        color: msg.failed
                            ? VynkColors.nope
                            : Colors.white.withValues(alpha: 0.7),
                        fontSize: 10,
                        fontWeight:
                            msg.failed ? FontWeight.w600 : FontWeight.normal,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );

    if (reduce) return bubble;

    return TweenAnimationBuilder<double>(
      key: ValueKey(msg.id),
      tween: Tween(begin: 0.0, end: 1.0),
      duration: VynkMotion.fast,
      curve: VynkMotion.easeOut,
      builder: (context, t, child) {
        return Opacity(
          opacity: t,
          child: Transform.translate(
            offset: Offset(0, (1 - t) * 8),
            child: child,
          ),
        );
      },
      child: bubble,
    );
  }

  Widget _buildMessagesSkeleton() {
    return ListView(
      key: const ValueKey('chat_skeleton'),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      children: const [
        Align(
          alignment: Alignment.centerLeft,
          child: VynkSkeletonBox(width: 210, height: 56, borderRadius: 18),
        ),
        SizedBox(height: 12),
        Align(
          alignment: Alignment.centerRight,
          child: VynkSkeletonBox(width: 190, height: 52, borderRadius: 18),
        ),
        SizedBox(height: 12),
        Align(
          alignment: Alignment.centerLeft,
          child: VynkSkeletonBox(width: 240, height: 64, borderRadius: 18),
        ),
      ],
    );
  }

  Widget _buildErrorState() {
    return Center(
      key: const ValueKey('chat_error'),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.wifi_off_rounded,
              color: VynkColors.primary,
              size: 44,
            ),
            const SizedBox(height: 12),
            Text(
              'Could not load chat history',
              style: GoogleFonts.outfit(
                color: VynkColors.textPrimary,
                fontWeight: FontWeight.w700,
                fontSize: 16,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              _loadError ?? 'Please check your connection and try again.',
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
              width: 140,
              height: 48,
              variant: VynkButtonVariant.secondary,
              onPressed: _loadMessages,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      key: const ValueKey('chat_empty'),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircleAvatar(
              radius: 34,
              backgroundColor: VynkColors.surfaceLight,
              backgroundImage: CachedNetworkImageProvider(
                VynkImages.userPhoto(
                  userId: widget.otherUserId,
                  photoVersion: _resolvedPhotoVersion,
                  fallbackSeed: widget.otherUserName,
                ),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'Say hello to ${widget.otherUserName}',
              textAlign: TextAlign.center,
              style: GoogleFonts.outfit(
                color: VynkColors.textPrimary,
                fontWeight: FontWeight.w800,
                fontSize: 18,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Pick an icebreaker below or write your own message to start the conversation.',
              textAlign: TextAlign.center,
              style: GoogleFonts.outfit(
                color: VynkColors.textMuted,
                fontSize: 13,
                height: 1.4,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildIcebreakerChip(String text) {
    return VynkScaleTap(
      semanticLabel: 'Use icebreaker: $text',
      onTap: () {
        _messageController.text = text;
        _messageController.selection = TextSelection.fromPosition(
          TextPosition(offset: text.length),
        );
        _inputFocus.requestFocus();
      },
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          color: VynkColors.card,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: VynkColors.accent.withValues(alpha: 0.35)),
        ),
        child: Center(
          child: Text(
            text,
            maxLines: 1,
            softWrap: false,
            style: GoogleFonts.outfit(
              color: VynkColors.accentLight,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}

class _UiMessage {
  final String id;
  final bool isMe;
  final String text;
  final String time;
  final bool pending;
  final bool failed;
  final String? errorText;

  const _UiMessage({
    required this.id,
    required this.isMe,
    required this.text,
    required this.time,
    this.pending = false,
    this.failed = false,
    this.errorText,
  });

  _UiMessage copyWith({
    String? id,
    bool? isMe,
    String? text,
    String? time,
    bool? pending,
    bool? failed,
    String? errorText,
  }) {
    return _UiMessage(
      id: id ?? this.id,
      isMe: isMe ?? this.isMe,
      text: text ?? this.text,
      time: time ?? this.time,
      pending: pending ?? this.pending,
      failed: failed ?? this.failed,
      errorText: errorText ?? this.errorText,
    );
  }
}
