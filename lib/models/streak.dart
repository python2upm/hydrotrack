class Streak {
  final int userId;
  final int currentStreak;
  final int longestStreak;
  final String? lastEvaluatedDate;

  const Streak({
    required this.userId,
    this.currentStreak = 0,
    this.longestStreak = 0,
    this.lastEvaluatedDate,
  });

  Map<String, dynamic> toMap() => {
    'user_id': userId,
    'current_streak': currentStreak,
    'longest_streak': longestStreak,
    'last_evaluated_date': lastEvaluatedDate,
  };

  factory Streak.fromMap(Map<String, dynamic> map) => Streak(
    userId: map['user_id'] as int,
    currentStreak: map['current_streak'] as int,
    longestStreak: map['longest_streak'] as int,
    lastEvaluatedDate: map['last_evaluated_date'] as String?,
  );
}
