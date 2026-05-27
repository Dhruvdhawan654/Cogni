/// Represents the local user profile stored on device.
class UserProfile {
  String name;
  int age;
  DateTime createdAt;
  int totalGamesPlayed;
  int currentStreak; // consecutive days
  DateTime? lastPlayedDate;

  UserProfile({
    required this.name,
    this.age = 0,
    DateTime? createdAt,
    this.totalGamesPlayed = 0,
    this.currentStreak = 0,
    this.lastPlayedDate,
  }) : createdAt = createdAt ?? DateTime.now();

  Map<String, dynamic> toJson() => {
    'name': name,
    'age': age,
    'createdAt': createdAt.toIso8601String(),
    'totalGamesPlayed': totalGamesPlayed,
    'currentStreak': currentStreak,
    'lastPlayedDate': lastPlayedDate?.toIso8601String(),
  };

  factory UserProfile.fromJson(Map<String, dynamic> j) => UserProfile(
    name: j['name'] as String,
    age: j['age'] as int? ?? 0,
    createdAt: DateTime.parse(j['createdAt'] as String),
    totalGamesPlayed: j['totalGamesPlayed'] as int? ?? 0,
    currentStreak: j['currentStreak'] as int? ?? 0,
    lastPlayedDate: j['lastPlayedDate'] != null
        ? DateTime.parse(j['lastPlayedDate'] as String)
        : null,
  );
}
