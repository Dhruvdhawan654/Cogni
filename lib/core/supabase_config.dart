import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class SupabaseConfig {
  /// Supabase Project URL (e.g. 'https://xyzcompany.supabase.co')
  /// Replace with your actual project URL from the Supabase dashboard (Project Settings -> API).
  static const String supabaseUrl = 'https://wrjkstqofjqletfjfsig.supabase.co';

  /// Supabase Public Anon / Publishable Key
  /// Replace with your project's anon or publishable key from the Supabase dashboard (Project Settings -> API).
  static const String supabaseAnonKey = 'sb_publishable_71QahY8brJepW_85Rpm6ew_VP-eUFRh';

  /// Whether Supabase credentials have been configured.
  static bool get isConfigured =>
      supabaseUrl.trim().isNotEmpty &&
      !supabaseUrl.contains('YOUR_SUPABASE') &&
      supabaseAnonKey.trim().isNotEmpty &&
      !supabaseAnonKey.contains('YOUR_SUPABASE');

  /// Initializes Supabase if credentials are provided.
  static Future<void> initialize() async {
    if (!isConfigured) {
      debugPrint(
        '⚠️ Supabase is not configured yet. '
        'Please enter your Supabase URL and Anon Key in lib/core/supabase_config.dart.',
      );
      return;
    }

    await Supabase.initialize(
      url: supabaseUrl.trim(),
      anonKey: supabaseAnonKey.trim(), // ignore: deprecated_member_use
    );
    debugPrint('✅ Supabase initialized successfully.');
  }

  /// Convenience getter for the Supabase client.
  /// Returns null if Supabase has not been initialized with valid credentials.
  static SupabaseClient? get client {
    try {
      return Supabase.instance.client;
    } catch (_) {
      return null;
    }
  }
}
