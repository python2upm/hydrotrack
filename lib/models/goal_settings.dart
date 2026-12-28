class GoalSettings {
  final int userId;
  final int baseGoalMl;

  const GoalSettings({required this.userId, this.baseGoalMl = 2000});

  Map<String, dynamic> toMap() => {
    'user_id': userId,
    'base_goal_ml': baseGoalMl,
  };

  factory GoalSettings.fromMap(Map<String, dynamic> map) => GoalSettings(
    userId: map['user_id'] as int,
    baseGoalMl: map['base_goal_ml'] as int,
  );
}
