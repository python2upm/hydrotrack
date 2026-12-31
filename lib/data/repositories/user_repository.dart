import 'package:sqflite/sqflite.dart';

import '../../models/hydro_enums.dart';
import '../../models/user.dart';
import '../database/database_helper.dart';
import 'database_validation.dart';

class UserRepository {
  UserRepository({DatabaseHelper? databaseHelper})
    : _databaseHelper = databaseHelper ?? DatabaseHelper.instance;

  final DatabaseHelper _databaseHelper;

  Future<int> createUser(User user) async {
    validateNonEmpty(user.username, 'username');
    validateNonEmpty(user.passwordHash, 'passwordHash');
    validateNonEmpty(user.salt, 'salt');
    validateNonEmpty(user.createdAt, 'createdAt');
    validateAllowed(user.unit, const ['ml', 'oz'], 'unit');
    validateAllowed(user.theme, const ['system', 'light', 'dark'], 'theme');
    validateAllowed(user.tier, const ['free', 'plus'], 'tier');

    final Database db = await _databaseHelper.database;
    final Map<String, dynamic> values = user.toMap();
    values.remove('id');
    return db.insert('users', values);
  }

  Future<User?> getUserById(int id) async {
    final Database db = await _databaseHelper.database;
    final List<Map<String, Object?>> rows = await db.query(
      'users',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    return rows.isEmpty ? null : User.fromMap(rows.first);
  }

  Future<User?> getUserByUsername(String username) async {
    final Database db = await _databaseHelper.database;
    final List<Map<String, Object?>> rows = await db.query(
      'users',
      where: 'username = ? COLLATE NOCASE',
      whereArgs: [username],
      limit: 1,
    );
    return rows.isEmpty ? null : User.fromMap(rows.first);
  }

  Future<int> updateUnit(int userId, WaterUnit unit) async {
    final db = await _databaseHelper.database;
    return db.update(
      'users',
      {'unit': unit.name},
      where: 'id = ?',
      whereArgs: [userId],
    );
  }

  Future<int> updateUser(User user) async {
    if (user.id == null) {
      throw ArgumentError.value(user.id, 'id', 'must not be null');
    }
    validateNonEmpty(user.username, 'username');
    validateNonEmpty(user.passwordHash, 'passwordHash');
    validateNonEmpty(user.salt, 'salt');
    validateNonEmpty(user.createdAt, 'createdAt');
    validateAllowed(user.unit, const ['ml', 'oz'], 'unit');
    validateAllowed(user.theme, const ['system', 'light', 'dark'], 'theme');
    validateAllowed(user.tier, const ['free', 'plus'], 'tier');

    final Database db = await _databaseHelper.database;
    final Map<String, dynamic> values = user.toMap();
    values.remove('id');
    return db.update('users', values, where: 'id = ?', whereArgs: [user.id]);
  }

  Future<int> deleteUser(int id) async {
    final Database db = await _databaseHelper.database;
    return db.delete('users', where: 'id = ?', whereArgs: [id]);
  }
}
