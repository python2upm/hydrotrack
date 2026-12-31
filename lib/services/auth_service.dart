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