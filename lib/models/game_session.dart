/// Represents a single game play session.
class GameSession {
  final String id;
  final String gameType;      // e.g. 'pattern', 'card_match', 'sequence', 'word'
  final int difficultyLevel;  // 1 = easy, 2 = medium, 3 = hard
  final int score;
  final int totalPossible;
  final int durationSeconds;
  final int correctAnswers;
  final int wrongAnswers;
  final DateTime playedAt;

  GameSession({
    required this.id,
    required this.gameType,
    required this.difficultyLevel,
    required this.score,
    required this.totalPossible,
    required this.durationSeconds,
    required this.correctAnswers,
    required this.wrongAnswers,
    required this.playedAt,
  });

  double get accuracy =>
      totalPossible > 0 ? (correctAnswers / totalPossible) * 100 : 0;

  Map<String, dynamic> toJson() => {
    'id': id,
    'gameType': gameType,
    'difficultyLevel': difficultyLevel,
    'score': score,
    'totalPossible': totalPossible,
    'durationSeconds': durationSeconds,
    'correctAnswers': correctAnswers,
    'wrongAnswers': wrongAnswers,
    'playedAt': playedAt.toIso8601String(),
  };

  factory GameSession.fromJson(Map<String, dynamic> j) => GameSession(
    id: j['id'] as String,
    gameType: j['gameType'] as String,
    difficultyLevel: j['difficultyLevel'] as int,
    score: j['score'] as int,
    totalPossible: j['totalPossible'] as int,
    durationSeconds: j['durationSeconds'] as int,
    correctAnswers: j['correctAnswers'] as int,
    wrongAnswers: j['wrongAnswers'] as int,
    playedAt: DateTime.parse(j['playedAt'] as String),
  );
}
