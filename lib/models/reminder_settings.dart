class ReminderSettings {
  final int userId;
  final String mode;
  final int intervalHours;
  final String activeStart;
  final String activeEnd;
  final bool morningCheckin;
  final bool vibrationOnly;
  final bool pauseAtGoal;

  const ReminderSettings({
    required this.userId,
    this.mode = 'every',
    this.intervalHours = 2,
    this.activeStart = '07:00',
    this.activeEnd = '23:00',
    this.morningCheckin = true,
    this.vibrationOnly = true,
    this.pauseAtGoal = true,
  });

  Map<String, dynamic> toMap() => {
    'user_id': userId,
    'mode': mode,
    'interval_hours': intervalHours,
    'active_start': activeStart,
    'active_end': activeEnd,
    'morning_checkin': morningCheckin ? 1 : 0,
    'vibration_only': vibrationOnly ? 1 : 0,
    'pause_at_goal': pauseAtGoal ? 1 : 0,
  };

  factory ReminderSettings.fromMap(Map<String, dynamic> map) =>
      ReminderSettings(
        userId: map['user_id'] as int,
        mode: map['mode'] as String,
        intervalHours: map['interval_hours'] as int,
        activeStart: map['active_start'] as String,
        activeEnd: map['active_end'] as String,
        morningCheckin: (map['morning_checkin'] as int) == 1,
        vibrationOnly: (map['vibration_only'] as int) == 1,
        pauseAtGoal: (map['pause_at_goal'] as int) == 1,
      );
}
