import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/api_models.dart';
import '../router.dart';
import '../screens/chat/call_screen.dart';
import 'api_service.dart';
import 'call_audio_service.dart';
import 'device_security_service.dart';
import 'realtime_service.dart';

/// Manages real-time notification polling, Android system notifications,
/// unread tab badges, and notification tap routing.
class NotificationService with WidgetsBindingObserver {
  NotificationService._();
  static final NotificationService instance = NotificationService._();

  static const _seenIdsKey = 'vynk_seen_notif_ids';
  static const _channelId = 'vynk_alerts_v1';
  static const _channelName = 'Vynk Alerts';
  static const _channelDesc = 'Notifications for messages, likes, and matches';
  static const _callChannelId = 'vynk_calls_v1';
  static const _callChannelName = 'Vynk Incoming Calls';
  static const _callChannelDesc = 'High-priority full-screen alerts for voice & video calls';
  static const _callNotifId = 99001;

  final ApiService _api = ApiService();
  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  final ValueNotifier<int> unreadMessages = ValueNotifier<int>(0);
  final ValueNotifier<int> unreadLikes = ValueNotifier<int>(0);
  final ValueNotifier<int> unreadTotal = ValueNotifier<int>(0);
  final ValueNotifier<List<NotificationEventModel>> events =
      ValueNotifier<List<NotificationEventModel>>(const []);
  final ValueNotifier<Map<String, dynamic>?> dueSafetyCheckIn =
      ValueNotifier<Map<String, dynamic>?>(null);

  bool _initialized = false;
  bool _running = false;
  Timer? _pollTimer;
  Timer? _safetyTimer;
  StreamSubscription<Map<String, dynamic>>? _wsSub;
  String? activeChatUserId;
  final Set<String> _seenIds = {};

