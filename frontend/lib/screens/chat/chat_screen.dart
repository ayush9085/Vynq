import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../models/api_models.dart';
import '../../motion.dart';
import '../../services/api_service.dart';
import '../../services/device_security_service.dart';
import '../../services/notification_service.dart';
import '../../services/realtime_service.dart';
import '../../theme.dart';
import '../../utils/vynk_images.dart';
import '../../utils/vynk_time.dart';
import '../../widgets/date_planner_sheets.dart';
import '../../widgets/product_tour_overlay.dart';
import '../../widgets/vynk_components.dart';
import '../../widgets/vynk_photo_gallery.dart';
import 'call_screen.dart';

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
  final _picker = ImagePicker();
  final TextEditingController _messageController = TextEditingController();
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final FocusNode _inputFocus = FocusNode();

  bool _hasText = false;
  bool _loading = true;
  bool _uploadingImage = false;
  bool _uploadingAudio = false;
  bool _recordingVoice = false;
  int _recordSeconds = 0;
  Timer? _recordTimer;
  Timer? _ampTimer;
  Timer? _draftSaveTimer;
  final List<double> _recordAmps = [];
  AudioRecorder? _recorder;
  AudioPlayer? _audioPlayer;
  StreamSubscription<PlayerState>? _playerStateSub;
  StreamSubscription<Duration>? _playerPosSub;
  StreamSubscription<Duration>? _playerDurSub;
  String? _playingAudioId;
  bool _isPlayingAudio = false;
  double _audioSpeed = 1.0;
  Duration _playPos = Duration.zero;
  Duration _playDur = Duration.zero;
  int _disappearHours = 0;
  bool _showScrollDown = false;
  bool _otherTyping = false;
  bool _searching = false;
  String _searchQuery = '';
  String? _loadError;
  String? _myUserId;
  String? _resolvedUsername;
  String? _resolvedPhotoVersion;
  MatchItem? _otherMatchItem;
  _UiMessage? _replyTarget;

  Timer? _pollTimer;
  Timer? _typingIdleTimer;
  Timer? _otherTypingClearTimer;
  StreamSubscription<Map<String, dynamic>>? _wsSub;
  bool _sentTypingTrue = false;
  bool _isMuted = false;
  int _loadGeneration = 0;

  List<_UiMessage> _messages = [];
  List<String> _icebreakers = const [
    '💡 Coffee date or late night talk? ☕',
    '🔮 Tell me a deep thought 🌌',
    '🗺️ Dream road trip spot? 🚗',
    '🎵 Song on repeat right now? 🎧',
  ];

  static const _reactionEmojis = ['❤️', '😂', '🔥', '😮', '😢', '👍'];

  @override
  void initState() {
    super.initState();
    _resolvedUsername = widget.otherUserUsername;
    _resolvedPhotoVersion = widget.otherUserPhotoVersion;
    NotificationService.instance.activeChatUserId = widget.otherUserId;
    RealtimeService.instance.setPresenceState(
      foreground: true,
      activeChatUserId: widget.otherUserId,
    );
    _messageController.addListener(_onTextChanged);
    _scrollController.addListener(_onChatScroll);
    _wsSub = RealtimeService.instance.events.listen(_handleRealtimeEvent);
    _loadMuteStatus();
    _initChat();
  }

  Future<void> _loadMuteStatus() async {
    final muted =
        await DeviceSecurityService.instance.isUserMuted(widget.otherUserId);
    if (mounted) setState(() => _isMuted = muted);
  }

  void _onChatScroll() {
    if (!_scrollController.hasClients) return;
    final max = _scrollController.position.maxScrollExtent;
    final away = (max - _scrollController.offset) > 260;
    if (away != _showScrollDown && mounted) {
      setState(() => _showScrollDown = away);
    }
  }

  void _onTextChanged() {
    final next = _messageController.text.trim().isNotEmpty;
    if (next != _hasText) {
      setState(() => _hasText = next);
    }
    _scheduleDraftSave(_messageController.text);

    if (next) {
      if (!_sentTypingTrue) {
        _sentTypingTrue = true;
        RealtimeService.instance.sendTyping(widget.otherUserId, true);
      }
      _typingIdleTimer?.cancel();
      _typingIdleTimer = Timer(const Duration(seconds: 2), () {
        if (_sentTypingTrue) {
          _sentTypingTrue = false;
          RealtimeService.instance.sendTyping(widget.otherUserId, false);
        }
      });
    } else if (_sentTypingTrue) {
      _sentTypingTrue = false;
      _typingIdleTimer?.cancel();
      RealtimeService.instance.sendTyping(widget.otherUserId, false);
    }
  }

  @override
  void dispose() {
    if (NotificationService.instance.activeChatUserId == widget.otherUserId) {
      NotificationService.instance.activeChatUserId = null;
      RealtimeService.instance.setPresenceState(clearActiveChat: true);
    }
    if (_sentTypingTrue) {
      RealtimeService.instance.sendTyping(widget.otherUserId, false);
    }
    _wsSub?.cancel();
    _pollTimer?.cancel();
    _typingIdleTimer?.cancel();
    _otherTypingClearTimer?.cancel();
    _recordTimer?.cancel();
    _ampTimer?.cancel();
    _draftSaveTimer?.cancel();
    _persistDraft(_messageController.text);
    _playerStateSub?.cancel();
    _playerPosSub?.cancel();
    _playerDurSub?.cancel();
    try {
      _recorder?.dispose();
    } catch (_) {}
    try {
      _audioPlayer?.dispose();
    } catch (_) {}
    _messageController.removeListener(_onTextChanged);
    _scrollController.removeListener(_onChatScroll);
    _messageController.dispose();
    _searchController.dispose();
    _scrollController.dispose();
    _inputFocus.dispose();
    super.dispose();
  }

  Future<void> _initChat() async {
    unawaited(_restoreDraft());
    _myUserId = await _api.userId();
    await _loadMessages();
    _loadIcebreakers();
    _loadOtherProfileMeta();
    // Resilient HTTP fallback poll (WebSocket handles live <100ms delivery).
    _pollTimer = Timer.periodic(const Duration(seconds: 6), (_) {
      _loadMessages(silent: true);
    });
  }

  void _handleRealtimeEvent(Map<String, dynamic> event) {
    if (!mounted) return;
    final type = event['type'];
    if (type == 'message') {
      final raw = event['data'];
      if (raw is! Map<String, dynamic>) return;
      final msg = ChatMessage.fromJson(raw);
      if (msg.senderId != widget.otherUserId &&
          msg.receiverId != widget.otherUserId) {
        return;
      }
      final uiMsg = _fromServer(msg);
      if (_messages.any((m) => m.id == uiMsg.id)) return;
      setState(() {
        _otherTyping = false;
        _messages = [..._messages, uiMsg];
      });
      _scrollToBottom();
      if (msg.senderId == widget.otherUserId) {
        RealtimeService.instance.sendReadReceipt(widget.otherUserId);
      }
    } else if (type == 'typing') {
      if (event['sender_id'] == widget.otherUserId) {
        final isTyping = event['is_typing'] == true;
        _otherTypingClearTimer?.cancel();
        setState(() => _otherTyping = isTyping);
        if (isTyping) {
          _otherTypingClearTimer = Timer(const Duration(seconds: 4), () {
            if (mounted) setState(() => _otherTyping = false);
          });
        }
      }
    } else if (type == 'read_receipt') {
      if (event['reader_id'] == widget.otherUserId) {
        setState(() {
          _messages = _messages
              .map((m) => m.isMe ? m.copyWith(read: true) : m)
              .toList();
        });
      }
    } else if (type == 'reaction') {
      final mid = event['message_id'] as String?;
      final rawReactions = (event['reactions'] as List?) ?? const [];
      if (mid == null) return;
      final parsed = rawReactions
          .whereType<Map>()
          .map((e) => e.map((k, v) => MapEntry(k.toString(), v.toString())))
          .toList();
      setState(() {
        final idx = _messages.indexWhere((m) => m.id == mid);
        if (idx != -1) {
          _messages[idx] = _messages[idx].copyWith(reactions: parsed);
        }
      });
    } else if (type == 'message_edited') {
      final mid = event['message_id'] as String?;
      final content = event['content'] as String?;
      if (mid == null || content == null) return;
      setState(() {
        final idx = _messages.indexWhere((m) => m.id == mid);
        if (idx != -1) {
          _messages[idx] = _messages[idx].copyWith(text: content, edited: true);
        }
      });
    } else if (type == 'message_deleted') {
      final mid = event['message_id'] as String?;
      if (mid == null) return;
      setState(() {
        _messages = _messages.where((m) => m.id != mid).toList();
      });
    } else if (type == 'message_pinned') {
      final mid = event['message_id'] as String?;
      final pinned = event['pinned'] == true;
      if (mid == null) return;
      setState(() {
        final idx = _messages.indexWhere((m) => m.id == mid);
        if (idx != -1) {
          _messages[idx] = _messages[idx].copyWith(pinned: pinned);
        }
      });
    } else if (type == 'message_viewed_once') {
      final mid = event['message_id'] as String?;
      if (mid == null) return;
      setState(() {
        final idx = _messages.indexWhere((m) => m.id == mid);
        if (idx != -1) {
          _messages[idx] = _messages[idx].copyWith(viewedOnce: true);
        }
      });
    } else if (type == 'message_meta_updated') {
      final mid = event['message_id'] as String?;
      final rawMeta = event['meta'];
      if (mid == null || rawMeta is! Map<String, dynamic>) return;
      setState(() {
        final idx = _messages.indexWhere((m) => m.id == mid);
        if (idx != -1) {
          _messages[idx] = _messages[idx].copyWith(meta: rawMeta);
        }
      });
    } else if (type == 'match_removed') {
      if (event['user_id'] == widget.otherUserId) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${widget.otherUserName} unmatched.')),
        );
        Navigator.of(context).maybePop();
      }
    }
  }

  Future<void> _loadOtherProfileMeta() async {
    try {
      final results = await Future.wait<dynamic>([
        _api.getMatchDetail(widget.otherUserId),
        _api.getDisappearTimer(widget.otherUserId),
      ]);
      if (!mounted) return;
      final detail = results[0] as MatchItem;
      final hours = results[1] as int;
      setState(() {
        _otherMatchItem = detail;
        _resolvedUsername ??= detail.username;
        _resolvedPhotoVersion ??= detail.photoVersion;
        _disappearHours = hours;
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
      rawTimestamp: m.timestamp,
      read: m.read,
      imageId: m.imageId,
      audioId: m.audioId,
      audioDurationMs: m.audioDurationMs,
      replyTo: m.replyTo,
      reactions: m.reactions,
      edited: m.edited,
      pinned: m.pinned,
      viewOnce: m.viewOnce,
      viewedOnce: m.viewedOnce,
      meta: m.meta,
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

  String get _draftKey => 'vynk_draft_${widget.otherUserId}';

  Future<void> _restoreDraft() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(_draftKey);
      if (!mounted || saved == null || saved.trim().isEmpty) return;
      if (_messageController.text.isEmpty) {
        _messageController.text = saved;
        _messageController.selection = TextSelection.fromPosition(
          TextPosition(offset: saved.length),
        );
      }
    } catch (_) {}
  }

  void _scheduleDraftSave(String text) {
    _draftSaveTimer?.cancel();
    _draftSaveTimer = Timer(
      const Duration(milliseconds: 220),
      () => _persistDraft(text),
    );
  }

  Future<void> _persistDraft(String raw) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final trimmed = raw.trim();
      if (trimmed.isEmpty) {
        await prefs.remove(_draftKey);
      } else {
        await prefs.setString(_draftKey, raw);
      }
    } catch (_) {}
  }

  Future<void> _sendMessage({
    String? imageId,
    String? audioId,
    int? audioDurationMs,
    bool viewOnce = false,
    Map<String, dynamic>? meta,
    String? overrideText,
  }) async {
    final text = overrideText ?? _messageController.text.trim();
    if (text.isEmpty && imageId == null && audioId == null && meta == null) return;

    HapticFeedback.lightImpact();
    final reply = _replyTarget;
    if (overrideText == null) {
      _messageController.clear();
      _draftSaveTimer?.cancel();
      unawaited(_persistDraft(''));
    }
    if (reply != null) {
      setState(() => _replyTarget = null);
    }
    await _dispatchMessage(
      text,
      imageId: imageId,
      audioId: audioId,
      audioDurationMs: audioDurationMs,
      viewOnce: viewOnce,
      meta: meta,
      replyToId: reply?.id,
      replyPreview: reply == null
          ? null
          : {
              'message_id': reply.id,
              'sender_name': reply.isMe ? 'You' : widget.otherUserName,
              'content': reply.text.isNotEmpty
                  ? reply.text
                  : (reply.audioId != null ? '🎤 Voice note' : '📷 Photo'),
            },
    );
  }

  Future<void> _startVoiceRecording() async {
    if (_recordingVoice || _uploadingAudio) return;
    try {
      final recorder = _recorder ??= AudioRecorder();
      final permitted = await recorder.hasPermission();
      if (!permitted) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Microphone permission is required for voice notes.')),
        );
        return;
      }

      String path = '';
      if (!kIsWeb) {
        final dir = await getTemporaryDirectory();
        path = '${dir.path}/vynk_voice_${DateTime.now().millisecondsSinceEpoch}.m4a';
      }

      await recorder.start(
        RecordConfig(
          encoder: kIsWeb ? AudioEncoder.opus : AudioEncoder.aacLc,
          bitRate: 96000,
          sampleRate: 44100,
        ),
        path: path,
      );
      HapticFeedback.mediumImpact();
      _recordTimer?.cancel();
      _ampTimer?.cancel();
      _recordAmps.clear();
      setState(() {
        _recordingVoice = true;
        _recordSeconds = 0;
      });
      _ampTimer = Timer.periodic(const Duration(milliseconds: 110), (_) async {
        if (!_recordingVoice || !mounted) return;
        try {
          final amp = await _recorder?.getAmplitude();
          final db = amp?.current ?? -45.0;
          final norm = ((db + 55.0) / 52.0).clamp(0.15, 1.0);
          if (mounted) {
            setState(() => _recordAmps.add(norm));
          }
        } catch (_) {}
      });
      _recordTimer = Timer.periodic(const Duration(seconds: 1), (t) {
        if (!mounted) {
          t.cancel();
          return;
        }
        setState(() => _recordSeconds++);
        if (_recordSeconds >= 120) {
          _stopAndSendVoice();
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _recordingVoice = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    }
  }

  Future<void> _cancelVoiceRecording() async {
    _recordTimer?.cancel();
    _ampTimer?.cancel();
    _recordAmps.clear();
    try {
      await _recorder?.cancel();
    } catch (_) {}
    if (mounted) {
      setState(() {
        _recordingVoice = false;
        _recordSeconds = 0;
      });
    }
  }

  List<double> _resampleWaveform(List<double> raw, {int targetCount = 24}) {
    if (raw.isEmpty) {
      return List<double>.filled(targetCount, 0.35);
    }
    if (raw.length == targetCount) return List<double>.from(raw);
    final out = <double>[];
    for (var i = 0; i < targetCount; i++) {
      final start = (i * raw.length) ~/ targetCount;
      final end = (((i + 1) * raw.length) ~/ targetCount).clamp(start + 1, raw.length);
      var sum = 0.0;
      for (var j = start; j < end; j++) {
        sum += raw[j];
      }
      out.add((sum / (end - start)).clamp(0.15, 1.0));
    }
    return out;
  }

  Future<void> _stopAndSendVoice() async {
    _recordTimer?.cancel();
    _ampTimer?.cancel();
    final durationMs = (_recordSeconds * 1000).clamp(500, 120000);
    final bars = _resampleWaveform(_recordAmps);
    _recordAmps.clear();
    setState(() {
      _recordingVoice = false;
      _uploadingAudio = true;
    });
    try {
      final path = await _recorder?.stop();
      if (path == null || path.isEmpty) {
        if (mounted) setState(() => _uploadingAudio = false);
        return;
      }
      Uint8List bytes;
      String ct;
      if (kIsWeb) {
        final resp = await http.get(Uri.parse(path));
        bytes = resp.bodyBytes;
        ct = 'audio/webm';
      } else {
        bytes = await XFile(path).readAsBytes();
        ct = 'audio/mp4';
      }
      if (bytes.lengthInBytes < 64) {
        if (mounted) setState(() => _uploadingAudio = false);
        return;
      }
      final audioId = await _api.uploadChatAudio(
        bytes,
        contentType: ct,
        durationMs: durationMs,
      );
      if (!mounted) return;
      setState(() => _uploadingAudio = false);
      await _sendMessage(
        audioId: audioId,
        audioDurationMs: durationMs,
        meta: {'type': 'voice_note', 'waveform': bars},
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _uploadingAudio = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    }
  }

  Future<void> _togglePlayAudio(_UiMessage msg) async {
    final audioId = msg.audioId;
    if (audioId == null) return;
    HapticFeedback.selectionClick();
    final player = _ensureAudioPlayer();
    if (_playingAudioId == audioId && _isPlayingAudio) {
      await player.pause();
      return;
    }
    if (_playingAudioId == audioId && !_isPlayingAudio) {
      await player.setPlaybackRate(_audioSpeed);
      await player.resume();
      return;
    }
    setState(() {
      _playingAudioId = audioId;
      _playPos = Duration.zero;
      _playDur = Duration(milliseconds: msg.audioDurationMs ?? 0);
    });
    await player.stop();
    await player.setPlaybackRate(_audioSpeed);
    await player.play(UrlSource(VynkImages.chatAudioUrl(audioId)));
  }

  Future<void> _cycleAudioSpeed() async {
    HapticFeedback.selectionClick();
    final next = _audioSpeed == 1.0
        ? 1.5
        : (_audioSpeed == 1.5 ? 2.0 : 1.0);
    setState(() => _audioSpeed = next);
    if (_audioPlayer != null) {
      try {
        await _audioPlayer!.setPlaybackRate(next);
      } catch (_) {}
    }
  }

  AudioPlayer _ensureAudioPlayer() {
    if (_audioPlayer != null) return _audioPlayer!;
    final p = AudioPlayer();
    _audioPlayer = p;
    _playerStateSub = p.onPlayerStateChanged.listen((state) {
      if (!mounted) return;
      setState(() {
        _isPlayingAudio = state == PlayerState.playing;
        if (state == PlayerState.completed) {
          _playPos = Duration.zero;
          _isPlayingAudio = false;
        }
      });
    });
    _playerPosSub = p.onPositionChanged.listen((pos) {
      if (mounted) setState(() => _playPos = pos);
    });
    _playerDurSub = p.onDurationChanged.listen((dur) {
      if (mounted && dur.inMilliseconds > 0) setState(() => _playDur = dur);
    });
    return p;
  }

  void _startCall(bool isVideo) {
    HapticFeedback.mediumImpact();
    final meta = _otherMatchItem;
    if (meta != null) {
      if (isVideo && !meta.allowVideoCalls) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '${widget.otherUserName} has turned off video calls in settings.',
            ),
          ),
        );
        return;
      }
      if (!isVideo && !meta.allowVoiceCalls) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '${widget.otherUserName} has turned off voice calls in settings.',
            ),
          ),
        );
        return;
      }
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => VynkCallScreen(
          otherUserId: widget.otherUserId,
          otherUserName: widget.otherUserName,
          otherUserPhotoVersion: _resolvedPhotoVersion,
          callId: 'call_${DateTime.now().microsecondsSinceEpoch}',
          isVideo: isVideo,
          isIncoming: false,
        ),
      ),
    );
  }

  Future<void> _pickAndSendPhoto(
    ImageSource source, {
    bool viewOnce = false,
  }) async {
    try {
      final picked = await _picker.pickImage(
        source: source,
        maxWidth: 960,
        maxHeight: 960,
        imageQuality: 78,
      );
      if (picked == null) return;
      final bytes = await picked.readAsBytes();
      if (!mounted) return;
      if (bytes.lengthInBytes > 1500000) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Image is too large (max 1.5 MB).')),
        );
        return;
      }
      final nameLower = picked.name.toLowerCase();
      final ct = nameLower.endsWith('.png')
          ? 'image/png'
          : nameLower.endsWith('.webp')
              ? 'image/webp'
              : 'image/jpeg';

      setState(() => _uploadingImage = true);
      final imageId = await _api.uploadChatImage(bytes, contentType: ct);
      if (!mounted) return;
      setState(() => _uploadingImage = false);
      await _sendMessage(imageId: imageId, viewOnce: viewOnce);
    } catch (e) {
      if (!mounted) return;
      setState(() => _uploadingImage = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceAll('Exception: ', ''))),
      );
    }
  }

  void _showPhotoSourceSheet() {
    var viewOnce = false;
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  value: viewOnce,
                  onChanged: (v) => setSheetState(() => viewOnce = v),
                  title: Text(
                    'View Once Photo',
                    style: GoogleFonts.outfit(
                      color: VynkColors.textPrimary,
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                    ),
                  ),
                  subtitle: Text(
                    'Disappears immediately after opening',
                    style: GoogleFonts.outfit(
                      color: VynkColors.textMuted,
                      fontSize: 12,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: VynkButton(
                        label: 'Gallery',
                        icon: Icons.photo_library_rounded,
                        height: 48,
                        variant: VynkButtonVariant.secondary,
                        onPressed: () {
                          Navigator.pop(ctx);
                          _pickAndSendPhoto(
                            ImageSource.gallery,
                            viewOnce: viewOnce,
                          );
                        },
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: VynkButton(
                        label: 'Camera',
                        icon: Icons.camera_alt_rounded,
                        height: 48,
                        variant: VynkButtonVariant.secondary,
                        onPressed: () {
                          Navigator.pop(ctx);
                          _pickAndSendPhoto(
                            ImageSource.camera,
                            viewOnce: viewOnce,
                          );
                        },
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
  }

  Future<void> _dispatchMessage(
    String text, {
    String? replaceLocalId,
    String? imageId,
    String? audioId,
    int? audioDurationMs,
    bool viewOnce = false,
    Map<String, dynamic>? meta,
    String? replyToId,
    Map<String, dynamic>? replyPreview,
  }) async {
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
            rawTimestamp: DateTime.now().toUtc().toIso8601String(),
            pending: true,
            imageId: imageId,
            audioId: audioId,
            audioDurationMs: audioDurationMs,
            viewOnce: viewOnce,
            meta: meta,
            replyTo: replyPreview,
          ),
        );
      }
    });
    _scrollToBottom();

    try {
      final sent = await _api.sendMessage(
        receiverId: widget.otherUserId,
        content: text,
        imageId: imageId,
        audioId: audioId,
        audioDurationMs: audioDurationMs,
        replyToId: replyToId,
        viewOnce: viewOnce,
        meta: meta,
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

  Future<void> _react(_UiMessage msg, String emoji) async {
    if (msg.pending || msg.failed) return;
    HapticFeedback.selectionClick();
    try {
      final updated = await _api.reactToMessage(msg.id, emoji);
      if (!mounted) return;
      setState(() {
        final idx = _messages.indexWhere((m) => m.id == msg.id);
        if (idx != -1) {
          _messages[idx] = _messages[idx].copyWith(reactions: updated);
        }
      });
    } catch (_) {}
  }

  void _openBubbleActions(_UiMessage msg) {
    if (msg.pending || msg.failed) return;
    HapticFeedback.mediumImpact();
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: _reactionEmojis.map((emoji) {
                  return VynkScaleTap(
                    onTap: () {
                      Navigator.pop(ctx);
                      _react(msg, emoji);
                    },
                    child: Container(
                      width: 46,
                      height: 46,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: VynkColors.surfaceLight,
                        shape: BoxShape.circle,
                        border: Border.all(color: VynkColors.borderSubtle),
                      ),
                      child: Text(emoji, style: const TextStyle(fontSize: 22)),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 16),
              VynkButton(
                label: 'Reply to Message',
                icon: Icons.reply_rounded,
                height: 48,
                variant: VynkButtonVariant.secondary,
                onPressed: () {
                  Navigator.pop(ctx);
                  setState(() => _replyTarget = msg);
                  _inputFocus.requestFocus();
                },
              ),
              const SizedBox(height: 10),
              VynkButton(
                label: msg.pinned ? 'Unpin Message' : 'Pin Message',
                icon: msg.pinned
                    ? Icons.push_pin_rounded
                    : Icons.push_pin_outlined,
                height: 46,
                variant: VynkButtonVariant.outline,
                onPressed: () {
                  Navigator.pop(ctx);
                  _togglePin(msg);
                },
              ),
              if (msg.isMe && !msg.viewOnce && msg.meta == null) ...[
                if (msg.text.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  VynkButton(
                    label: 'Edit Message',
                    icon: Icons.edit_outlined,
                    height: 46,
                    variant: VynkButtonVariant.outline,
                    onPressed: () {
                      Navigator.pop(ctx);
                      _openEditMessageDialog(msg);
                    },
                  ),
                ],
                const SizedBox(height: 10),
                VynkButton(
                  label: 'Unsend Message',
                  icon: Icons.delete_outline_rounded,
                  height: 46,
                  variant: VynkButtonVariant.text,
                  onPressed: () {
                    Navigator.pop(ctx);
                    _unsendMessage(msg);
                  },
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _togglePin(_UiMessage msg) async {
    try {
      final pinned = await _api.togglePinMessage(msg.id);
      if (!mounted) return;
      setState(() {
        final idx = _messages.indexWhere((m) => m.id == msg.id);
        if (idx != -1) {
          _messages[idx] = _messages[idx].copyWith(pinned: pinned);
        }
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    }
  }

  Future<void> _unsendMessage(_UiMessage msg) async {
    try {
      await _api.deleteMessage(msg.id);
      if (!mounted) return;
      setState(() {
        _messages = _messages.where((m) => m.id != msg.id).toList();
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    }
  }

  Future<void> _openEditMessageDialog(_UiMessage msg) async {
    final ctrl = TextEditingController(text: msg.text);
    final updated = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          'Edit Message',
          style: GoogleFonts.outfit(
            color: VynkColors.textPrimary,
            fontWeight: FontWeight.w800,
          ),
        ),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          maxLines: 3,
          style: TextStyle(color: VynkColors.textPrimary),
          decoration: const InputDecoration(hintText: 'Update message...'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (updated == null || updated.isEmpty || updated == msg.text) return;
    try {
      await _api.editMessage(msg.id, updated);
      if (!mounted) return;
      setState(() {
        final idx = _messages.indexWhere((m) => m.id == msg.id);
        if (idx != -1) {
          _messages[idx] =
              _messages[idx].copyWith(text: updated, edited: true);
        }
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    }
  }

  Future<void> _voteGame(_UiMessage msg, String choice) async {
    try {
      final newMeta = await _api.voteChatGame(msg.id, choice);
      if (!mounted) return;
      setState(() {
        final idx = _messages.indexWhere((m) => m.id == msg.id);
        if (idx != -1) {
          _messages[idx] = _messages[idx].copyWith(meta: newMeta);
        }
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    }
  }

  Future<void> _openViewOncePhoto(_UiMessage msg, String imageUrl) async {
    await DeviceSecurityService.instance.pushEphemeralSecure();
    try {
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        barrierColor: Colors.black87,
        builder: (ctx) => GestureDetector(
          onTap: () => Navigator.pop(ctx),
          child: Dialog(
            backgroundColor: Colors.transparent,
            insetPadding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.black87,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: VynkColors.success.withValues(alpha: 0.45),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.verified_user_rounded,
                        color: VynkColors.success,
                        size: 14,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'View Once · Screenshots blocked',
                        style: GoogleFonts.outfit(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(18),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxHeight: MediaQuery.sizeOf(context).height * 0.68,
                    ),
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        CachedNetworkImage(
                          imageUrl: imageUrl,
                          fit: BoxFit.contain,
                        ),
                        IgnorePointer(
                          child: Transform.rotate(
                            angle: -0.35,
                            child: Text(
                              'VYNK · PROTECTED VIEW',
                              style: GoogleFonts.outfit(
                                color: Colors.white.withValues(alpha: 0.16),
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 2.0,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    } finally {
      await DeviceSecurityService.instance.popEphemeralSecure();
    }
    try {
      await _api.markViewOnceOpened(msg.id);
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      final idx = _messages.indexWhere((m) => m.id == msg.id);
      if (idx != -1) {
        _messages[idx] = _messages[idx].copyWith(viewedOnce: true);
      }
    });
  }

  Future<void> _confirmUnmatch() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          'Unmatch ${widget.otherUserName}?',
          style: GoogleFonts.outfit(
            color: VynkColors.textPrimary,
            fontWeight: FontWeight.w800,
          ),
        ),
        content: Text(
          'You will no longer see each other in matches or conversations.',
          style: GoogleFonts.outfit(color: VynkColors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text(
              'Unmatch',
              style: TextStyle(color: VynkColors.nope),
            ),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await _api.unmatchUser(widget.otherUserId);
      if (!mounted) return;
      Navigator.of(context).maybePop();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    }
  }

  Future<void> _openMuteSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Mute ${widget.otherUserName}',
                style: GoogleFonts.outfit(
                  color: VynkColors.textPrimary,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Silence alerts & sounds for this chat without blocking or unmatching.',
                style: GoogleFonts.outfit(
                  color: VynkColors.textSecondary,
                  fontSize: 12.5,
                ),
              ),
              const SizedBox(height: 12),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.schedule_rounded),
                title: Text('Mute for 1 hour',
                    style: GoogleFonts.outfit(color: VynkColors.textPrimary)),
                onTap: () async {
                  await DeviceSecurityService.instance.setUserMuted(
                    widget.otherUserId,
                    const Duration(hours: 1),
                  );
                  if (mounted) setState(() => _isMuted = true);
                  if (ctx.mounted) Navigator.pop(ctx);
                },
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.bedtime_outlined),
                title: Text('Mute for 8 hours',
                    style: GoogleFonts.outfit(color: VynkColors.textPrimary)),
                onTap: () async {
                  await DeviceSecurityService.instance.setUserMuted(
                    widget.otherUserId,
                    const Duration(hours: 8),
                  );
                  if (mounted) setState(() => _isMuted = true);
                  if (ctx.mounted) Navigator.pop(ctx);
                },
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.notifications_off_outlined),
                title: Text('Mute always',
                    style: GoogleFonts.outfit(color: VynkColors.textPrimary)),
                onTap: () async {
                  await DeviceSecurityService.instance
                      .setUserMuted(widget.otherUserId, null);
                  if (mounted) setState(() => _isMuted = true);
                  if (ctx.mounted) Navigator.pop(ctx);
                },
              ),
              if (_isMuted)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(
                    Icons.notifications_active_outlined,
                    color: VynkColors.success,
                  ),
                  title: Text('Unmute notifications',
                      style: GoogleFonts.outfit(
                        color: VynkColors.success,
                        fontWeight: FontWeight.w700,
                      )),
                  onTap: () async {
                    await DeviceSecurityService.instance.setUserMuted(
                      widget.otherUserId,
                      Duration.zero,
                    );
                    if (mounted) setState(() => _isMuted = false);
                    if (ctx.mounted) Navigator.pop(ctx);
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openChatVaultSheet() async {
    final photos = _messages
        .where((m) =>
            m.imageId != null && m.imageId!.isNotEmpty && !m.viewOnce)
        .toList()
        .reversed
        .toList();
    final voices = _messages
        .where((m) => m.audioId != null && m.audioId!.isNotEmpty)
        .toList()
        .reversed
        .toList();
    final urlRegex = RegExp(r'https?://[^\s]+', caseSensitive: false);
    final linkItems = <({String label, String url, String subtitle})>[];
    for (final m in _messages.reversed) {
      if (m.meta?['type'] == 'date_invite') {
        final rawPlace = m.meta?['place'];
        final place = rawPlace is Map
            ? (rawPlace['place_name'] ?? '').toString()
            : (rawPlace ?? '').toString();
        final schedRaw = (m.meta?['scheduled_at'] ?? '').toString();
        final schedDt = DateTime.tryParse(schedRaw);
        final time = schedDt != null
            ? formatDatePlanDateTime(schedDt)
            : (m.meta?['time'] ?? '').toString();
        linkItems.add((
          label: 'Date Plan: ${place.isNotEmpty ? place : (m.meta?['activity'] ?? m.meta?['title'] ?? 'Meetup')}',
          url: rawPlace is Map ? (rawPlace['maps_url'] ?? '').toString() : '',
          subtitle: [place, time].where((s) => s.isNotEmpty).join(' · '),
        ));
      }
      for (final match in urlRegex.allMatches(m.text)) {
        final url = match.group(0) ?? '';
        if (url.isNotEmpty) {
          linkItems.add((
            label: url,
            url: url,
            subtitle: m.isMe ? 'Sent by you' : widget.otherUserName,
          ));
        }
      }
    }

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => DefaultTabController(
        length: 3,
        child: SafeArea(
          child: SizedBox(
            height: MediaQuery.sizeOf(ctx).height * 0.65,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 14, 16, 4),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Media & Shared Vault',
                          style: GoogleFonts.outfit(
                            color: VynkColors.textPrimary,
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.pop(ctx),
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ],
                  ),
                ),
                TabBar(
                  labelColor: VynkColors.primary,
                  unselectedLabelColor: VynkColors.textMuted,
                  indicatorColor: VynkColors.primary,
                  tabs: [
                    Tab(text: 'Photos (${photos.length})'),
                    Tab(text: 'Voice (${voices.length})'),
                    Tab(text: 'Links & Dates (${linkItems.length})'),
                  ],
                ),
                Expanded(
                  child: TabBarView(
                    children: [
                      photos.isEmpty
                          ? Center(
                              child: Text(
                                'No shared photos yet.',
                                style: GoogleFonts.outfit(
                                    color: VynkColors.textMuted),
                              ),
                            )
                          : GridView.builder(
                              padding: const EdgeInsets.all(14),
                              itemCount: photos.length,
                              gridDelegate:
                                  const SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: 3,
                                crossAxisSpacing: 8,
                                mainAxisSpacing: 8,
                              ),
                              itemBuilder: (_, idx) {
                                final urls = photos
                                    .map((p) => VynkImages.chatImageUrl(p.imageId!))
                                    .toList();
                                return GestureDetector(
                                  onTap: () => VynkPhotoGalleryScreen.open(
                                    ctx,
                                    urls: urls,
                                    initialIndex: idx,
                                    title: '${widget.otherUserName} · Media',
                                    protectScreen: DeviceSecurityService
                                        .instance.globalProtectionEnabled.value,
                                  ),
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(10),
                                    child: CachedNetworkImage(
                                      imageUrl: urls[idx],
                                      fit: BoxFit.cover,
                                    ),
                                  ),
                                );
                              },
                            ),
                      voices.isEmpty
                          ? Center(
                              child: Text(
                                'No voice notes yet.',
                                style: GoogleFonts.outfit(
                                    color: VynkColors.textMuted),
                              ),
                            )
                          : ListView.separated(
                              padding: const EdgeInsets.all(16),
                              itemCount: voices.length,
                              separatorBuilder: (_, _) =>
                                  const Divider(height: 1),
                              itemBuilder: (_, idx) {
                                final v = voices[idx];
                                final dur = v.audioDurationMs != null
                                    ? '${(v.audioDurationMs! / 1000).round()}s'
                                    : 'Voice note';
                                return ListTile(
                                  contentPadding: EdgeInsets.zero,
                                  leading: const Icon(
                                    Icons.graphic_eq_rounded,
                                    color: VynkColors.primary,
                                  ),
                                  title: Text(
                                    v.isMe
                                        ? 'Your voice note ($dur)'
                                        : '${widget.otherUserName} ($dur)',
                                    style: GoogleFonts.outfit(
                                      color: VynkColors.textPrimary,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  subtitle: Text(
                                    VynkTime.formatShortAgo(
                                      v.rawTimestamp ?? '',
                                    ),
                                    style: GoogleFonts.outfit(
                                      color: VynkColors.textMuted,
                                      fontSize: 12,
                                    ),
                                  ),
                                );
                              },
                            ),
                      linkItems.isEmpty
                          ? Center(
                              child: Text(
                                'No shared links or date plans yet.',
                                style: GoogleFonts.outfit(
                                    color: VynkColors.textMuted),
                              ),
                            )
                          : ListView.separated(
                              padding: const EdgeInsets.all(16),
                              itemCount: linkItems.length,
                              separatorBuilder: (_, _) =>
                                  const Divider(height: 1),
                              itemBuilder: (_, idx) {
                                final item = linkItems[idx];
                                return ListTile(
                                  contentPadding: EdgeInsets.zero,
                                  leading: Icon(
                                    item.url.isNotEmpty
                                        ? Icons.link_rounded
                                        : Icons.event_available_rounded,
                                    color: VynkColors.accentLight,
                                  ),
                                  title: Text(
                                    item.label,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: GoogleFonts.outfit(
                                      color: VynkColors.textPrimary,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  subtitle: Text(
                                    item.subtitle,
                                    style: GoogleFonts.outfit(
                                      color: VynkColors.textMuted,
                                      fontSize: 12,
                                    ),
                                  ),
                                  onTap: item.url.isEmpty
                                      ? null
                                      : () => launchUrl(
                                            Uri.parse(item.url),
                                            mode:
                                                LaunchMode.externalApplication,
                                          ),
                                );
                              },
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
  }

  void _showSparkMenu() {
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Sparks & Mini-Games',
                style: GoogleFonts.outfit(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: VynkColors.textPrimary,
                ),
              ),
              const SizedBox(height: 12),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(
                  Icons.event_available_rounded,
                  color: VynkColors.primaryLight,
                ),
                title: Text(
                  'Plan a date',
                  style: GoogleFonts.outfit(
                    fontWeight: FontWeight.w700,
                    color: VynkColors.textPrimary,
                  ),
                ),
                subtitle: Text(
                  'Pick a real place, date & time together',
                  style: GoogleFonts.outfit(
                    fontSize: 12,
                    color: VynkColors.textMuted,
                  ),
                ),
                onTap: () async {
                  Navigator.pop(ctx);
                  final sent = await showPlanDateSheet(
                    context,
                    recipientId: widget.otherUserId,
                    partnerName: widget.otherUserName,
                  );
                  if (sent && mounted) {
                    unawaited(_loadMessages(silent: true));
                  }
                },
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(
                  Icons.casino_rounded,
                  color: VynkColors.primaryLight,
                ),
                title: Text(
                  'Play "This or That"',
                  style: GoogleFonts.outfit(
                    fontWeight: FontWeight.w700,
                    color: VynkColors.textPrimary,
                  ),
                ),
                subtitle: Text(
                  'Send a quick 2-option interactive prompt',
                  style: GoogleFonts.outfit(
                    fontSize: 12,
                    color: VynkColors.textMuted,
                  ),
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  _openThisOrThatPicker();
                },
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(
                  Icons.local_cafe_rounded,
                  color: VynkColors.accentLight,
                ),
                title: Text(
                  'Suggest a Date Vibe',
                  style: GoogleFonts.outfit(
                    fontWeight: FontWeight.w700,
                    color: VynkColors.textPrimary,
                  ),
                ),
                subtitle: Text(
                  'Send a lightweight date invite card',
                  style: GoogleFonts.outfit(
                    fontSize: 12,
                    color: VynkColors.textMuted,
                  ),
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  _openDateInvitePicker();
                },
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(
                  Icons.auto_fix_high_rounded,
                  color: VynkColors.gold,
                ),
                title: Text(
                  'Reply Wingman',
                  style: GoogleFonts.outfit(
                    fontWeight: FontWeight.w700,
                    color: VynkColors.textPrimary,
                  ),
                ),
                subtitle: Text(
                  'Draft a natural reply tailored to their MBTI',
                  style: GoogleFonts.outfit(
                    fontSize: 12,
                    color: VynkColors.textMuted,
                  ),
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  _openWingmanSheet();
                },
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(
                  Icons.quiz_rounded,
                  color: VynkColors.success,
                ),
                title: Text(
                  'Play 3-Q Duo Quiz',
                  style: GoogleFonts.outfit(
                    fontWeight: FontWeight.w700,
                    color: VynkColors.textPrimary,
                  ),
                ),
                subtitle: Text(
                  'Send blind prompts that reveal answers together',
                  style: GoogleFonts.outfit(
                    fontSize: 12,
                    color: VynkColors.textMuted,
                  ),
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  _openDuoQuizPicker();
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openDuoQuizPicker() async {
    const packs = [
      (
        '3-Q Evening Vibes',
        [
          'Ideal comfort food after a long week?',
          'One green flag you always notice first?',
          'Go-to late night topic you never get tired of?',
        ],
      ),
      (
        '3-Q Weekend Adventure',
        [
          'Window seat playlist or spontaneous pit stops?',
          'Sunset rooftop chai or 7 AM coastal run?',
          'Dream city we should explore first?',
        ],
      ),
    ];
    await showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '3-Question Duo Quiz',
                style: GoogleFonts.outfit(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: VynkColors.textPrimary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Sends 3 blind question cards — answers unlock once both reply.',
                style: GoogleFonts.outfit(
                  fontSize: 12,
                  color: VynkColors.textMuted,
                ),
              ),
              const SizedBox(height: 12),
              ...packs.map(
                (pack) => ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(
                    Icons.auto_awesome_rounded,
                    color: VynkColors.success,
                  ),
                  title: Text(
                    pack.$1,
                    style: GoogleFonts.outfit(
                      color: VynkColors.textPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  subtitle: Text(
                    pack.$2.first,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.outfit(
                      color: VynkColors.textMuted,
                      fontSize: 12,
                    ),
                  ),
                  trailing: const Icon(
                    Icons.send_rounded,
                    color: VynkColors.primary,
                    size: 18,
                  ),
                  onTap: () async {
                    Navigator.pop(ctx);
                    for (var i = 0; i < pack.$2.length; i++) {
                      await _sendMessage(
                        overrideText: 'Duo Quiz Q${i + 1}/3: ${pack.$2[i]}',
                        meta: {
                          'type': 'duo_quiz',
                          'step': 'Q${i + 1} of 3',
                          'question': pack.$2[i],
                          'answers': <String, dynamic>{},
                          'votes': <String, dynamic>{},
                        },
                      );
                    }
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _answerDuoQuiz(_UiMessage msg) async {
    final ctrl = TextEditingController();
    final question = (msg.meta?['question'] as String?) ?? msg.text;
    final answer = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          'Your Answer',
          style: GoogleFonts.outfit(
            color: VynkColors.textPrimary,
            fontWeight: FontWeight.w800,
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              question,
              style: GoogleFonts.outfit(
                color: VynkColors.textSecondary,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: ctrl,
              autofocus: true,
              maxLength: 200,
              style: TextStyle(color: VynkColors.textPrimary),
              decoration: const InputDecoration(hintText: 'Type your answer...'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            child: const Text('Lock Answer'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (answer == null || answer.isEmpty) return;
    await _voteGame(msg, answer);
  }

  Future<void> _openDisappearSheet() async {
    const options = [
      (0, 'Off', 'Messages stay until deleted'),
      (24, '24 hours', 'New messages expire after 24 hours'),
      (168, '7 days', 'New messages expire after 7 days'),
    ];
    await showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Disappearing Messages',
                style: GoogleFonts.outfit(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: VynkColors.textPrimary,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Applies to messages sent after changing this setting.',
                style: GoogleFonts.outfit(
                  fontSize: 12,
                  color: VynkColors.textMuted,
                ),
              ),
              const SizedBox(height: 10),
              ...options.map(
                (opt) => ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    _disappearHours == opt.$1
                        ? Icons.radio_button_checked_rounded
                        : Icons.radio_button_off_rounded,
                    color: _disappearHours == opt.$1
                        ? VynkColors.primary
                        : VynkColors.textMuted,
                  ),
                  title: Text(
                    opt.$2,
                    style: GoogleFonts.outfit(
                      color: VynkColors.textPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  subtitle: Text(
                    opt.$3,
                    style: GoogleFonts.outfit(
                      color: VynkColors.textMuted,
                      fontSize: 12,
                    ),
                  ),
                  onTap: () async {
                    Navigator.pop(ctx);
                    try {
                      await _api.setDisappearTimer(widget.otherUserId, opt.$1);
                      if (mounted) {
                        setState(() => _disappearHours = opt.$1);
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              opt.$1 == 0
                                  ? 'Disappearing messages turned off'
                                  : 'Disappearing messages set to ${opt.$2}',
                            ),
                          ),
                        );
                      }
                    } catch (e) {
                      if (!mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            e.toString().replaceFirst('Exception: ', ''),
                          ),
                        ),
                      );
                    }
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openThisOrThatPicker() {
    const prompts = [
      ('Coffee at 10 AM', 'Late-night chai at 11 PM', 'Weekend ritual?'),
      ('Deep 2-hour convo', 'Spontaneous street food tour', 'First hangout vibe?'),
      ('Window seat & playlist', 'Front seat & co-pilot navigation', 'Road trip rule?'),
      ('Bookstore browse', 'Live indie gig', 'Sunday evening plan?'),
    ];
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Send a "This or That"',
                style: GoogleFonts.outfit(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: VynkColors.textPrimary,
                ),
              ),
              const SizedBox(height: 10),
              ...prompts.map(
                (p) => ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    p.$3,
                    style: GoogleFonts.outfit(
                      color: VynkColors.textPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  subtitle: Text(
                    '${p.$1} vs ${p.$2}',
                    style: GoogleFonts.outfit(
                      color: VynkColors.textMuted,
                      fontSize: 12,
                    ),
                  ),
                  trailing: const Icon(
                    Icons.send_rounded,
                    color: VynkColors.primaryLight,
                    size: 18,
                  ),
                  onTap: () {
                    Navigator.pop(ctx);
                    _sendMessage(
                      overrideText: 'This or That: ${p.$3}',
                      meta: {
                        'type': 'this_or_that',
                        'prompt': p.$3,
                        'option_a': p.$1,
                        'option_b': p.$2,
                        'votes': <String, dynamic>{},
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openDateInvitePicker() {
    const vibes = [
      ('Coffee & Bookstore Walk', 'This weekend · Afternoon'),
      ('Sunset Chai & Street Food', 'Friday evening · Golden hour'),
      ('Indie Art / Museum Stroll', 'Saturday · Low-key'),
      ('Late-Night Drive & Playlist Swap', 'Whenever you are free'),
    ];
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Suggest a Date Vibe',
                style: GoogleFonts.outfit(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: VynkColors.textPrimary,
                ),
              ),
              const SizedBox(height: 10),
              ...vibes.map(
                (v) => ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(
                    Icons.event_available_rounded,
                    color: VynkColors.accentLight,
                  ),
                  title: Text(
                    v.$1,
                    style: GoogleFonts.outfit(
                      color: VynkColors.textPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  subtitle: Text(
                    v.$2,
                    style: GoogleFonts.outfit(
                      color: VynkColors.textMuted,
                      fontSize: 12,
                    ),
                  ),
                  onTap: () {
                    Navigator.pop(ctx);
                    _sendMessage(
                      overrideText: 'Date Vibe: ${v.$1}',
                      meta: {
                        'type': 'date_invite',
                        'title': v.$1,
                        'time_hint': v.$2,
                        'status': 'pending',
                        'votes': <String, dynamic>{},
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openWingmanSheet() {
    final lastIncoming = _messages
        .where((m) => !m.isMe && m.text.isNotEmpty)
        .toList()
        .lastOrNull;
    final shared = _otherMatchItem?.sharedInterests ?? const [];
    final topic = shared.isNotEmpty ? shared.first : 'coffee and music';
    final mbti = widget.otherUserMbti;
    final suggestions = [
      if (lastIncoming != null)
        'Honestly that sounds so fun — tell me what got you into that?'
      else
        'Okay, I had to ask: what is the one thing on your weekend must-do list?',
      if (mbti.isNotEmpty)
        'Wait, as a fellow fan of $topic, does your $mbti side ever take over on spontaneous plans?'
      else
        'Quick verdict: $topic at midnight or Sunday morning?',
      'Love your vibe so far — what song has been stuck in your head all week?',
    ];

    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Reply Wingman',
                style: GoogleFonts.outfit(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: VynkColors.textPrimary,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Tap a suggestion to drop it into your message box.',
                style: GoogleFonts.outfit(
                  fontSize: 12,
                  color: VynkColors.textMuted,
                ),
              ),
              const SizedBox(height: 12),
              ...suggestions.map(
                (s) => Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: VynkScaleTap(
                    onTap: () {
                      Navigator.pop(ctx);
                      _messageController.text = s;
                      _inputFocus.requestFocus();
                    },
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: VynkColors.card,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: VynkColors.borderSubtle),
                      ),
                      child: Text(
                        s,
                        style: GoogleFonts.outfit(
                          color: VynkColors.textPrimary,
                          fontSize: 13,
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
    );
  }

  void _openFullImage(String url) {
    showDialog<void>(
      context: context,
      barrierColor: Colors.black87,
      builder: (ctx) => GestureDetector(
        onTap: () => Navigator.pop(ctx),
        child: Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.all(16),
          child: InteractiveViewer(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: CachedNetworkImage(imageUrl: url, fit: BoxFit.contain),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _openReportDialog() async {
    final controller = TextEditingController();
    final submit = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          'Report ${widget.otherUserName}',
          style: GoogleFonts.outfit(
            color: VynkColors.textPrimary,
            fontWeight: FontWeight.w800,
          ),
        ),
        content: TextField(
          controller: controller,
          maxLines: 3,
          style: TextStyle(color: VynkColors.textPrimary),
          decoration: const InputDecoration(
            hintText: 'Briefly describe the issue...',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Submit'),
          ),
        ],
      ),
    );
    final reason = controller.text.trim();
    controller.dispose();
    if (submit != true || reason.isEmpty) return;

    try {
      final res = await _api.reportUser(
        reportedUserId: widget.otherUserId,
        reason: reason,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(res)),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceAll('Exception: ', ''))),
      );
    }
  }

  void _openBlockSheet() {
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 18, 24, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Block ${widget.otherUserName}?',
                style: GoogleFonts.outfit(
                  color: VynkColors.textPrimary,
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'They will be hidden from your Discover deck and incoming likes.',
                style: GoogleFonts.outfit(
                  color: VynkColors.textSecondary,
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 18),
              VynkHoldConfirmButton(
                label: 'Hold to Block',
                onConfirmed: () async {
                  try {
                    await _api.blockUser(widget.otherUserId);
                    if (ctx.mounted) Navigator.pop(ctx);
                    if (!mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          'Blocked ${widget.otherUserName}. Unblock anytime in Profile → Blocked Users.',
                        ),
                      ),
                    );
                    Navigator.of(context).maybePop(true);
                  } catch (e) {
                    if (ctx.mounted) Navigator.pop(ctx);
                    if (!mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(e.toString().replaceFirst('Exception: ', '')),
                      ),
                    );
                  }
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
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
        title: GestureDetector(
          onTap: _otherMatchItem == null
              ? null
              : () => context.push('/home/match-detail', extra: _otherMatchItem),
          child: Row(
            children: [
              Hero(
                tag: VynkHeroTags.chatAvatar(widget.otherUserId),
                child: CircleAvatar(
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
                        color: VynkColors.textPrimary,
                        fontWeight: FontWeight.w700,
                        fontSize: 16.5,
                      ),
                    ),
                    Row(
                      children: [
                        Container(
                          width: 7,
                          height: 7,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: _otherTyping
                                ? VynkColors.primary
                                : (_otherMatchItem?.isOnline ?? false)
                                    ? VynkColors.success
                                    : VynkColors.textMuted,
                          ),
                        ),
                        const SizedBox(width: 5),
                        Flexible(
                          child: Text(
                            _otherTyping
                                ? 'Typing...'
                                : () {
                                    final presence = VynkTime.formatPresence(
                                      isOnline:
                                          _otherMatchItem?.isOnline ?? false,
                                      lastActiveAt:
                                          _otherMatchItem?.lastActiveAt,
                                    );
                                    final parts = <String>[
                                      if (widget.otherUserMbti.isNotEmpty &&
                                          widget.otherUserMbti != '----')
                                        widget.otherUserMbti,
                                      presence,
                                      if (_isMuted) 'Muted',
                                    ];
                                    return parts.join(' · ');
                                  }(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.outfit(
                              color: _otherTyping
                                  ? VynkColors.primary
                                  : VynkColors.textSecondary,
                              fontWeight: _otherTyping
                                  ? FontWeight.w600
                                  : FontWeight.normal,
                              fontSize: 11.5,
                            ),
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
        actions: [
          IconButton(
            tooltip: 'Voice call',
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 38, minHeight: 40),
            icon: Icon(
              Icons.call_outlined,
              color: VynkColors.textPrimary,
              size: 21,
            ),
            onPressed: () => _startCall(false),
          ),
          IconButton(
            tooltip: 'Video call',
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 38, minHeight: 40),
            icon: Icon(
              Icons.videocam_outlined,
              color: VynkColors.textPrimary,
              size: 23,
            ),
            onPressed: () => _startCall(true),
          ),
          PopupMenuButton<String>(
            tooltip: 'Conversation options',
            onSelected: (v) {
              if (v == 'profile' && _otherMatchItem != null) {
                context.push('/home/match-detail', extra: _otherMatchItem);
              } else if (v == 'vault') {
                _openChatVaultSheet();
              } else if (v == 'mute') {
                _openMuteSheet();
              } else if (v == 'search') {
                setState(() {
                  _searching = !_searching;
                  if (!_searching) {
                    _searchController.clear();
                    _searchQuery = '';
                  }
                });
              } else if (v == 'disappear') {
                _openDisappearSheet();
              } else if (v == 'unmatch') {
                _confirmUnmatch();
              } else if (v == 'report') {
                _openReportDialog();
              } else if (v == 'block') {
                _openBlockSheet();
              }
            },
            itemBuilder: (_) => [
              if (_otherMatchItem != null)
                PopupMenuItem(
                  value: 'profile',
                  child: Text('View Profile',
                      style: GoogleFonts.outfit(color: VynkColors.textPrimary)),
                ),
              PopupMenuItem(
                value: 'vault',
                child: Text('Media, Voice & Links',
                    style: GoogleFonts.outfit(color: VynkColors.textPrimary)),
              ),
              PopupMenuItem(
                value: 'mute',
                child: Text(
                  _isMuted ? 'Unmute / Mute Settings' : 'Mute Notifications',
                  style: GoogleFonts.outfit(color: VynkColors.textPrimary),
                ),
              ),
              PopupMenuItem(
                value: 'search',
                child: Text(
                  _searching ? 'Close Search' : 'Search Messages',
                  style: GoogleFonts.outfit(color: VynkColors.textPrimary),
                ),
              ),
              PopupMenuItem(
                value: 'disappear',
                child: Text(
                  _disappearHours > 0
                      ? 'Disappearing: ${_disappearHours == 24 ? "24h" : "7d"}'
                      : 'Disappearing Messages',
                  style: GoogleFonts.outfit(color: VynkColors.textPrimary),
                ),
              ),
              PopupMenuItem(
                value: 'unmatch',
                child: Text('Unmatch',
                    style: GoogleFonts.outfit(color: VynkColors.textPrimary)),
              ),
              PopupMenuItem(
                value: 'report',
                child: Text('Report User',
                    style: GoogleFonts.outfit(color: VynkColors.textPrimary)),
              ),
              PopupMenuItem(
                value: 'block',
                child: Text(
                  'Block User',
                  style: GoogleFonts.outfit(
                    color: VynkColors.nope,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            if (_searching)
              Container(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                color: VynkColors.surface,
                child: TextField(
                  controller: _searchController,
                  autofocus: true,
                  style: GoogleFonts.outfit(
                    color: VynkColors.textPrimary,
                    fontSize: 13,
                  ),
                  onChanged: (v) => setState(() => _searchQuery = v.trim()),
                  decoration: const InputDecoration(
                    hintText: 'Search messages...',
                    prefixIcon: Icon(Icons.search_rounded, size: 18),
                    isDense: true,
                  ),
                ),
              ),
            if (!_searching)
              Builder(
                builder: (_) {
                  final pinnedMsg =
                      _messages.where((m) => m.pinned).toList().lastOrNull;
                  if (pinnedMsg == null) return const SizedBox.shrink();
                  return Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: VynkColors.surfaceLight,
                      border: Border(
                        bottom: BorderSide(color: VynkColors.borderSubtle),
                      ),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.push_pin_rounded,
                          size: 15,
                          color: VynkColors.primaryLight,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            pinnedMsg.text.isNotEmpty
                                ? pinnedMsg.text
                                : 'Pinned photo',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.outfit(
                              color: VynkColors.textSecondary,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            if (_disappearHours > 0)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 6,
                ),
                color: VynkColors.primary.withValues(alpha: 0.12),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.timer_outlined,
                      size: 13,
                      color: VynkColors.primary,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'Disappearing messages: ${_disappearHours == 24 ? "24 hours" : "7 days"}',
                      style: GoogleFonts.outfit(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: VynkColors.primary,
                      ),
                    ),
                  ],
                ),
              ),
            Expanded(
              child: Stack(
                children: [
                  AnimatedSwitcher(
                    duration: VynkMotion.resolve(context, VynkMotion.normal),
                    child: _loading
                        ? _buildMessagesSkeleton()
                        : _loadError != null && _messages.isEmpty
                            ? _buildErrorState()
                            : _messages.isEmpty
                                ? _buildEmptyState()
                                : () {
                                    final visibleMsgs = _searchQuery.isEmpty
                                        ? _messages
                                        : _messages
                                            .where(
                                              (m) => m.text
                                                  .toLowerCase()
                                                  .contains(_searchQuery.toLowerCase()),
                                            )
                                            .toList();
                                    return ListView.builder(
                                      key: const ValueKey('chat_messages'),
                                      controller: _scrollController,
                                      keyboardDismissBehavior:
                                          ScrollViewKeyboardDismissBehavior.onDrag,
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 16, vertical: 14),
                                      itemCount: visibleMsgs.length,
                                      itemBuilder: (context, index) {
                                        final msg = visibleMsgs[index];
                                        final dateLabel = _dateHeaderIfChanged(
                                          visibleMsgs,
                                          index,
                                        );
                                        final bubble = _buildBubble(msg, reduce);
                                        if (dateLabel == null) return bubble;
                                        return Column(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            _buildDateDivider(dateLabel),
                                            bubble,
                                          ],
                                        );
                                      },
                                    );
                                  }(),
                  ),
                  if (_showScrollDown && _messages.isNotEmpty)
                    Positioned(
                      right: 14,
                      bottom: 10,
                      child: VynkScaleTap(
                        onTap: () => _scrollToBottom(),
                        child: Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: VynkColors.card,
                            shape: BoxShape.circle,
                            border: Border.all(color: VynkColors.borderSubtle),
                            boxShadow: VynkColors.surfaceShadow(
                              opacity: 0.25,
                              blurRadius: 10,
                            ),
                          ),
                          child: Icon(
                            Icons.keyboard_arrow_down_rounded,
                            color: VynkColors.textPrimary,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            // Contextual Icebreaker Quick Chips
            Container(
              height: 46,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(
                color: VynkColors.background,
                border: Border(
                  top: BorderSide(
                    color: VynkColors.borderSubtle,
                  ),
                ),
              ),
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: _icebreakers.map(_buildIcebreakerChip).toList(),
              ),
            ),
            AnimatedSize(
              duration: VynkMotion.resolve(context, VynkMotion.fast),
              curve: VynkMotion.easeOut,
              child: _replyTarget == null
                  ? const SizedBox.shrink()
                  : Container(
                      padding: const EdgeInsets.fromLTRB(16, 8, 12, 8),
                      color: VynkColors.surfaceLight,
                      child: Row(
                        children: [
                          Container(
                            width: 3,
                            height: 32,
                            decoration: BoxDecoration(
                              gradient: VynkColors.heroGradient,
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Replying to ${_replyTarget!.isMe ? "yourself" : widget.otherUserName}',
                                  style: GoogleFonts.outfit(
                                    color: VynkColors.primaryLight,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  _replyTarget!.text.isNotEmpty
                                      ? _replyTarget!.text
                                      : '📷 Photo',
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
                          IconButton(
                            icon: Icon(
                              Icons.close_rounded,
                              size: 18,
                              color: VynkColors.textMuted,
                            ),
                            onPressed: () => setState(() => _replyTarget = null),
                          ),
                        ],
                      ),
                    ),
            ),
            // Message Composer
            const Padding(
              padding: EdgeInsets.fromLTRB(12, 4, 12, 0),
              child: VynkContextualTipBanner(
                tipKey: VynkTourController.tipChatActivities,
                message:
                    'Tap Sparks (+) to plan a date with a real venue, time & safety check-in.',
              ),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(10, 8, 12, 10),
              decoration: BoxDecoration(
                color: VynkColors.surface,
                border: Border(
                  top: BorderSide(
                    color: VynkColors.borderSubtle,
                  ),
                ),
              ),
              child: _recordingVoice
                  ? Row(
                      children: [
                        IconButton(
                          tooltip: 'Cancel voice note',
                          onPressed: _cancelVoiceRecording,
                          icon: const Icon(
                            Icons.delete_outline_rounded,
                            color: VynkColors.nope,
                          ),
                        ),
                        Container(
                          width: 9,
                          height: 9,
                          decoration: const BoxDecoration(
                            color: VynkColors.nope,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Row(
                            children: [
                              Text(
                                '${(_recordSeconds ~/ 60).toString().padLeft(2, '0')}:${(_recordSeconds % 60).toString().padLeft(2, '0')}',
                                style: GoogleFonts.outfit(
                                  color: VynkColors.textPrimary,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13.5,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: SizedBox(
                                  height: 24,
                                  child: Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceEvenly,
                                    crossAxisAlignment:
                                        CrossAxisAlignment.center,
                                    children: () {
                                      final tail = _recordAmps.length > 22
                                          ? _recordAmps.sublist(
                                              _recordAmps.length - 22)
                                          : _recordAmps;
                                      return List<Widget>.generate(22, (i) {
                                        final amp = i < tail.length
                                            ? tail[i]
                                            : 0.18;
                                        return Container(
                                          width: 2.5,
                                          height: 4 + amp * 18,
                                          decoration: BoxDecoration(
                                            color: VynkColors.primary,
                                            borderRadius:
                                                BorderRadius.circular(2),
                                          ),
                                        );
                                      });
                                    }(),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        VynkScaleTap(
                          onTap: _stopAndSendVoice,
                          child: Container(
                            width: 48,
                            height: 48,
                            decoration: const BoxDecoration(
                              gradient: VynkColors.heroGradient,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.send_rounded,
                              color: Colors.white,
                              size: 20,
                            ),
                          ),
                        ),
                      ],
                    )
                  : Row(
                      children: [
                        IconButton(
                          tooltip: 'Send photo',
                          onPressed:
                              _uploadingImage ? null : _showPhotoSourceSheet,
                          icon: _uploadingImage
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child:
                                      CircularProgressIndicator(strokeWidth: 2),
                                )
                              : Icon(
                                  Icons.add_photo_alternate_rounded,
                                  color: VynkColors.textSecondary,
                                ),
                        ),
                        IconButton(
                          tooltip: 'Sparks & mini-games',
                          onPressed: _showSparkMenu,
                          icon: const Icon(
                            Icons.auto_awesome_rounded,
                            color: VynkColors.primaryLight,
                          ),
                        ),
                        Expanded(
                          child: TextField(
                            controller: _messageController,
                            focusNode: _inputFocus,
                            textInputAction: TextInputAction.send,
                            style: GoogleFonts.outfit(
                              color: VynkColors.textPrimary,
                              fontSize: 14,
                            ),
                            decoration: InputDecoration(
                              hintText: 'Type a message...',
                              hintStyle: GoogleFonts.outfit(
                                color: VynkColors.textMuted,
                                fontSize: 14,
                              ),
                              filled: true,
                              fillColor: VynkColors.background,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 11,
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(20),
                                borderSide: BorderSide(
                                  color: VynkColors.borderSubtle,
                                ),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(20),
                                borderSide: BorderSide(
                                  color: VynkColors.borderSubtle,
                                ),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(20),
                                borderSide: const BorderSide(
                                  color: VynkColors.primary,
                                  width: 1.4,
                                ),
                              ),
                            ),
                            onSubmitted: (_) => _sendMessage(),
                          ),
                        ),
                        const SizedBox(width: 8),
                        AnimatedSwitcher(
                          duration: VynkMotion.resolve(context, VynkMotion.fast),
                          switchInCurve: VynkMotion.easeOut,
                          switchOutCurve: VynkMotion.easeIn,
                          transitionBuilder: (child, anim) => FadeTransition(
                            opacity: anim,
                            child: ScaleTransition(
                              scale: Tween<double>(begin: 0.88, end: 1.0)
                                  .animate(anim),
                              child: child,
                            ),
                          ),
                          child: _hasText
                              ? Semantics(
                                  key: const ValueKey('composer_send'),
                                  button: true,
                                  enabled: _hasText,
                                  label: 'Send message',
                                  child: VynkScaleTap(
                                    onTap: () => _sendMessage(),
                                    pressedScale: 0.94,
                                    enableHaptic: false,
                                    child: Container(
                                      width: 48,
                                      height: 48,
                                      decoration: BoxDecoration(
                                        color: VynkColors.primary,
                                        shape: BoxShape.circle,
                                        boxShadow: VynkColors.primaryGlow(
                                          opacity: 0.24,
                                        ),
                                      ),
                                      child: const Icon(
                                        Icons.send_rounded,
                                        color: Colors.white,
                                        size: 20,
                                      ),
                                    ),
                                  ),
                                )
                              : Semantics(
                                  key: const ValueKey('composer_mic'),
                                  button: true,
                                  label: 'Record voice note',
                                  child: VynkScaleTap(
                                    onTap: _uploadingAudio
                                        ? null
                                        : _startVoiceRecording,
                                    pressedScale: 0.94,
                                    child: Container(
                                      width: 48,
                                      height: 48,
                                      decoration: BoxDecoration(
                                        color: VynkColors.surfaceLight,
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: VynkColors.borderSubtle,
                                        ),
                                      ),
                                      child: _uploadingAudio
                                          ? const Padding(
                                              padding: EdgeInsets.all(13),
                                              child: CircularProgressIndicator(
                                                strokeWidth: 2,
                                              ),
                                            )
                                          : const Icon(
                                              Icons.mic_rounded,
                                              color: VynkColors.primary,
                                              size: 22,
                                            ),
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

  String? _dateHeaderIfChanged(List<_UiMessage> msgs, int index) {
    final curRaw = msgs[index].rawTimestamp;
    if (curRaw == null) return null;
    final curDt = DateTime.tryParse(curRaw)?.toLocal();
    if (curDt == null) return null;
    final curDay = DateTime(curDt.year, curDt.month, curDt.day);

    if (index > 0) {
      final prevRaw = msgs[index - 1].rawTimestamp;
      final prevDt = prevRaw != null ? DateTime.tryParse(prevRaw)?.toLocal() : null;
      if (prevDt != null) {
        final prevDay = DateTime(prevDt.year, prevDt.month, prevDt.day);
        if (prevDay == curDay) return null;
      }
    }

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    if (curDay == today) return 'Today';
    if (curDay == today.subtract(const Duration(days: 1))) return 'Yesterday';
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    final mName = months[curDay.month - 1];
    return curDay.year == today.year
        ? '$mName ${curDay.day}'
        : '$mName ${curDay.day}, ${curDay.year}';
  }

  Widget _buildDateDivider(String label) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          decoration: BoxDecoration(
            color: VynkColors.surfaceLight,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: VynkColors.borderSubtle),
          ),
          child: Text(
            label,
            style: GoogleFonts.outfit(
              color: VynkColors.textMuted,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBubble(_UiMessage msg, bool reduce) {
    final imageUrl =
        msg.imageId != null ? VynkImages.chatImageUrl(msg.imageId!) : null;
    final reply = msg.replyTo;
    final onBubble = msg.isMe && !msg.failed;
    final fg = onBubble ? Colors.white : VynkColors.textPrimary;
    final fgSub = onBubble ? Colors.white70 : VynkColors.textSecondary;
    final quoteBg = onBubble
        ? Colors.black.withValues(alpha: 0.22)
        : VynkColors.borderSubtle.withValues(alpha: 0.45);

    Widget bubble = Align(
      alignment: msg.isMe ? Alignment.centerRight : Alignment.centerLeft,
      child: GestureDetector(
        onTap: msg.failed
            ? () => _dispatchMessage(
                  msg.text,
                  replaceLocalId: msg.id,
                  imageId: msg.imageId,
                )
            : null,
        onLongPress: () => _openBubbleActions(msg),
        child: Container(
          margin: EdgeInsets.only(bottom: msg.reactions.isNotEmpty ? 16 : 10),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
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
              if (reply != null) ...[
                Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: quoteBg,
                    borderRadius: BorderRadius.circular(10),
                    border: Border(
                      left: BorderSide(
                        color: onBubble
                            ? Colors.white.withValues(alpha: 0.7)
                            : VynkColors.primary,
                        width: 2.5,
                      ),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        (reply['sender_name'] as String?) ?? 'Reply',
                        style: GoogleFonts.outfit(
                          color: fg.withValues(alpha: 0.9),
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        (reply['content'] as String?) ?? '',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.outfit(
                          color: fgSub,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              if (imageUrl != null && msg.viewOnce) ...[
                if (msg.viewedOnce)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.24),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.visibility_off_rounded,
                          color: Colors.white70,
                          size: 16,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'View-once photo expired',
                          style: GoogleFonts.outfit(
                            color: Colors.white70,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  )
                else if (msg.isMe)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.22),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.lock_outline_rounded,
                          color: Colors.white,
                          size: 16,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'View-once photo sent',
                          style: GoogleFonts.outfit(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  GestureDetector(
                    onTap: () => _openViewOncePhoto(msg, imageUrl),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        gradient: VynkColors.heroGradient,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.photo_camera_back_rounded,
                            color: Colors.white,
                            size: 18,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'Tap to view photo once',
                            style: GoogleFonts.outfit(
                              color: Colors.white,
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                if (msg.text.isNotEmpty) const SizedBox(height: 8),
              ] else if (imageUrl != null) ...[
                GestureDetector(
                  onTap: () => _openFullImage(imageUrl),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        maxHeight: 220,
                        minWidth: 160,
                      ),
                      child: CachedNetworkImage(
                        imageUrl: imageUrl,
                        fit: BoxFit.cover,
                        placeholder: (_, _) => const VynkSkeletonBox(
                          width: 200,
                          height: 150,
                          borderRadius: 12,
                        ),
                      ),
                    ),
                  ),
                ),
                if (msg.text.isNotEmpty) const SizedBox(height: 8),
              ],
              if (msg.audioId != null) ...[
                _buildVoiceNoteContent(msg),
                if (msg.text.isNotEmpty) const SizedBox(height: 6),
              ],
              if (msg.meta != null && msg.meta!['type'] != 'voice_note') ...[
                _buildInteractiveMeta(msg),
                const SizedBox(height: 6),
              ] else if (msg.text.isNotEmpty)
                Text(
                  msg.text,
                  style: GoogleFonts.outfit(
                    color: fg,
                    fontSize: 14,
                    height: 1.35,
                  ),
                ),
              const SizedBox(height: 4),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (msg.pinned) ...[
                    Icon(
                      Icons.push_pin_rounded,
                      color: fgSub,
                      size: 11,
                    ),
                    const SizedBox(width: 4),
                  ],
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
                      msg.edited ? '${msg.time} · edited' : msg.time,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.outfit(
                        color: msg.failed
                            ? VynkColors.nope
                            : fgSub,
                        fontSize: 10,
                        fontWeight:
                            msg.failed ? FontWeight.w600 : FontWeight.normal,
                      ),
                    ),
                  ),
                  if (msg.isMe && !msg.pending && !msg.failed) ...[
                    const SizedBox(width: 4),
                    Icon(
                      msg.read ? Icons.done_all_rounded : Icons.done_rounded,
                      size: 13,
                      color: msg.read
                          ? const Color(0xFF7DD3FC)
                          : fgSub,
                    ),
                  ],
                ],
              ),
              if (msg.reactions.isNotEmpty) ...[
                const SizedBox(height: 4),
                Wrap(
                  spacing: 4,
                  children: msg.reactions.map((r) {
                    return Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.35),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        r['emoji'] ?? '❤️',
                        style: const TextStyle(fontSize: 12),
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

    if (!msg.pending && !msg.failed) {
      bubble = Dismissible(
        key: ValueKey('swipe_${msg.id}'),
        direction: DismissDirection.startToEnd,
        confirmDismiss: (_) async {
          HapticFeedback.selectionClick();
          setState(() => _replyTarget = msg);
          _inputFocus.requestFocus();
          return false;
        },
        background: Align(
          alignment: Alignment.centerLeft,
          child: Padding(
            padding: const EdgeInsets.only(left: 12),
            child: Icon(
              Icons.reply_rounded,
              color: VynkColors.primaryLight.withValues(alpha: 0.8),
            ),
          ),
        ),
        child: bubble,
      );
    }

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
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: VynkColors.surfaceLight.withValues(alpha: 0.6),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: VynkColors.borderSubtle),
        ),
        child: Center(
          child: Text(
            text,
            maxLines: 1,
            softWrap: false,
            style: GoogleFonts.outfit(
              color: VynkColors.textSecondary,
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildInteractiveMeta(_UiMessage msg) {
    final meta = msg.meta!;
    final kind = meta['type'] as String? ?? '';
    final votesRaw = (meta['votes'] as Map?) ?? const {};
    final myVote = _myUserId != null ? votesRaw[_myUserId] as String? : null;
    final onBubble = msg.isMe && !msg.failed;
    final fg = onBubble ? Colors.white : VynkColors.textPrimary;
    final fgSub = onBubble ? Colors.white70 : VynkColors.textSecondary;
    final pillBg = onBubble
        ? Colors.black.withValues(alpha: 0.24)
        : VynkColors.borderSubtle.withValues(alpha: 0.45);

    if (kind == 'call_log') {
      final isVideo = meta['call_type'] == 'video';
      final missed = meta['missed'] == true;
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: missed
                  ? (onBubble
                      ? Colors.black.withValues(alpha: 0.24)
                      : VynkColors.nope.withValues(alpha: 0.18))
                  : pillBg,
              shape: BoxShape.circle,
            ),
            child: Icon(
              isVideo ? Icons.videocam_rounded : Icons.call_rounded,
              size: 18,
              color: onBubble
                  ? Colors.white
                  : (missed ? VynkColors.nope : fg),
            ),
          ),
          const SizedBox(width: 10),
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  msg.text.isNotEmpty
                      ? msg.text
                      : (isVideo ? 'Video call' : 'Voice call'),
                  style: GoogleFonts.outfit(
                    color: fg,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  missed ? 'Tap to call back' : 'Completed call',
                  style: GoogleFonts.outfit(
                    color: fgSub,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          GestureDetector(
            onTap: () => _startCall(isVideo),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: onBubble
                    ? Colors.white.withValues(alpha: 0.22)
                    : VynkColors.primary.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                'Call',
                style: GoogleFonts.outfit(
                  color: onBubble ? Colors.white : VynkColors.primary,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      );
    }

    if (kind == 'duo_quiz') {
      final step = (meta['step'] as String?) ?? 'DUO QUIZ';
      final question = (meta['question'] as String?) ?? msg.text;
      final answers = (meta['answers'] as Map?) ?? const {};
      final myAns =
          _myUserId != null ? answers[_myUserId]?.toString() : null;
      final otherAns = answers[widget.otherUserId]?.toString();
      final bothAnswered =
          myAns != null && myAns.isNotEmpty && otherAns != null && otherAns.isNotEmpty;

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'DUO QUIZ · ${step.toUpperCase()}',
            style: GoogleFonts.outfit(
              color: fgSub,
              fontSize: 10,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.6,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            question,
            style: GoogleFonts.outfit(
              color: fg,
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          if (bothAnswered) ...[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(
                color: pillBg,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'You: $myAns',
                    style: GoogleFonts.outfit(
                      color: fg,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${widget.otherUserName.split(' ').first}: $otherAns',
                    style: GoogleFonts.outfit(
                      color: fg,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ] else if (myAns != null && myAns.isNotEmpty) ...[
            Text(
              '✓ Locked: "$myAns"\nWaiting for ${widget.otherUserName.split(' ').first} to unlock both answers...',
              style: GoogleFonts.outfit(
                color: fgSub,
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ] else
            GestureDetector(
              onTap: msg.pending ? null : () => _answerDuoQuiz(msg),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                decoration: BoxDecoration(
                  color: onBubble
                      ? Colors.white.withValues(alpha: 0.25)
                      : VynkColors.primary.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  otherAns != null && otherAns.isNotEmpty
                      ? '${widget.otherUserName.split(' ').first} answered — Tap to unlock!'
                      : 'Answer Blindly',
                  style: GoogleFonts.outfit(
                    color: onBubble ? Colors.white : VynkColors.primary,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
        ],
      );
    }

    if (kind == 'this_or_that') {
      final prompt = (meta['prompt'] as String?) ?? 'This or That';
      final optA = (meta['option_a'] as String?) ?? 'Option A';
      final optB = (meta['option_b'] as String?) ?? 'Option B';
      final aCount = votesRaw.values.where((v) => v == optA).length;
      final bCount = votesRaw.values.where((v) => v == optB).length;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'THIS OR THAT · $prompt',
            style: GoogleFonts.outfit(
              color: fg,
              fontSize: 12,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          for (final opt in [(optA, aCount), (optB, bCount)]) ...[
            GestureDetector(
              onTap: msg.pending ? null : () => _voteGame(msg, opt.$1),
              child: Container(
                width: double.infinity,
                margin: const EdgeInsets.only(bottom: 6),
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: myVote == opt.$1
                      ? (onBubble
                          ? Colors.white.withValues(alpha: 0.28)
                          : VynkColors.primary.withValues(alpha: 0.18))
                      : pillBg,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: myVote == opt.$1
                        ? (onBubble ? Colors.white : VynkColors.primary)
                        : fg.withValues(alpha: 0.16),
                  ),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        opt.$1,
                        style: GoogleFonts.outfit(
                          color: fg,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    if (opt.$2 > 0)
                      Text(
                        '${opt.$2} ✓',
                        style: GoogleFonts.outfit(
                          color: fg,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ],
      );
    }

    if (kind == 'date_invite') {
      final dateId = meta['date_id'] as String?;
      if (dateId != null && dateId.isNotEmpty) {
        return _buildStructuredDateInviteCard(
          msg: msg,
          dateId: dateId,
          meta: meta,
          fg: fg,
          fgSub: fgSub,
          pillBg: pillBg,
          onBubble: onBubble,
        );
      }
      final title = (meta['title'] as String?) ?? 'Date Invite';
      final timeHint = (meta['time_hint'] as String?) ?? '';
      final status = (meta['status'] as String?) ?? 'pending';
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'DATE VIBE INVITE',
            style: GoogleFonts.outfit(
              color: fgSub,
              fontSize: 10,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.6,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            title,
            style: GoogleFonts.outfit(
              color: fg,
              fontSize: 14,
              fontWeight: FontWeight.w800,
            ),
          ),
          if (timeHint.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              timeHint,
              style: GoogleFonts.outfit(
                color: fgSub,
                fontSize: 12,
              ),
            ),
          ],
          const SizedBox(height: 8),
          if (status == 'accepted') ...[
            Text(
              '✓ Accepted — Date locked in!',
              style: GoogleFonts.outfit(
                color: fg,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            GestureDetector(
              onTap: () => _openDateSafetyCheckInSheet(title, timeHint),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: pillBg,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.shield_outlined, size: 13, color: fg),
                    const SizedBox(width: 5),
                    Text(
                      'Share Check-in & Reminder',
                      style: GoogleFonts.outfit(
                        color: fg,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ] else if (status == 'reschedule')
            Text(
              '↺ Let us pick another time',
              style: GoogleFonts.outfit(
                color: fgSub,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            )
          else if (!msg.isMe && !msg.pending)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                GestureDetector(
                  onTap: () => _voteGame(msg, 'accepted'),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: onBubble
                          ? Colors.white.withValues(alpha: 0.25)
                          : VynkColors.primary.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      "I'm in",
                      style: GoogleFonts.outfit(
                        color: onBubble ? Colors.white : VynkColors.primary,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                GestureDetector(
                  onTap: () => _voteGame(msg, 'reschedule'),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: pillBg,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      'Another day',
                      style: GoogleFonts.outfit(
                        color: fgSub,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ],
            )
          else
            Text(
              'Waiting for response...',
              style: GoogleFonts.outfit(
                color: fgSub,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
        ],
      );
    }

    return Text(
      msg.text,
      style: GoogleFonts.outfit(color: fg, fontSize: 14),
    );
  }

  Future<void> _respondToStructuredDate({
    required _UiMessage msg,
    required String dateId,
    required String action,
    DatePlaceModel? place,
    DateTime? scheduledAt,
    String? note,
  }) async {
    try {
      final updated = await _api.respondToDatePlan(
        dateId: dateId,
        action: action,
        place: place,
        scheduledAt: scheduledAt,
        note: note,
      );
      unawaited(
        NotificationService.instance.syncUpcomingDatesWithServer(force: true),
      );
      unawaited(_loadMessages(silent: true));
      if (!mounted) return;
      if (action == 'accept' || action == 'accept_reschedule') {
        await showDateSafetyOptInPrompt(
          context,
          dateId: updated.id,
          otherUserId: widget.otherUserId,
          partnerName: widget.otherUserName,
          place: updated.place,
          scheduledAt: updated.scheduledDateTime,
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    }
  }

  Widget _buildStructuredDateInviteCard({
    required _UiMessage msg,
    required String dateId,
    required Map<String, dynamic> meta,
    required Color fg,
    required Color fgSub,
    required Color pillBg,
    required bool onBubble,
  }) {
    final status = (meta['status'] as String?) ?? 'proposed';
    final rawPlace = meta['place'] is Map
        ? (meta['place'] as Map).map((k, v) => MapEntry(k.toString(), v))
        : const <String, dynamic>{};
    final place = DatePlaceModel.fromJson(rawPlace);
    final schedRaw = (meta['scheduled_at'] as String?) ?? '';
    final schedDt = DateTime.tryParse(schedRaw);
    final note = (meta['note'] as String?) ?? '';
    final resched = meta['reschedule_proposal'] is Map
        ? (meta['reschedule_proposal'] as Map)
            .map((k, v) => MapEntry(k.toString(), v))
        : null;
    final proposedBy = resched?['proposed_by']?.toString() ?? '';
    final amRecipientOfInitial = !msg.isMe;
    final amResponderOfReschedule =
        proposedBy.isNotEmpty && proposedBy == widget.otherUserId;

    Widget chipBtn(
      String label, {
      VoidCallback? onTap,
      bool primary = false,
    }) {
      return GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
          decoration: BoxDecoration(
            color: primary
                ? (onBubble
                    ? Colors.white.withValues(alpha: 0.25)
                    : VynkColors.primary.withValues(alpha: 0.16))
                : pillBg,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(
            label,
            style: GoogleFonts.outfit(
              color: primary ? (onBubble ? Colors.white : VynkColors.primary) : fgSub,
              fontSize: 12,
              fontWeight: primary ? FontWeight.w700 : FontWeight.w600,
            ),
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'DATE INVITE',
          style: GoogleFonts.outfit(
            color: fgSub,
            fontSize: 10,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.7,
          ),
        ),
        const SizedBox(height: 5),
        Text(
          place.placeName.isNotEmpty ? place.placeName : 'Date Plan',
          style: GoogleFonts.outfit(
            color: fg,
            fontSize: 15,
            fontWeight: FontWeight.w700,
          ),
        ),
        if (place.formattedAddress.isNotEmpty) ...[
          const SizedBox(height: 2),
          Text(
            place.formattedAddress,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.outfit(color: fgSub, fontSize: 12),
          ),
        ],
        if (schedDt != null) ...[
          const SizedBox(height: 4),
          Text(
            formatDatePlanDateTime(schedDt),
            style: GoogleFonts.outfit(
              color: fg,
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
        if (note.trim().isNotEmpty) ...[
          const SizedBox(height: 5),
          Text(
            note.trim(),
            style: GoogleFonts.outfit(
              color: fgSub,
              fontSize: 12.5,
              fontStyle: FontStyle.italic,
            ),
          ),
        ],
        if (status == 'reschedule_proposed' && resched != null) ...[
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: pillBg,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'New time suggested',
                  style: GoogleFonts.outfit(
                    color: fg,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (DateTime.tryParse(resched['scheduled_at']?.toString() ?? '') !=
                    null)
                  Text(
                    formatDatePlanDateTime(
                      DateTime.parse(resched['scheduled_at'].toString()),
                    ),
                    style: GoogleFonts.outfit(color: fgSub, fontSize: 12),
                  ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 10),
        if (status == 'accepted' || status == 'completed') ...[
          Row(
            children: [
              Text(
                "Date's on ✦",
                style: GoogleFonts.outfit(
                  color: fg,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(width: 10),
              chipBtn(
                'Manage plan',
                primary: true,
                onTap: () => showAcceptedDateManagementSheet(
                  context,
                  dateId: dateId,
                  otherUserId: widget.otherUserId,
                  partnerName: widget.otherUserName,
                  place: place,
                  scheduledAt: schedDt,
                  note: note,
                  onRespond: ({
                    required action,
                    place,
                    scheduledAt,
                    note,
                  }) =>
                      _respondToStructuredDate(
                    msg: msg,
                    dateId: dateId,
                    action: action,
                    place: place,
                    scheduledAt: scheduledAt,
                    note: note,
                  ),
                ),
              ),
            ],
          ),
        ] else if (status == 'declined') ...[
          Text(
            'Date declined',
            style: GoogleFonts.outfit(color: fgSub, fontSize: 12),
          ),
        ] else if (status == 'cancelled') ...[
          Text(
            'Plan cancelled',
            style: GoogleFonts.outfit(color: fgSub, fontSize: 12),
          ),
        ] else if (status == 'reschedule_proposed') ...[
          if (amResponderOfReschedule && !msg.pending)
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                chipBtn(
                  'Accept new time',
                  primary: true,
                  onTap: () => _respondToStructuredDate(
                    msg: msg,
                    dateId: dateId,
                    action: 'accept_reschedule',
                  ),
                ),
                chipBtn(
                  'Decline',
                  onTap: () => _respondToStructuredDate(
                    msg: msg,
                    dateId: dateId,
                    action: 'decline',
                  ),
                ),
              ],
            )
          else
            Text(
              'Waiting for confirmation...',
              style: GoogleFonts.outfit(color: fgSub, fontSize: 11.5),
            ),
        ] else if (amRecipientOfInitial && !msg.pending) ...[
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              chipBtn(
                'Accept',
                primary: true,
                onTap: () => _respondToStructuredDate(
                  msg: msg,
                  dateId: dateId,
                  action: 'accept',
                ),
              ),
              chipBtn(
                'Suggest another time',
                onTap: () => showPlanDateSheet(
                  context,
                  recipientId: widget.otherUserId,
                  partnerName: widget.otherUserName,
                  existingDateId: dateId,
                  initialPlace: place,
                  initialDateTime: schedDt,
                  initialNote: note,
                  onSubmitCustom: (newPlace, newTime, newNote) =>
                      _respondToStructuredDate(
                    msg: msg,
                    dateId: dateId,
                    action: 'propose_reschedule',
                    place: newPlace,
                    scheduledAt: newTime,
                    note: newNote,
                  ),
                ),
              ),
              chipBtn(
                'Decline',
                onTap: () => _respondToStructuredDate(
                  msg: msg,
                  dateId: dateId,
                  action: 'decline',
                ),
              ),
            ],
          ),
        ] else ...[
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Waiting for response...',
                style: GoogleFonts.outfit(color: fgSub, fontSize: 11.5),
              ),
              const SizedBox(width: 8),
              chipBtn(
                'Cancel',
                onTap: () => _respondToStructuredDate(
                  msg: msg,
                  dateId: dateId,
                  action: 'cancel',
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }

  Future<void> _openDateSafetyCheckInSheet(
    String title,
    String timeHint,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    final contactNameCtrl =
        TextEditingController(text: prefs.getString('vynk_trusted_name') ?? '');
    final contactPhoneCtrl =
        TextEditingController(text: prefs.getString('vynk_trusted_phone') ?? '');
    final detailsCtrl = TextEditingController(
      text: timeHint.isNotEmpty ? '$title · $timeHint' : title,
    );
    bool scheduleReminder = true;
    int reminderHours = 2;

    String buildAlertText() {
      final friend = contactNameCtrl.text.trim();
      final greeting = friend.isNotEmpty ? 'Hey $friend, ' : '';
      return '${greeting}Vynk Date Check-in: Meeting ${widget.otherUserName} for ${detailsCtrl.text.trim()}. '
          "I'll text you once I'm back safe!";
    }

    Future<void> saveTrusted() async {
      await prefs.setString('vynk_trusted_name', contactNameCtrl.text.trim());
      await prefs.setString('vynk_trusted_phone', contactPhoneCtrl.text.trim());
      if (scheduleReminder) {
        await NotificationService.instance.scheduleDateSafetyReminder(
          matchName: widget.otherUserName,
          plan: detailsCtrl.text.trim(),
          afterHours: reminderHours,
        );
      }
    }

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) {
          final preview = buildAlertText();
          return SafeArea(
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                16,
                20,
                MediaQuery.viewInsetsOf(ctx).bottom + 22,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.shield_rounded,
                          color: VynkColors.success,
                          size: 22,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Trusted Contact Date Check-in',
                            style: GoogleFonts.outfit(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: VynkColors.textPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: contactNameCtrl,
                            onChanged: (_) => setSheet(() {}),
                            style: TextStyle(color: VynkColors.textPrimary),
                            decoration: const InputDecoration(
                              labelText: 'Trusted Contact Name',
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            controller: contactPhoneCtrl,
                            keyboardType: TextInputType.phone,
                            onChanged: (_) => setSheet(() {}),
                            style: TextStyle(color: VynkColors.textPrimary),
                            decoration: const InputDecoration(
                              labelText: 'Phone / WhatsApp',
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: detailsCtrl,
                      onChanged: (_) => setSheet(() {}),
                      style: TextStyle(color: VynkColors.textPrimary),
                      decoration: const InputDecoration(
                        labelText: 'Place & Time Details',
                      ),
                    ),
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: VynkColors.surfaceLight,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Text(
                        preview,
                        style: GoogleFonts.outfit(
                          color: VynkColors.textPrimary,
                          fontSize: 12.5,
                          height: 1.4,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Checkbox(
                          value: scheduleReminder,
                          activeColor: VynkColors.success,
                          onChanged: (v) =>
                              setSheet(() => scheduleReminder = v ?? false),
                        ),
                        Expanded(
                          child: Text(
                            '"Did you get home safe?" reminder in',
                            style: GoogleFonts.outfit(
                              color: VynkColors.textPrimary,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        DropdownButton<int>(
                          value: reminderHours,
                          underline: const SizedBox.shrink(),
                          items: const [1, 2, 3, 4]
                              .map(
                                (h) => DropdownMenuItem(
                                  value: h,
                                  child: Text('${h}h'),
                                ),
                              )
                              .toList(),
                          onChanged: scheduleReminder
                              ? (v) => setSheet(() => reminderHours = v ?? 2)
                              : null,
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: () async {
                              await saveTrusted();
                              final digits = contactPhoneCtrl.text
                                  .replaceAll(RegExp(r'[^0-9]'), '');
                              final msg = Uri.encodeComponent(preview);
                              final uri = Uri.parse(
                                digits.isNotEmpty
                                    ? 'https://wa.me/$digits?text=$msg'
                                    : 'https://wa.me/?text=$msg',
                              );
                              var launched = false;
                              try {
                                launched = await launchUrl(
                                  uri,
                                  mode: LaunchMode.externalApplication,
                                );
                              } catch (_) {}
                              if (!launched) {
                                await Clipboard.setData(
                                  ClipboardData(text: preview),
                                );
                                if (mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text(
                                        'Could not open WhatsApp — check-in copied to clipboard.',
                                      ),
                                    ),
                                  );
                                }
                              }
                              if (ctx.mounted) Navigator.pop(ctx);
                            },
                            icon: const Icon(Icons.chat_rounded, size: 17),
                            label: const Text('WhatsApp'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () async {
                              await saveTrusted();
                              final phone = contactPhoneCtrl.text.trim();
                              final msg = Uri.encodeComponent(preview);
                              final uri = Uri.parse(
                                phone.isNotEmpty
                                    ? 'sms:$phone?body=$msg'
                                    : 'sms:?body=$msg',
                              );
                              var launched = false;
                              try {
                                launched = await launchUrl(uri);
                              } catch (_) {}
                              if (!launched) {
                                await Clipboard.setData(
                                  ClipboardData(text: preview),
                                );
                                if (mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text(
                                        'Could not open SMS — check-in copied to clipboard.',
                                      ),
                                    ),
                                  );
                                }
                              }
                              if (ctx.mounted) Navigator.pop(ctx);
                            },
                            icon: const Icon(Icons.sms_outlined, size: 17),
                            label: const Text('SMS'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    TextButton.icon(
                      onPressed: () async {
                        await saveTrusted();
                        await Clipboard.setData(ClipboardData(text: preview));
                        if (!ctx.mounted) return;
                        Navigator.pop(ctx);
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                scheduleReminder
                                    ? 'Check-in copied & ${reminderHours}h safety reminder scheduled.'
                                    : 'Date safety check-in copied.',
                              ),
                            ),
                          );
                        }
                      },
                      icon: const Icon(Icons.copy_rounded, size: 16),
                      label: const Text('Copy & Save Check-in'),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
    contactNameCtrl.dispose();
    contactPhoneCtrl.dispose();
    detailsCtrl.dispose();
  }

  List<double> _waveformForMessage(_UiMessage msg) {
    final raw = msg.meta?['waveform'];
    if (raw is List && raw.isNotEmpty) {
      return raw
          .map((e) => ((e as num?)?.toDouble() ?? 0.35).clamp(0.15, 1.0))
          .toList();
    }
    final seed = msg.audioId.hashCode;
    return List<double>.generate(24, (i) {
      final v = (((seed ^ (i * 2654435761)) & 0xff) / 255.0);
      return 0.22 + (v * 0.72);
    });
  }

  Widget _buildVoiceNoteContent(_UiMessage msg) {
    final audioId = msg.audioId!;
    final isCurrent = _playingAudioId == audioId;
    final playing = isCurrent && _isPlayingAudio;
    final totalMs = isCurrent && _playDur.inMilliseconds > 0
        ? _playDur.inMilliseconds
        : (msg.audioDurationMs ?? 0);
    final posMs = isCurrent ? _playPos.inMilliseconds : 0;
    final progress = totalMs > 0 ? (posMs / totalMs).clamp(0.0, 1.0) : 0.0;
    final shownSecs = ((isCurrent && playing ? posMs : totalMs) / 1000).round();
    final mins = (shownSecs ~/ 60).toString();
    final secs = (shownSecs % 60).toString().padLeft(2, '0');
    final onBubble = msg.isMe && !msg.failed;
    final fg = onBubble ? Colors.white : VynkColors.textPrimary;
    final fgSub = onBubble ? Colors.white70 : VynkColors.textSecondary;
    final speedLabel = _audioSpeed == 1.0
        ? '1x'
        : (_audioSpeed == 1.5 ? '1.5x' : '2x');
    final bars = _waveformForMessage(msg);

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        GestureDetector(
          onTap: msg.pending ? null : () => _togglePlayAudio(msg),
          child: Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: onBubble
                  ? Colors.white.withValues(alpha: 0.2)
                  : VynkColors.primary.withValues(alpha: 0.14),
              shape: BoxShape.circle,
            ),
            child: Icon(
              playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
              color: onBubble ? Colors.white : VynkColors.primary,
              size: 22,
            ),
          ),
        ),
        const SizedBox(width: 10),
        SizedBox(
          width: 128,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              GestureDetector(
                onTapDown: (details) async {
                  if (!isCurrent || totalMs <= 0) return;
                  final frac = (details.localPosition.dx / 128.0).clamp(0.0, 1.0);
                  await _audioPlayer?.seek(
                    Duration(milliseconds: (totalMs * frac).round()),
                  );
                },
                child: SizedBox(
                  height: 24,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: List<Widget>.generate(bars.length, (i) {
                      final barPos = (i + 1) / bars.length;
                      final active = barPos <= progress;
                      return Container(
                        width: 2.8,
                        height: 5 + bars[i] * 18,
                        decoration: BoxDecoration(
                          color: active ? fg : fg.withValues(alpha: 0.34),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      );
                    }),
                  ),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '$mins:$secs · Voice note',
                style: GoogleFonts.outfit(
                  color: fgSub,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        GestureDetector(
          onTap: _cycleAudioSpeed,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
            decoration: BoxDecoration(
              color: onBubble
                  ? Colors.white.withValues(alpha: 0.2)
                  : VynkColors.borderSubtle.withValues(alpha: 0.6),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              speedLabel,
              style: GoogleFonts.outfit(
                color: fg,
                fontSize: 10.5,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _UiMessage {
  final String id;
  final bool isMe;
  final String text;
  final String time;
  final String? rawTimestamp;
  final bool pending;
  final bool failed;
  final String? errorText;
  final bool read;
  final String? imageId;
  final String? audioId;
  final int? audioDurationMs;
  final Map<String, dynamic>? replyTo;
  final List<Map<String, String>> reactions;
  final bool edited;
  final bool pinned;
  final bool viewOnce;
  final bool viewedOnce;
  final Map<String, dynamic>? meta;

  const _UiMessage({
    required this.id,
    required this.isMe,
    required this.text,
    required this.time,
    this.rawTimestamp,
    this.pending = false,
    this.failed = false,
    this.errorText,
    this.read = false,
    this.imageId,
    this.audioId,
    this.audioDurationMs,
    this.replyTo,
    this.reactions = const [],
    this.edited = false,
    this.pinned = false,
    this.viewOnce = false,
    this.viewedOnce = false,
    this.meta,
  });

  _UiMessage copyWith({
    String? id,
    bool? isMe,
    String? text,
    String? time,
    String? rawTimestamp,
    bool? pending,
    bool? failed,
    String? errorText,
    bool? read,
    String? imageId,
    String? audioId,
    int? audioDurationMs,
    Map<String, dynamic>? replyTo,
    List<Map<String, String>>? reactions,
    bool? edited,
    bool? pinned,
    bool? viewOnce,
    bool? viewedOnce,
    Map<String, dynamic>? meta,
  }) {
    return _UiMessage(
      id: id ?? this.id,
      isMe: isMe ?? this.isMe,
      text: text ?? this.text,
      time: time ?? this.time,
      rawTimestamp: rawTimestamp ?? this.rawTimestamp,
      pending: pending ?? this.pending,
      failed: failed ?? this.failed,
      errorText: errorText ?? this.errorText,
      read: read ?? this.read,
      imageId: imageId ?? this.imageId,
      audioId: audioId ?? this.audioId,
      audioDurationMs: audioDurationMs ?? this.audioDurationMs,
      replyTo: replyTo ?? this.replyTo,
      reactions: reactions ?? this.reactions,
      edited: edited ?? this.edited,
      pinned: pinned ?? this.pinned,
      viewOnce: viewOnce ?? this.viewOnce,
      viewedOnce: viewedOnce ?? this.viewedOnce,
      meta: meta ?? this.meta,
    );
  }
}
