import 'dart:async';
import 'dart:math';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api_service.dart';
import 'notification_service.dart';

/// Top-level background/terminated FCM handler.
/// Runs inside a separate headless isolate on Android when a high-priority
/// data-only push (incoming call or call cancellation) arrives.
@pragma('vm:entry-point')
Future<void> vynkFirebaseBackgroundHandler(RemoteMessage message) async {
  try {
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp();
    }
  } catch (_) {}

  final data = message.data;
  if (data.isEmpty) return;

  final pushType = data['push_type']?.toString() ?? data['type']?.toString() ?? '';
  if (pushType == 'incoming_voice_call' ||
      pushType == 'incoming_video_call' ||
      pushType == 'call_invite') {
    final expRaw = data['expires_at']?.toString();
    if (expRaw != null && expRaw.isNotEmpty) {
      final exp = DateTime.tryParse(expRaw);
      if (exp != null && DateTime.now().toUtc().isAfter(exp)) {
        return; // Expired before wake-up — ignore stale ring
      }
    }
    await NotificationService.instance.init();
    await NotificationService.instance.showIncomingCallNotification(data);
  } else if (pushType == 'call_cancelled' || pushType == 'call_end') {
    await NotificationService.instance.init();
    await NotificationService.instance.cancelIncomingCallNotification();
  }
}

/// Manages Firebase Cloud Messaging (FCM) initialization, token sync,
/// token refresh, logout cleanup, permission status, and tap routing.
class VynkPushService {
  VynkPushService._() {
    ApiService.addPreLogoutHook(unregisterCurrentDevice);
  }
  static final VynkPushService instance = VynkPushService._();

  static const _deviceIdKey = 'vynk_push_device_id_v1';

  final ApiService _api = ApiService();
  final ValueNotifier<bool> firebaseAvailable = ValueNotifier<bool>(false);
  final ValueNotifier<bool> osPermissionGranted = ValueNotifier<bool>(true);

  bool _initialized = false;
  String? _latestFcmToken;
  StreamSubscription<String>? _refreshSub;
  StreamSubscription<RemoteMessage>? _fgSub;
  StreamSubscription<RemoteMessage>? _openSub;

  Future<String> getOrCreateDeviceId() async {
    final prefs = await SharedPreferences.getInstance();
    final existing = prefs.getString(_deviceIdKey);
    if (existing != null && existing.isNotEmpty) return existing;

    final rand = Random.secure();
    final bytes = List<int>.generate(12, (_) => rand.nextInt(256));
    final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    final id = 'vynk_$hex';
    await prefs.setString(_deviceIdKey, id);
    return id;
  }

  String _platformName() {
    if (kIsWeb) return 'web';
    return defaultTargetPlatform == TargetPlatform.iOS ? 'ios' : 'android';
  }

  Future<void> init() async {
    if (_initialized) return;
    _initialized = true;

    try {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp();
      }
      firebaseAvailable.value = true;
    } catch (_) {
      // Missing google-services.json in local/test builds is handled gracefully.
      firebaseAvailable.value = false;
      await refreshPermissionStatus();
      return;
    }

    try {
      FirebaseMessaging.onBackgroundMessage(vynkFirebaseBackgroundHandler);

      await _refreshSub?.cancel();
      // `register()` / `onRegistered` return an Android Firebase Installation ID
      // (FID) rather than an FCM registration token; backend `firebase-admin`
      // requires the real FCM token from `getToken()` / `onTokenRefresh`.
      // ignore: deprecated_member_use
      _refreshSub = FirebaseMessaging.instance.onTokenRefresh.listen((token) {
        _latestFcmToken = token;
        unawaited(syncDeviceToken(explicitToken: token));
      });

      await _fgSub?.cancel();
      _fgSub = FirebaseMessaging.onMessage.listen((msg) {
        NotificationService.instance.handleForegroundRemoteMessage(msg.data);
      });

      await _openSub?.cancel();
      _openSub = FirebaseMessaging.onMessageOpenedApp.listen((msg) {
        NotificationService.instance.handleNotificationDataTap(
          msg.data,
          fromColdStart: false,
        );
      });

      final initialMsg = await FirebaseMessaging.instance.getInitialMessage();
      if (initialMsg != null && initialMsg.data.isNotEmpty) {
        NotificationService.instance.handleNotificationDataTap(
          initialMsg.data,
          fromColdStart: true,
        );
      }
    } catch (_) {}

    await refreshPermissionStatus();
  }

  Future<bool> refreshPermissionStatus() async {
    if (kIsWeb) {
      osPermissionGranted.value = true;
      return true;
    }
    try {
      if (firebaseAvailable.value) {
        final settings =
            await FirebaseMessaging.instance.getNotificationSettings();
        final ok = settings.authorizationStatus ==
                AuthorizationStatus.authorized ||
            settings.authorizationStatus == AuthorizationStatus.provisional;
        osPermissionGranted.value = ok;
        return ok;
      }
      final ok = await NotificationService.instance.areOsNotificationsEnabled();
      osPermissionGranted.value = ok;
      return ok;
    } catch (_) {
      return osPermissionGranted.value;
    }
  }

  Future<bool> requestPermissionAndSync() async {
    try {
      if (firebaseAvailable.value) {
        final res = await FirebaseMessaging.instance.requestPermission(
          alert: true,
          badge: true,
          sound: true,
          provisional: false,
        );
        final ok =
            res.authorizationStatus == AuthorizationStatus.authorized ||
                res.authorizationStatus == AuthorizationStatus.provisional;
        osPermissionGranted.value = ok;
      } else {
        final ok =
            await NotificationService.instance.requestOsNotificationPermission();
        osPermissionGranted.value = ok;
      }
    } catch (_) {}

    await syncDeviceToken();
    return osPermissionGranted.value;
  }

  Future<void> syncDeviceToken({String? explicitToken}) async {
    if (!firebaseAvailable.value) return;
    try {
      final authToken = await _api.token();
      if (authToken == null || authToken.isEmpty) return;

      var fcmToken = explicitToken ?? _latestFcmToken;
      if (fcmToken == null || fcmToken.trim().isEmpty) {
        // ignore: deprecated_member_use
        fcmToken = await FirebaseMessaging.instance.getToken();
        if (fcmToken != null && fcmToken.trim().isNotEmpty) {
          _latestFcmToken = fcmToken;
        } else {
          return;
        }
      }

      _latestFcmToken = fcmToken.trim();
      final deviceId = await getOrCreateDeviceId();
      await _api.registerPushDevice(
        deviceId: deviceId,
        platform: _platformName(),
        fcmToken: fcmToken.trim(),
      );
    } catch (_) {}
  }

  Future<void> unregisterCurrentDevice() async {
    try {
      final deviceId = await getOrCreateDeviceId();
      await _api.unregisterPushDevice(deviceId);
    } catch (_) {}
  }
}