  Future<void> init() async {
    if (_initialized) return;
    _initialized = true;
    WidgetsBinding.instance.addObserver(this);

    await _loadSeenIds();

    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      try {
        const androidInit =
            AndroidInitializationSettings('@mipmap/ic_launcher');
        const initSettings = InitializationSettings(android: androidInit);
        await _plugin.initialize(
          initSettings,
          onDidReceiveNotificationResponse: _onTapNotification,
        );

        final androidImpl =
            _plugin.resolvePlatformSpecificImplementation<
                AndroidFlutterLocalNotificationsPlugin>();
        if (androidImpl != null) {
          await androidImpl.createNotificationChannel(
            const AndroidNotificationChannel(
              _channelId,
              _channelName,
              description: _channelDesc,
              importance: Importance.high,
            ),
          );
          await androidImpl.createNotificationChannel(
            const AndroidNotificationChannel(
              _callChannelId,
              _callChannelName,
              description: _callChannelDesc,
              importance: Importance.max,
              playSound: false,
            ),
          );
          await androidImpl.requestNotificationsPermission();
        }
      } catch (_) {
        // Ignore plugin init failures in widget/unit test environments.
      }
    }
  }

  Future<void> startPolling() async {
    await init();
    if (_running) return;
    _running = true;
    unawaited(RealtimeService.instance.connect());
    _wsSub?.cancel();
    _wsSub = RealtimeService.instance.events.listen(_handleRealtimeEvent);
    unawaited(refreshNow());
    unawaited(checkDueSafetyReminder());
    _pollTimer?.cancel();
    _pollTimer = Timer.periodic(
      const Duration(seconds: 6),
      (_) => unawaited(refreshNow()),
    );
  }

  void stopPolling({bool clearCounts = false}) {
    _running = false;
    _pollTimer?.cancel();
    _pollTimer = null;
    _wsSub?.cancel();
    _wsSub = null;
    RealtimeService.instance.disconnect();
    if (clearCounts) {
      unreadMessages.value = 0;
      unreadLikes.value = 0;
      unreadTotal.value = 0;
      events.value = const [];
    }
  }

  bool _inQuietHours(SharedPreferences prefs) {
    final enabled = prefs.getBool('vynk_pref_quiet_hours') ?? false;
    if (!enabled) return false;
    final hour = DateTime.now().hour;
    return hour >= 23 || hour < 8;
  }

  Future<void> _handleRealtimeEvent(Map<String, dynamic> raw) async {
    if (raw['type'] != 'notification') return;
    final data = raw['data'];
    if (data is! Map<String, dynamic>) return;
    try {
      final event = NotificationEventModel.fromJson(data);
      if (event.type == 'message' && activeChatUserId == event.actorId) {
        return;
      }
      if (await DeviceSecurityService.instance.isUserMuted(event.actorId)) {
        _seenIds.add(event.id);
        await _saveSeenIds();
        unawaited(refreshNow());
        return;
      }
      if (_seenIds.add(event.id)) {
        final prefs = await SharedPreferences.getInstance();
        final alertsEnabled = prefs.getBool('vynk_pref_alerts') ?? true;
        if (alertsEnabled && !_inQuietHours(prefs)) {
          unawaited(CallAudioService.instance.playNotificationChime(event.type));
          await _showLocalNotification(event);
        }
        await _saveSeenIds();
      }
      unawaited(refreshNow());
    } catch (_) {}
  }

  Future<void> showIncomingCallNotification(Map<String, dynamic> invite) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      final callerName = invite['caller_name']?.toString() ?? 'Vynk Match';
      final isVideo = invite['call_type'] == 'video';
      final androidDetails = AndroidNotificationDetails(
        _callChannelId,
        _callChannelName,
        channelDescription: _callChannelDesc,
        importance: Importance.max,
        priority: Priority.max,
        category: AndroidNotificationCategory.call,
        fullScreenIntent: true,
        ongoing: true,
        autoCancel: true,
        visibility: NotificationVisibility.public,
        icon: '@mipmap/ic_launcher',
      );
      await _plugin.show(
        _callNotifId,
        callerName,
        isVideo ? 'Incoming Vynk video call' : 'Incoming Vynk voice call',
        NotificationDetails(android: androidDetails),
        payload: jsonEncode({'type': 'call_invite', ...invite}),
      );
    } catch (_) {}
  }

  Future<void> cancelIncomingCallNotification() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await _plugin.cancel(_callNotifId);
    } catch (_) {}
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _running) {
      unawaited(refreshNow());
      unawaited(checkDueSafetyReminder());
    }
  }

  Future<void> scheduleDateSafetyReminder({
    required String matchName,
    required String plan,
    required int afterHours,
  }) async {
    final dueAt = DateTime.now().add(Duration(hours: afterHours));
    final payload = {
      'match_name': matchName,
      'plan': plan,
      'due_at': dueAt.toIso8601String(),
    };
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('vynk_safety_checkin', jsonEncode(payload));
    } catch (_) {}
    dueSafetyCheckIn.value = null;
    _safetyTimer?.cancel();
    _safetyTimer = Timer(Duration(hours: afterHours), () {
      dueSafetyCheckIn.value = payload;
      _showSafetyCheckInAlert(matchName);
    });
  }

  Future<void> checkDueSafetyReminder() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString('vynk_safety_checkin');
      if (raw == null || raw.isEmpty) {
        dueSafetyCheckIn.value = null;
        return;
      }
      final data = jsonDecode(raw) as Map<String, dynamic>;
      final dueAt = DateTime.tryParse((data['due_at'] as String?) ?? '');
      if (dueAt == null) return;
      final remaining = dueAt.difference(DateTime.now());
      if (remaining <= Duration.zero) {
        dueSafetyCheckIn.value = data;
      } else {
        _safetyTimer?.cancel();
        _safetyTimer = Timer(remaining, () {
          dueSafetyCheckIn.value = data;
          _showSafetyCheckInAlert(
            (data['match_name'] as String?) ?? 'your date',
          );
        });
      }
    } catch (_) {}
  }

  Future<void> markHomeSafe() async {
    _safetyTimer?.cancel();
    dueSafetyCheckIn.value = null;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('vynk_safety_checkin');
    } catch (_) {}
  }

  Future<void> _showSafetyCheckInAlert(String matchName) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      const androidDetails = AndroidNotificationDetails(
        _channelId,
        _channelName,
        channelDescription: _channelDesc,
        importance: Importance.high,
        priority: Priority.high,
        icon: '@mipmap/ic_launcher',
      );
      await _plugin.show(
        90421,
        'Did you get home safe?',
        'Tap to confirm after meeting $matchName.',
        const NotificationDetails(android: androidDetails),
      );
    } catch (_) {}
  }

  Future<void> refreshNow() async {
    try {
      final token = await _api.token();
      if (token == null || token.isEmpty) {
        stopPolling(clearCounts: true);
        return;
      }

      final prefs = await SharedPreferences.getInstance();
      final alertsEnabled = prefs.getBool('vynk_pref_alerts') ?? true;

      final feed = await _api.getNotificationFeed();
      unreadMessages.value = feed.unreadMessagesCount;
      unreadLikes.value = feed.unreadLikesCount;
      unreadTotal.value = feed.unreadCount;
      events.value = feed.events;

      if (!alertsEnabled || _inQuietHours(prefs)) {
        for (final e in feed.events) {
          _seenIds.add(e.id);
        }
        await _saveSeenIds();
        return;
      }

      bool addedSeen = false;
      for (final e in feed.events.reversed) {
        if (e.read || _seenIds.contains(e.id)) continue;
        _seenIds.add(e.id);
        addedSeen = true;

        // Avoid redundant OS alert if already inside this exact chat screen or muted.
        if (e.type == 'message' && activeChatUserId == e.actorId) {
          continue;
        }
        if (await DeviceSecurityService.instance.isUserMuted(e.actorId)) {
          continue;
        }
        unawaited(CallAudioService.instance.playNotificationChime(e.type));
        await _showLocalNotification(e);
      }
      if (addedSeen) {
        await _saveSeenIds();
      }
    } catch (e) {
      final msg = e.toString();
      if (msg.contains('401') || msg.contains('expired session')) {
        stopPolling(clearCounts: true);
      }
    }
  }

  Future<void> markRead({List<String>? ids, String? type, String? actorId}) async {
    try {
      await _api.markNotificationsRead(ids: ids, type: type, actorId: actorId);
      await refreshNow();
    } catch (_) {}
  }

  Future<void> _showLocalNotification(NotificationEventModel event) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      const androidDetails = AndroidNotificationDetails(
        _channelId,
        _channelName,
        channelDescription: _channelDesc,
        importance: Importance.high,
        priority: Priority.high,
        icon: '@mipmap/ic_launcher',
      );
      const details = NotificationDetails(android: androidDetails);
      final payload = jsonEncode({
        'type': event.type,
        'actor_id': event.actorId,
        'actor_name': event.actorName,
        'actor_mbti': event.actorMbti,
        'actor_photo_version': event.actorPhotoVersion,
        'actor_username': event.actorUsername,
      });
      await _plugin.show(
        event.id.hashCode & 0x7fffffff,
        event.title,
        event.body,
        details,
        payload: payload,
      );
    } catch (_) {}
  }

  void _onTapNotification(NotificationResponse response) {
    final raw = response.payload;
    if (raw == null || raw.isEmpty) return;
    try {
      final data = jsonDecode(raw) as Map<String, dynamic>;
      final type = data['type'] as String? ?? '';
      if (type == 'call_invite') {
        final nav = rootNavigatorKey.currentState;
        if (nav != null && !CallSessionTracker.active) {
          CallAudioService.instance.stop();
          nav.push(
            MaterialPageRoute<void>(
              fullscreenDialog: true,
              builder: (_) => VynkCallScreen(
                otherUserId: data['caller_id']?.toString() ?? '',
                otherUserName: data['caller_name']?.toString() ?? 'Vynk Match',
                otherUserPhotoVersion: data['caller_photo_version']?.toString(),
                callId: data['call_id']?.toString() ?? '',
                isVideo: data['call_type'] == 'video',
                isIncoming: true,
              ),
            ),
          );
        }
        return;
      }
      final actorId = data['actor_id'] as String? ?? '';
      if ((type == 'message' || type == 'match') && actorId.isNotEmpty) {
        unawaited(markRead(actorId: actorId, type: type));
        router.push(
          '/chat/$actorId',
          extra: {
            'name': (data['actor_name'] as String?) ?? 'User',
            'mbti': (data['actor_mbti'] as String?) ?? '',
            if (data['actor_photo_version'] != null)
              'photoVersion': data['actor_photo_version'] as String,
            if (data['actor_username'] != null)
              'username': data['actor_username'] as String,
          },
        );
      } else if (type == 'like' || type == 'super_like') {
        unawaited(markRead(type: 'likes'));
        router.go('/home/likes');
      }
    } catch (_) {}
  }

  Future<void> _loadSeenIds() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final list = prefs.getStringList(_seenIdsKey) ?? const [];
      _seenIds
        ..clear()
        ..addAll(list);
    } catch (_) {}
  }

  Future<void> _saveSeenIds() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final trimmed = _seenIds.length > 200
          ? _seenIds.toList().sublist(_seenIds.length - 200)
          : _seenIds.toList();
      await prefs.setStringList(_seenIdsKey, trimmed);
    } catch (_) {}
  }
}
