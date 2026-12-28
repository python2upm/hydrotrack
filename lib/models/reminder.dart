class Reminder {
  final int? id;
  final int userId;
  final String time;
  final bool enabled;

  const Reminder({
    this.id,
    required this.userId,
    required this.time,
    this.enabled = true,
  });

  Map<String, dynamic> toMap() => {
    'id': id,
    'user_id': userId,
    'time': time,
    'enabled': enabled ? 1 : 0,
  };

  factory Reminder.fromMap(Map<String, dynamic> map) => Reminder(
    id: map['id'] as int?,
    userId: map['user_id'] as int,
    time: map['time'] as String,
    enabled: (map['enabled'] as int) == 1,
  );
}
