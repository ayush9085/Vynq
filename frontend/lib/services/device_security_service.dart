import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api_service.dart';

class DeviceLocationResult {
  final double latitude;
  final double longitude;
  final String city;

  const DeviceLocationResult({
    required this.latitude,
    required this.longitude,
    required this.city,
  });
}

/// Manages Android native capabilities via `com.vynk/device`:
/// - FLAG_SECURE screenshot/recording shield
/// - Screenshot attempt detection + event log (Android 14+)
/// - Biometric / PIN unlock gate
/// - Call proximity sensor screen-dim lock
/// - Shake-to-report accelerometer detector
/// - Lightweight GPS + Geocoder location lookup
/// - Native PNG image share sheet
class DeviceSecurityService {
  DeviceSecurityService._();
  static final DeviceSecurityService instance = DeviceSecurityService._();

  static const _channel = MethodChannel('com.vynk/device');
  static const _prefBlockScreenshots = 'vynk_pref_block_screenshots';
  static const _prefBiometricLock = 'vynk_pref_biometric_lock';
  static const _prefShakeReport = 'vynk_pref_shake_report';
  static const _prefScreenshotAlert = 'vynk_pref_screenshot_alert';
  static const _prefScreenshotLogs = 'vynk_screenshot_alert_logs';

  final ValueNotifier<bool> globalProtectionEnabled = ValueNotifier<bool>(false);
  final ValueNotifier<bool> isSecureActive = ValueNotifier<bool>(false);
  final ValueNotifier<bool> biometricLockEnabled = ValueNotifier<bool>(false);
  final ValueNotifier<bool> shakeReportEnabled = ValueNotifier<bool>(false);
  final ValueNotifier<bool> screenshotDetectionEnabled =
      ValueNotifier<bool>(true);
  final ValueNotifier<bool> proximityNear = ValueNotifier<bool>(false);
  final ValueNotifier<List<String>> screenshotLogs =
      ValueNotifier<List<String>>(const []);

  final StreamController<void> _shakeController =
      StreamController<void>.broadcast();
  final StreamController<DateTime> _screenshotController =
      StreamController<DateTime>.broadcast();

  Stream<void> get onShake => _shakeController.stream;
  Stream<DateTime> get onScreenshot => _screenshotController.stream;

  int _ephemeralLocks = 0;
  bool _initialized = false;

  Future<void> init() async {
    if (_initialized) return;
    _initialized = true;

    _channel.setMethodCallHandler(_handleMethodCall);

    try {
      final prefs = await SharedPreferences.getInstance();
      globalProtectionEnabled.value =
          prefs.getBool(_prefBlockScreenshots) ?? false;
      biometricLockEnabled.value = prefs.getBool(_prefBiometricLock) ?? false;
      shakeReportEnabled.value = prefs.getBool(_prefShakeReport) ?? false;
      screenshotDetectionEnabled.value =
          prefs.getBool(_prefScreenshotAlert) ?? true;
      screenshotLogs.value = prefs.getStringList(_prefScreenshotLogs) ?? const [];

      await _syncPlatformFlag();
      await _syncShakeListener();
      await _syncScreenshotListener();
    } catch (_) {}
  }

  Future<dynamic> _handleMethodCall(MethodCall call) async {
    switch (call.method) {
      case 'onProximityChanged':
        final args = call.arguments;
        final isNear = args is Map ? (args['isNear'] == true) : false;
        proximityNear.value = isNear;
        break;
      case 'onShakeDetected':
        if (shakeReportEnabled.value) {
          _shakeController.add(null);
        }
        break;
      case 'onScreenshotDetected':
        final now = DateTime.now();
        await _recordScreenshotEvent(now);
        _screenshotController.add(now);
        break;
    }
    return null;
  }

