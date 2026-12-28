import 'package:sqflite/sqflite.dart';

import '../../models/goal_adjustment.dart';
import '../database/database_helper.dart';
import 'database_validation.dart';

class GoalAdjustmentRepository {
  GoalAdjustmentRepository({DatabaseHelper? databaseHelper})
    : _databaseHelper = databaseHelper ?? DatabaseHelper.instance;

  final DatabaseHelper _databaseHelper;

  void _validate(GoalAdjustment adjustment) {
    validateDate(adjustment.date);
    if (adjustment.exerciseOn &&
        (adjustment.exerciseMinutes == null ||
            adjustment.exerciseMinutes! <= 0)) {
      throw ArgumentError(
        'exerciseMinutes must be greater than 0 when exerciseOn is true',
      );
    }
  }

  Future<int> upsertAdjustment(GoalAdjustment adjustment) async {
    _validate(adjustment);
    final Database db = await _databaseHelper.database;
    final Map<String, dynamic> values = adjustment.toMap();
    values.remove('id');
    return db.insert(
      'goal_adjustments',
      values,
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<GoalAdjustment?> getAdjustmentByDate(int userId, String date) async {
    validateDate(date);
    final Database db = await _databaseHelper.database;
    final List<Map<String, Object?>> rows = await db.query(
      'goal_adjustments',
      where: 'user_id = ? AND date = ?',
      whereArgs: [userId, date],
      limit: 1,
    );
    return rows.isEmpty ? null : GoalAdjustment.fromMap(rows.first);
  }

  Future<int> deleteAdjustment(int userId, String date) async {
    validateDate(date);
    final Database db = await _databaseHelper.database;
    return db.delete(
      'goal_adjustments',
      where: 'user_id = ? AND date = ?',
      whereArgs: [userId, date],
    );
  }
}
