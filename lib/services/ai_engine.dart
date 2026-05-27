import '../models/game_session.dart';

/// On-device adaptive AI engine.
///
/// Uses a simple adaptive scoring algorithm that analyses recent
/// performance (accuracy, speed, consistency) and decides whether
/// to increase, maintain, or decrease difficulty.
class AIEngine {
  /// Returns the recommended difficulty (1-3) for the next round
  /// of [gameType], given the player's history.
  int recommendDifficulty(List<GameSession> history, String gameType) {
    final sessions = history.where((s) => s.gameType == gameType).toList();
    if (sessions.isEmpty) return 1; // start easy

    // Take the last 5 sessions for this game type
    final recent = sessions.length > 5
        ? sessions.sublist(sessions.length - 5)
        : sessions;

    final avgAccuracy = recent.map((s) => s.accuracy).reduce((a, b) => a + b) / recent.length;
    final avgTime = recent.map((s) => s.durationSeconds).reduce((a, b) => a + b) / recent.length;
    final lastDifficulty = recent.last.difficultyLevel;

    // ─── Adaptive rules ───
    // High accuracy + fast → increase difficulty
    if (avgAccuracy >= 85 && avgTime < _expectedTime(lastDifficulty) * 0.8) {
      return (lastDifficulty + 1).clamp(1, 3);
    }
    // Good accuracy → maintain
    if (avgAccuracy >= 65) {
      return lastDifficulty;
    }
    // Low accuracy → decrease
    return (lastDifficulty - 1).clamp(1, 3);
  }

  /// Returns a sorted list of game types by weakness (worst accuracy first).
  List<String> weakAreas(List<GameSession> history) {
    final Map<String, List<double>> accuracyMap = {};
    for (final s in history) {
      accuracyMap.putIfAbsent(s.gameType, () => []).add(s.accuracy);
    }
    final averages = accuracyMap.entries.map((e) {
      final avg = e.value.reduce((a, b) => a + b) / e.value.length;
      return MapEntry(e.key, avg);
    }).toList()
      ..sort((a, b) => a.value.compareTo(b.value));

    return averages.map((e) => e.key).toList();
  }

  /// Returns a motivational suggestion based on recent performance.
  String suggestion(List<GameSession> history) {
    if (history.isEmpty) {
      return 'Welcome! Start with any game to begin your brain training journey. 🧠';
    }
    final weak = weakAreas(history);
    if (weak.isEmpty) return 'Great job! Keep training every day!';

    final weakest = _gameLabel(weak.first);
    final recent = history.where((s) => s.gameType == weak.first).toList();
    final avgAcc = recent.isEmpty
        ? 0.0
        : recent.map((s) => s.accuracy).reduce((a, b) => a + b) / recent.length;

    if (avgAcc < 50) {
      return 'Let\'s practice $weakest — a little more practice will make a big difference! 💪';
    }
    return 'You\'re doing well! Try some $weakest to strengthen that area. 🌟';
  }

  double _expectedTime(int difficulty) {
    switch (difficulty) {
      case 1: return 30.0;
      case 2: return 45.0;
      case 3: return 60.0;
      default: return 30.0;
    }
  }

  String _gameLabel(String gameType) {
    switch (gameType) {
      case 'pattern': return 'Pattern Recognition';
      case 'card_match': return 'Card Matching';
      case 'sequence': return 'Sequence Recall';
      case 'word': return 'Word Recall';
      default: return gameType;
    }
  }
}
