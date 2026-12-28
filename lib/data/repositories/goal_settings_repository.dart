import 'package:sqflite/sqflite.dart';

import '../../models/goal_settings.dart';
import '../database/database_helper.dart';
import 'database_validation.dart';

class GoalSettingsRepository {
  GoalSettingsRepository({DatabaseHelper? databaseHelper})
    : _databaseHelper = databaseHelper ?? DatabaseHelper.instance;

  final DatabaseHelper _databaseHelper;

  Future<GoalSettings?> getByUserId(int userId) async {
    final Database db = await _databaseHelper.database;
    final List<Map<String, Object?>> rows = await db.query(
      'goal_settings',
      where: 'user_id = ?',
      whereArgs: [userId],
      limit: 1,
    );
    return rows.isEmpty ? null : GoalSettings.fromMap(rows.first);
  }

  Future<int> updateBaseGoal(int userId, int baseGoalMl) async {
    validateRange(baseGoalMl, 500, 10000, 'baseGoalMl');
    final Database db = await _databaseHelper.database;
    return db.update(
      'goal_settings',
      {'base_goal_ml': baseGoalMl},
      where: 'user_id = ?',
      whereArgs: [userId],
    );
  }
}
