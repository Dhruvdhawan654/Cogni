import 'package:supabase_flutter/supabase_flutter.dart';
import '../core/supabase_config.dart';
import '../models/patient_profile.dart';

class DatabaseTestResult {
  final bool success;
  final String message;
  final dynamic data;

  DatabaseTestResult({
    required this.success,
    required this.message,
    this.data,
  });
}

class SupabaseService {
  final SupabaseClient? _client;

  SupabaseService([SupabaseClient? client])
      : _client = client ?? SupabaseConfig.client;

  SupabaseClient? get client => _client;

  User? get currentUser => _client?.auth.currentUser;

  Session? get currentSession => _client?.auth.currentSession;

  bool get isAuthenticated => currentUser != null;

  Stream<AuthState>? get authStateChanges => _client?.auth.onAuthStateChange;

  /// Sign up a new patient with email and password
  Future<AuthResponse> signUp({
    required String email,
    required String password,
    String? fullName,
  }) async {
    final client = _client;
    if (client == null) {
      throw const AuthException('Supabase client is not configured.');
    }

    try {
      final response = await client.auth.signUp(
        email: email.trim(),
        password: password,
        data: fullName != null && fullName.trim().isNotEmpty
            ? {'full_name': fullName.trim()}
            : null,
      );
      return response;
    } on AuthException {
      rethrow;
    } catch (e) {
      throw AuthException('An unexpected error occurred during sign up: $e');
    }
  }

  /// Sign in an existing patient
  Future<AuthResponse> signInWithPassword({
    required String email,
    required String password,
  }) async {
    final client = _client;
    if (client == null) {
      throw const AuthException('Supabase client is not configured.');
    }

    try {
      final response = await client.auth.signInWithPassword(
        email: email.trim(),
        password: password,
      );
      return response;
    } on AuthException {
      rethrow;
    } catch (e) {
      throw AuthException('An unexpected error occurred during sign in: $e');
    }
  }

  /// Sign out current session
  Future<void> signOut() async {
    await _client?.auth.signOut();
  }

  /// Send password reset email
  Future<void> sendPasswordReset(String email) async {
    final client = _client;
    if (client == null) {
      throw const AuthException('Supabase client is not configured.');
    }
    await client.auth.resetPasswordForEmail(email.trim());
  }

  /// Fetch a patient profile by user id
  Future<PatientProfile?> getProfile(String userId) async {
    final client = _client;
    if (client == null) return null;

    try {
      final data = await client
          .from('profiles')
          .select()
          .eq('id', userId)
          .maybeSingle();

      if (data == null) return null;
      return PatientProfile.fromMap(data);
    } catch (e) {
      return null;
    }
  }

  /// Check if the user already has a completed profile row
  Future<bool> hasProfile(String userId) async {
    final profile = await getProfile(userId);
    return profile != null;
  }

  /// Create or update a patient profile in the `profiles` table
  Future<void> saveProfile(PatientProfile profile) async {
    final client = _client;
    if (client == null) {
      throw Exception('Supabase client is not configured.');
    }

    await client.from('profiles').upsert(profile.toMap());
  }

  /// Tests access to the Supabase database by pinging the `game_types` table.
  Future<DatabaseTestResult> testDatabaseAccess() async {
    final client = _client;
    if (client == null || !SupabaseConfig.isConfigured) {
      return DatabaseTestResult(
        success: false,
        message: 'Supabase client is not initialized or configured.',
      );
    }

    try {
      final response = await client.from('game_types').select().limit(5);
      return DatabaseTestResult(
        success: true,
        message: 'Database query successful! Connected to "game_types" table.',
        data: response,
      );
    } on PostgrestException catch (e) {
      return DatabaseTestResult(
        success: false,
        message: 'Postgrest error (${e.code}): ${e.message}',
      );
    } catch (e) {
      return DatabaseTestResult(
        success: false,
        message: 'Unexpected error: $e',
      );
    }
  }
}
