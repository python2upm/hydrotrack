class DrinkEntry {
  final String id;
  int ml;
  DateTime timestamp;
  final String source;

  DrinkEntry({
    required this.id,
    required this.ml,
    required this.timestamp,
    this.source = 'custom',
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'ml': ml,
      'timestamp': timestamp.toIso8601String(),
      'source': source,
    };
  }

  factory DrinkEntry.fromMap(Map<String, dynamic> map) {
    return DrinkEntry(
      id: map['id'] as String,
      ml: map['ml'] as int,
      timestamp: DateTime.parse(map['timestamp'] as String),
      source: map['source'] as String? ?? 'custom',
    );
  }
}
