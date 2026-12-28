class UserBadge {
  final int? id;
  final int userId;
  final int badgeId;
  final String earnedAt;

  const UserBadge({
    this.id,
    required this.userId,
    required this.badgeId,
    required this.earnedAt,
  });

  Map<String, dynamic> toMap() => {
    'id': id,
    'user_id': userId,
    'badge_id': badgeId,
    'earned_at': earnedAt,
  };

  factory UserBadge.fromMap(Map<String, dynamic> map) => UserBadge(
    id: map['id'] as int?,
    userId: map['user_id'] as int,
    badgeId: map['badge_id'] as int,
    earnedAt: map['earned_at'] as String,
  );
}
