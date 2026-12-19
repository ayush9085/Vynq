import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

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

/// Manages Android FLAG_SECURE screenshot/recording protection and lightweight GPS lookup.
class DeviceSecurityService {
  DeviceSecurityService._();
  static final DeviceSecurityService instance = DeviceSecurityService._();

  static const _channel = MethodChannel('com.vynk/device');
  static const _prefKey = 'vynk_pref_block_screenshots';

  final ValueNotifier<bool> globalProtectionEnabled = ValueNotifier<bool>(false);
  final ValueNotifier<bool> isSecureActive = ValueNotifier<bool>(false);

  int _ephemeralLocks = 0;
  bool _initialized = false;

  Future<void> init() async {
    if (_initialized) return;
    _initialized = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getBool(_prefKey) ?? false;
      globalProtectionEnabled.value = saved;
      await _syncPlatformFlag();
    } catch (_) {}
  }

  Future<void> setGlobalProtection(bool enabled) async {
    globalProtectionEnabled.value = enabled;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_prefKey, enabled);
    } catch (_) {}
    await _syncPlatformFlag();
  }

  Future<void> pushEphemeralSecure() async {
    _ephemeralLocks++;
    await _syncPlatformFlag();
  }

  Future<void> popEphemeralSecure() async {
    if (_ephemeralLocks > 0) _ephemeralLocks--;
    await _syncPlatformFlag();
  }

  Future<void> _syncPlatformFlag() async {
    final active = globalProtectionEnabled.value || _ephemeralLocks > 0;
    isSecureActive.value = active;
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await _channel.invokeMethod<bool>('setSecureScreen', {'enabled': active});
    } catch (_) {
      // Ignore in widget tests / non-Android hosts
    }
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
}
