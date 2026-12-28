import 'package:sqflite/sqflite.dart';

import '../../models/user_badge.dart';
import '../database/database_helper.dart';

class UserBadgeRepository {
  UserBadgeRepository({DatabaseHelper? databaseHelper})
    : _databaseHelper = databaseHelper ?? DatabaseHelper.instance;

  final DatabaseHelper _databaseHelper;

  Future<int> awardBadge(UserBadge userBadge) async {
    final Database db = await _databaseHelper.database;
    final Map<String, dynamic> values = userBadge.toMap();
    values.remove('id');
    return db.insert(
      'user_badges',
      values,
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
  }

  Future<List<UserBadge>> getEarnedBadgesByUser(int userId) async {
    final Database db = await _databaseHelper.database;
    final List<Map<String, Object?>> rows = await db.query(
      'user_badges',
      where: 'user_id = ?',
      whereArgs: [userId],
      orderBy: 'earned_at ASC',
    );
    return rows.map(UserBadge.fromMap).toList();
  }
}