  Future<void> _recordScreenshotEvent(DateTime at) async {
    final stamp =
        '${at.year}-${at.month.toString().padLeft(2, '0')}-${at.day.toString().padLeft(2, '0')} '
        '${at.hour.toString().padLeft(2, '0')}:${at.minute.toString().padLeft(2, '0')}';
    final next = ['Screenshot captured at $stamp', ...screenshotLogs.value]
        .take(20)
        .toList();
    screenshotLogs.value = next;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_prefScreenshotLogs, next);
    } catch (_) {}
  }

  Future<void> clearScreenshotLogs() async {
    screenshotLogs.value = const [];
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_prefScreenshotLogs);
    } catch (_) {}
  }

  Future<void> setGlobalProtection(bool enabled) async {
    globalProtectionEnabled.value = enabled;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_prefBlockScreenshots, enabled);
    } catch (_) {}
    await _syncPlatformFlag();
  }

  Future<void> setBiometricLockEnabled(bool enabled) async {
    biometricLockEnabled.value = enabled;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_prefBiometricLock, enabled);
    } catch (_) {}
  }

  Future<void> setShakeReportEnabled(bool enabled) async {
    shakeReportEnabled.value = enabled;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_prefShakeReport, enabled);
    } catch (_) {}
    await _syncShakeListener();
  }

  Future<void> setScreenshotDetectionEnabled(bool enabled) async {
    screenshotDetectionEnabled.value = enabled;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_prefScreenshotAlert, enabled);
    } catch (_) {}
    await _syncScreenshotListener();
  }

  Future<void> pushEphemeralSecure() async {
    _ephemeralLocks++;
    await _syncPlatformFlag();
  }

  Future<void> popEphemeralSecure() async {
    if (_ephemeralLocks > 0) _ephemeralLocks--;
    await _syncPlatformFlag();
  }

  Future<void> setCallProximityEnabled(bool enabled) async {
    if (!enabled) {
      proximityNear.value = false;
    }
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await _channel.invokeMethod<bool>(
        'setProximityEnabled',
        {'enabled': enabled},
      );
    } catch (_) {}
  }

  Future<bool> authenticateBiometric({
    String title = 'Unlock Vynk',
    String subtitle = 'Use fingerprint, face, or device PIN to continue',
  }) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return true;
    }
    try {
      final ok = await _channel.invokeMethod<bool>('authenticateBiometric', {
        'title': title,
        'subtitle': subtitle,
      });
      return ok ?? false;
    } catch (_) {
      return true;
    }
  }

  Future<bool> shareImageBytes({
    required Uint8List bytes,
    required String text,
    String title = 'Share Vynk Card',
  }) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return false;
    }
    try {
      final ok = await _channel.invokeMethod<bool>('shareImageBytes', {
        'bytes': bytes,
        'text': text,
        'title': title,
      });
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> shareText({
    required String text,
    String title = 'Share Date Details',
  }) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return false;
    }
    try {
      final ok = await _channel.invokeMethod<bool>('shareText', {
        'text': text,
        'title': title,
      });
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> addCalendarEvent({
    required String title,
    required String description,
    required String location,
    required DateTime startTime,
    required DateTime endTime,
  }) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return false;
    }
    try {
      final ok = await _channel.invokeMethod<bool>('addCalendarEvent', {
        'title': title,
        'description': description,
        'location': location,
        'beginTimeMs': startTime.millisecondsSinceEpoch,
        'endTimeMs': endTime.millisecondsSinceEpoch,
      });
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<void> _syncPlatformFlag() async {
    final active = globalProtectionEnabled.value || _ephemeralLocks > 0;
    isSecureActive.value = active;
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await _channel.invokeMethod<bool>('setSecureScreen', {'enabled': active});
    } catch (_) {}
  }

  Future<void> _syncShakeListener() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await _channel.invokeMethod<bool>(
        'setShakeDetectorEnabled',
        {'enabled': shakeReportEnabled.value},
      );
    } catch (_) {}
  }

  Future<void> _syncScreenshotListener() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await _channel.invokeMethod<bool>(
        'setScreenshotListenerEnabled',
        {'enabled': screenshotDetectionEnabled.value},
      );
    } catch (_) {}
  }

  Future<DeviceLocationResult?> getCurrentLocation() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return null;
    }
    final raw = await _channel.invokeMapMethod<String, dynamic>(
      'getCurrentLocation',
    );
    if (raw == null) return null;
    final lat = (raw['latitude'] as num?)?.toDouble();
    final lon = (raw['longitude'] as num?)?.toDouble();
    if (lat == null || lon == null) return null;
    return DeviceLocationResult(
      latitude: lat,
      longitude: lon,
      city: (raw['city']?.toString() ?? '').trim(),
    );
  }

  // ── Per-match mute preferences ──

  static String _muteKey(String userId) => 'vynk_mute_$userId';

  /// Returns null if unmuted, or ISO8601 expiry timestamp ('forever' if muted always).
  Future<String?> getMuteStatus(String userId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final val = prefs.getString(_muteKey(userId));
      if (val == null || val.isEmpty) return null;
      if (val == 'forever') return 'forever';
      final until = DateTime.tryParse(val);
      if (until == null || until.isBefore(DateTime.now())) {
        await prefs.remove(_muteKey(userId));
        return null;
      }
      return val;
    } catch (_) {
      return null;
    }
  }

  Future<bool> isUserMuted(String userId) async {
    return (await getMuteStatus(userId)) != null;
  }

  Future<void> setUserMuted(String userId, Duration? duration) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (duration == null) {
        await prefs.setString(_muteKey(userId), 'forever');
      } else if (duration == Duration.zero) {
        await prefs.remove(_muteKey(userId));
      } else {
        await prefs.setString(
          _muteKey(userId),
          DateTime.now().add(duration).toIso8601String(),
        );
      }
      unawaited(
        ApiService().setConversationMuteOnServer(userId, duration),
      );
    } catch (_) {}
  }
}
