class User {
  final int? id;
  final String username;
  final String passwordHash;
  final String salt;
  final String? displayName;
  final String unit;
  final String theme;
  final String tier;
  final String? tierSig;
  final String createdAt;

  const User({
    this.id,
    required this.username,
    required this.passwordHash,
    required this.salt,
    this.displayName,
    this.unit = 'ml',
    this.theme = 'system',
    this.tier = 'free',
    this.tierSig,
    required this.createdAt,
  });

  Map<String, dynamic> toMap() => {
    'id': id,
    'username': username,
    'password_hash': passwordHash,
    'salt': salt,
    'display_name': displayName,
    'unit': unit,
    'theme': theme,
    'tier': tier,
    'tier_sig': tierSig,
    'created_at': createdAt,
  };

  factory User.fromMap(Map<String, dynamic> map) => User(
    id: map['id'] as int?,
    username: map['username'] as String,
    passwordHash: map['password_hash'] as String,
    salt: map['salt'] as String,
    displayName: map['display_name'] as String?,
    unit: map['unit'] as String,
    theme: map['theme'] as String,
    tier: map['tier'] as String,
    tierSig: map['tier_sig'] as String?,
    createdAt: map['created_at'] as String,
  );
}
