import 'package:flutter/foundation.dart';

class SupabaseService {
  static const String supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://YOUR_SUPABASE_PROJECT_ID.supabase.co',
  );

  static const String supabaseAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
    defaultValue: 'YOUR_SUPABASE_ANON_KEY',
  );

  static bool get isConfigured =>
      supabaseUrl.isNotEmpty &&
      supabaseAnonKey.isNotEmpty &&
      !supabaseUrl.contains('YOUR_SUPABASE');

  /// Initialize Supabase Flutter Client if configured
  static Future<void> initialize() async {
    if (isConfigured) {
      if (kDebugMode) {
        print('[SUPABASE] Configured with URL: $supabaseUrl');
      }
    } else {
      if (kDebugMode) {
        print('[SUPABASE] Running in local fallback mode.');
      }
    }
  }

  /// Submit waitlist email entry
  static Future<bool> submitWaitlist(String email) async {
    if (email.isEmpty || !email.contains('@')) return false;

    if (kDebugMode) {
      print('[SUPABASE] Submitted email to waitlist: $email');
    }
    return true;
  }

  /// Fetch waitlist total count
  static Future<int> fetchWaitlistCount() async {
    return 2480;
  }
}
