import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Global theme state controller for Light and Dark modes.
class VynkThemeController {
  VynkThemeController._();
  static final VynkThemeController instance = VynkThemeController._();

  static const _prefKey = 'vynk_is_dark';

  final ValueNotifier<bool> isDarkNotifier = ValueNotifier<bool>(true);

  bool get isDark => isDarkNotifier.value;

  Future<void> loadSavedTheme() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getBool(_prefKey);
      if (saved != null && saved != isDarkNotifier.value) {
        isDarkNotifier.value = saved;
      }
    } catch (_) {}
  }

  Future<void> toggle() async {
    final nextDark = !isDarkNotifier.value;
    isDarkNotifier.value = nextDark;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_prefKey, nextDark);
    } catch (_) {}
  }

  Future<void> setDark(bool dark) async {
    if (isDarkNotifier.value == dark) return;
    isDarkNotifier.value = dark;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_prefKey, dark);
    } catch (_) {}
  }
}
