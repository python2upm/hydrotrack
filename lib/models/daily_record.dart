class DailyRecord {
  final int? id;
  final int userId;
  final String date;
  final int totalMl;
  final int effectiveGoalMl;
  final String? goalReachedAt;
  final bool goalMet;

  const DailyRecord({
    this.id,
    required this.userId,
    required this.date,
    this.totalMl = 0,
    required this.effectiveGoalMl,
    this.goalReachedAt,
    this.goalMet = false,
  });

  Map<String, dynamic> toMap() => {
    'id': id,
    'user_id': userId,
    'date': date,
    'total_ml': totalMl,
    'effective_goal_ml': effectiveGoalMl,
    'goal_reached_at': goalReachedAt,
    'goal_met': goalMet ? 1 : 0,
  };

  factory DailyRecord.fromMap(Map<String, dynamic> map) => DailyRecord(
    id: map['id'] as int?,
    userId: map['user_id'] as int,
    date: map['date'] as String,
    totalMl: map['total_ml'] as int,
    effectiveGoalMl: map['effective_goal_ml'] as int,
    goalReachedAt: map['goal_reached_at'] as String?,
    goalMet: (map['goal_met'] as int) == 1,
  );
}
