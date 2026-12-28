class GoalAdjustment {
  final int? id;
  final int userId;
  final String date;
  final bool exerciseOn;
  final int? exerciseMinutes;
  final bool hotWeatherOn;

  const GoalAdjustment({
    this.id,
    required this.userId,
    required this.date,
    this.exerciseOn = false,
    this.exerciseMinutes = 0,
    this.hotWeatherOn = false,
  });

  Map<String, dynamic> toMap() => {
    'id': id,
    'user_id': userId,
    'date': date,
    'exercise_on': exerciseOn ? 1 : 0,
    'exercise_minutes': exerciseMinutes,
    'hot_weather_on': hotWeatherOn ? 1 : 0,
  };

  factory GoalAdjustment.fromMap(Map<String, dynamic> map) => GoalAdjustment(
    id: map['id'] as int?,
    userId: map['user_id'] as int,
    date: map['date'] as String,
    exerciseOn: (map['exercise_on'] as int) == 1,
    exerciseMinutes: map['exercise_minutes'] as int?,
    hotWeatherOn: (map['hot_weather_on'] as int) == 1,
  );
}
