import '../data/repositories/repositories.dart';
import '../models/user.dart';
import 'password_hasher.dart';

class AuthException implements Exception {
  final String message;
  const AuthException(this.message);
}

class AuthService {
  AuthService({UserRepository? users}) : _users = users ?? UserRepository();

  final UserRepository _users;

//register a new user w salted pw hash and persist to db (SQLite)
//throws authexception on validation errors or duplicate usernames
Future<User> register({
    required String displayName,
    required String username,
    required String password,
  }) async {
    final trimmedName = displayName.trim();
    final normalized = username.trim().toLowerCase();

    if (trimmedName.isEmpty) {
      throw const AuthException('Enter your display name.');
    }
    if (normalized.isEmpty) {
      throw const AuthException('Enter your email or username.');
    }
    if (password.length < 4) {
      throw const AuthException('Password must be at least 4 characters.');
    }
    //case-sensitive lookup via UserRepository
    final existing = await _users.getUserByUsername(normalized);
    if (existing != null) {
      throw const AuthException('That username is already taken.');
    }

    //generate unique salt per user bfr hashing
    final salt = PasswordHasher.generateSalt();
    final passwordHash = PasswordHasher.hash(password, salt);

    final id = await _users.createUser(
      User(
        username: normalized,
        passwordHash: passwordHash,
        salt: salt,
        displayName: trimmedName,
        createdAt: DateTime.now().toIso8601String(),
      ),
    );

    final user = await _users.getUserById(id);
    if (user == null) {
      throw const AuthException('Account created, please sign in.');
    }
    return user;
  }

//login an existing user
  Future<User> login ({
    required String username,
    required String password,
  })
async {
  final normalized = username.trim().toLowerCase();
  if (normalized.isEmpty){
    throw const AuthException('Enter your email or username.');
  }
  if (password.isEmpty){
    throw const AuthException('Enter your password.');
  }
  
  final user = await _users.getUserByUsername(normalized);
  if (user == null){
    throw const AuthException('No account found with that username.');
  }

  final valid = PasswordHasher.verify(
    password,
    user.salt,
    user.passwordHash,
  );
  if (!valid){
    throw const AuthException('Incorrect password. Please try again.');
  }

  return user;
}
}