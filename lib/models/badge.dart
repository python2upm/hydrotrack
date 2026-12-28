class Badge {
  final int? id;
  final int days;
  final String name;

  const Badge({this.id, required this.days, required this.name});

  Map<String, dynamic> toMap() => {'id': id, 'days': days, 'name': name};

  factory Badge.fromMap(Map<String, dynamic> map) => Badge(
    id: map['id'] as int?,
    days: map['days'] as int,
    name: map['name'] as String,
  );
}
