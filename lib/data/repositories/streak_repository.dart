import 'package:sqflite/sqflite.dart';

import '../../models/streak.dart';
import '../database/database_helper.dart';

class StreakRepository {
  StreakRepository({DatabaseHelper? databaseHelper})
    : _databaseHelper = databaseHelper ?? DatabaseHelper.instance;

  final DatabaseHelper _databaseHelper;

  Future<Streak?> getByUserId(int userId) async {
    final Database db = await _databaseHelper.database;
    final List<Map<String, Object?>> rows = await db.query(
      'streaks',
      where: 'user_id = ?',
      whereArgs: [userId],
      limit: 1,
    );
    return rows.isEmpty ? null : Streak.fromMap(rows.first);
  }

  Future<int> updateStreak(Streak streak) async {
    if (streak.currentStreak < 0) {
      throw ArgumentError.value(
        streak.currentStreak,
        'currentStreak',
        'must not be negative',
      );
    }
    if (streak.longestStreak < 0) {
      throw ArgumentError.value(
        streak.longestStreak,
        'longestStreak',
        'must not be negative',
      );
    }

    final Database db = await _databaseHelper.database;
    final Map<String, dynamic> values = streak.toMap();
    values.remove('user_id');
    return db.update(
      'streaks',
      values,
      where: 'user_id = ?',
      whereArgs: [streak.userId],
    );
  }
}
