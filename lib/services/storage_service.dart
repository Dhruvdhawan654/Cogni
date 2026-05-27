import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/game_session.dart';
import '../models/user_profile.dart';

/// Handles all local data persistence via SharedPreferences.
class StorageService {
  static const _profileKey = 'user_profile';
  static const _sessionsKey = 'game_sessions';
  static const _notesKey = 'personal_notes';

  late SharedPreferences _prefs;

  Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
  }

  // ─── Profile ───
  Future<void> saveProfile(UserProfile profile) async {
    await _prefs.setString(_profileKey, jsonEncode(profile.toJson()));
  }

  UserProfile? getProfile() {
    final raw = _prefs.getString(_profileKey);
    if (raw == null) return null;
    return UserProfile.fromJson(jsonDecode(raw));
  }

  bool get hasProfile => _prefs.containsKey(_profileKey);

  // ─── Game Sessions ───
  Future<void> saveSession(GameSession session) async {
    final sessions = getSessions();
    sessions.add(session);
    final encoded = sessions.map((s) => jsonEncode(s.toJson())).toList();
    await _prefs.setStringList(_sessionsKey, encoded);
  }

  List<GameSession> getSessions() {
    final raw = _prefs.getStringList(_sessionsKey);
    if (raw == null) return [];
    return raw.map((s) => GameSession.fromJson(jsonDecode(s))).toList();
  }

  List<GameSession> getSessionsByType(String gameType) {
    return getSessions().where((s) => s.gameType == gameType).toList();
  }

  List<GameSession> getRecentSessions({int days = 7}) {
    final cutoff = DateTime.now().subtract(Duration(days: days));
    return getSessions().where((s) => s.playedAt.isAfter(cutoff)).toList();
  }

  // ─── Personal Notes ───
  Future<void> saveNotes(List<String> notes) async {
    await _prefs.setStringList(_notesKey, notes);
  }

  List<String> getNotes() {
    return _prefs.getStringList(_notesKey) ?? [];
  }
}
