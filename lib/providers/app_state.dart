import 'package:flutter/material.dart';
import '../models/game_session.dart';
import '../models/user_profile.dart';
import '../services/storage_service.dart';
import '../services/ai_engine.dart';

/// Central app state managed by Provider.
class AppState extends ChangeNotifier {
  final StorageService _storage;
  final AIEngine _ai = AIEngine();

  UserProfile? _profile;
  List<GameSession> _sessions = [];
  List<String> _notes = [];
  bool _isLoaded = false;

  AppState(this._storage);

  // ─── Getters ───
  UserProfile? get profile => _profile;
  List<GameSession> get sessions => _sessions;
  List<String> get notes => _notes;
  bool get isLoaded => _isLoaded;
  bool get hasProfile => _profile != null;
  AIEngine get ai => _ai;

  /// Load data from local storage.
  Future<void> load() async {
    _profile = _storage.getProfile();
    _sessions = _storage.getSessions();
    _notes = _storage.getNotes();
    _isLoaded = true;
    notifyListeners();
  }

  /// Create or update user profile.
  Future<void> saveProfile(UserProfile profile) async {
    _profile = profile;
    await _storage.saveProfile(profile);
    notifyListeners();
  }

  /// Record a completed game session.
  Future<void> recordSession(GameSession session) async {
    _sessions.add(session);
    await _storage.saveSession(session);

    // Update profile stats
    if (_profile != null) {
      _profile!.totalGamesPlayed++;
      final today = DateTime.now();
      if (_profile!.lastPlayedDate != null) {
        final diff = today.difference(_profile!.lastPlayedDate!).inDays;
        if (diff == 1) {
          _profile!.currentStreak++;
        } else if (diff > 1) {
          _profile!.currentStreak = 1;
        }
      } else {
        _profile!.currentStreak = 1;
      }
      _profile!.lastPlayedDate = today;
      await _storage.saveProfile(_profile!);
    }
    notifyListeners();
  }

  /// Get recommended difficulty for a game type.
  int recommendedDifficulty(String gameType) {
    return _ai.recommendDifficulty(_sessions, gameType);
  }

  /// Get AI suggestion message.
  String get aiSuggestion => _ai.suggestion(_sessions);

  /// Get weak areas.
  List<String> get weakAreas => _ai.weakAreas(_sessions);

  // ─── Notes ───
  Future<void> addNote(String note) async {
    _notes.add(note);
    await _storage.saveNotes(_notes);
    notifyListeners();
  }

  Future<void> removeNote(int index) async {
    _notes.removeAt(index);
    await _storage.saveNotes(_notes);
    notifyListeners();
  }

  // ─── Analytics helpers ───
  List<GameSession> get recentSessions => _storage.getRecentSessions(days: 7);

  double averageAccuracy({String? gameType}) {
    final list = gameType != null
        ? _sessions.where((s) => s.gameType == gameType).toList()
        : _sessions;
    if (list.isEmpty) return 0;
    return list.map((s) => s.accuracy).reduce((a, b) => a + b) / list.length;
  }

  int totalGamesForType(String gameType) {
    return _sessions.where((s) => s.gameType == gameType).length;
  }
}
