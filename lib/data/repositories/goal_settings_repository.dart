import 'package:sqflite/sqflite.dart';

import '../../models/goal_settings.dart';
import '../../models/hydro_enums.dart';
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

  // The users trigger normally creates this row. Repair missing settings
  // with SQLite's default without replacing another writer's saved goal.
  Future<GoalSettings> loadOrCreate(int userId) async {
    final existing = await getByUserId(userId);
    if (existing != null) return existing;
    final db = await _databaseHelper.database;
    await db.insert('goal_settings', {
      'user_id': userId,
    }, conflictAlgorithm: ConflictAlgorithm.ignore);
    final goal = await getByUserId(userId);
    if (goal == null) throw StateError('Missing goal settings');
    return goal;
  }

  Future<int> updateBaseGoal(
    int userId,
    int baseGoalMl, {
    WaterUnit? unit,
  }) async {
    validateRange(
      baseGoalMl,
      GoalSettings.minMl,
      GoalSettings.maxMl,
      'baseGoalMl',
    );
    final Database db = await _databaseHelper.database;
    return db.transaction((txn) async {
      final count = await _updateGoal(txn, userId, baseGoalMl);
      if (count == 1 && unit != null) {
        final changed = await txn.update(
          'users',
          {'unit': unit.name},
          where: 'id = ?',
          whereArgs: [userId],
        );
        if (changed != 1) throw StateError('Unit was not updated');
      }
      return count;
    });
  }

  // Read the unit and apply the reply in the same transaction, even if the
  // app is changing preferences while a background reply is being delivered.
  Future<({WaterUnit unit, int? ml})> applyGoalReply(
    int userId,
    String text,
  ) async {
    final db = await _databaseHelper.database;
    return db.transaction((txn) async {
      final rows = await txn.query(
        'users',
        columns: ['unit'],
        where: 'id = ?',
        whereArgs: [userId],
      );
      if (rows.isEmpty) throw StateError('Unknown check-in user');
      final unit = WaterUnit.values.byName(rows.single['unit'] as String);
      final ml = unit.parseGoalInput(text).ml;
      if (ml != null && await _updateGoal(txn, userId, ml) != 1) {
        throw StateError('Goal was not updated');
      }
      return (unit: unit, ml: ml);
    });
  }

  Future<int> _updateGoal(DatabaseExecutor db, int userId, int ml) => db.update(
    'goal_settings',
    {'base_goal_ml': ml},
    where: 'user_id = ?',
    whereArgs: [userId],
  );
}
