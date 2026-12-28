class IntakeLog {
  final int? id;
  final int userId;
  final String date;
  final int volumeMl;
  final String loggedAt;
  final String source;

  const IntakeLog({
    this.id,
    required this.userId,
    required this.date,
    required this.volumeMl,
    required this.loggedAt,
    required this.source,
  });

  Map<String, dynamic> toMap() => {
    'id': id,
    'user_id': userId,
    'date': date,
    'volume_ml': volumeMl,
    'logged_at': loggedAt,
    'source': source,
  };

  factory IntakeLog.fromMap(Map<String, dynamic> map) => IntakeLog(
    id: map['id'] as int?,
    userId: map['user_id'] as int,
    date: map['date'] as String,
    volumeMl: map['volume_ml'] as int,
    loggedAt: map['logged_at'] as String,
    source: map['source'] as String,
  );
}
