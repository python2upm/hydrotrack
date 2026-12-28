import 'package:sqflite/sqflite.dart';

import '../../models/intake_log.dart';
import '../database/database_helper.dart';
import 'database_validation.dart';

class IntakeLogRepository {
  IntakeLogRepository({DatabaseHelper? databaseHelper})
    : _databaseHelper = databaseHelper ?? DatabaseHelper.instance;

  final DatabaseHelper _databaseHelper;

  Future<int> insertLog(IntakeLog log) async {
    validateDate(log.date);
    if (log.volumeMl <= 0) {
      throw ArgumentError.value(
        log.volumeMl,
        'volumeMl',
        'must be greater than 0',
      );
    }
    validateNonEmpty(log.loggedAt, 'loggedAt');
    validateAllowed(log.source, const [
      'quick',
      'hold',
      'custom',
      'notification',
    ], 'source');

    final Database db = await _databaseHelper.database;
    final Map<String, dynamic> values = log.toMap();
    values.remove('id');
    return db.insert('intake_logs', values);
  }

  Future<List<IntakeLog>> getLogsByUserAndDate(int userId, String date) async {
    validateDate(date);
    final Database db = await _databaseHelper.database;
    final List<Map<String, Object?>> rows = await db.query(
      'intake_logs',
      where: 'user_id = ? AND date = ?',
      whereArgs: [userId, date],
      orderBy: 'logged_at ASC',
    );
    return rows.map(IntakeLog.fromMap).toList();
  }

  Future<List<IntakeLog>> getLogsByDateRange(
    int userId,
    String startDate,
    String endDate,
  ) async {
    validateDate(startDate, 'startDate');
    validateDate(endDate, 'endDate');
    if (startDate.compareTo(endDate) > 0) {
      throw ArgumentError('startDate must not be after endDate');
    }

    final Database db = await _databaseHelper.database;
    final List<Map<String, Object?>> rows = await db.query(
      'intake_logs',
      where: 'user_id = ? AND date >= ? AND date <= ?',
      whereArgs: [userId, startDate, endDate],
      orderBy: 'date ASC, logged_at ASC',
    );
    return rows.map(IntakeLog.fromMap).toList();
  }

  Future<int> updateLog(IntakeLog log) async {
    if (log.id == null) {
      throw ArgumentError.value(log.id, 'id', 'must not be null');
    }
    validateDate(log.date);
    if (log.volumeMl <= 0) {
      throw ArgumentError.value(
        log.volumeMl,
        'volumeMl',
        'must be greater than 0',
      );
    }
    validateNonEmpty(log.loggedAt, 'loggedAt');
    validateAllowed(log.source, const [
      'quick',
      'hold',
      'custom',
      'notification',
    ], 'source');

    final Database db = await _databaseHelper.database;
    final Map<String, dynamic> values = log.toMap();
    values.remove('id');
    return db.update(
      'intake_logs',
      values,
      where: 'id = ?',
      whereArgs: [log.id],
    );
  }

  Future<int> deleteLog(int id) async {
    final Database db = await _databaseHelper.database;
    return db.delete('intake_logs', where: 'id = ?', whereArgs: [id]);
  }

  Future<int> getDailyTotalMl(int userId, String date) async {
    validateDate(date);
    final Database db = await _databaseHelper.database;
    final List<Map<String, Object?>> rows = await db.rawQuery(
      'SELECT COALESCE(SUM(volume_ml), 0) AS total FROM intake_logs '
      'WHERE user_id = ? AND date = ?',
      [userId, date],
    );
    return rows.first['total'] as int;
  }
}
