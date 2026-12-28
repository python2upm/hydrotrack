import 'package:sqflite/sqflite.dart';

import '../../models/daily_record.dart';
import '../database/database_helper.dart';
import 'database_validation.dart';

class DailyRecordRepository {
  DailyRecordRepository({DatabaseHelper? databaseHelper})
    : _databaseHelper = databaseHelper ?? DatabaseHelper.instance;

  final DatabaseHelper _databaseHelper;

  void _validate(DailyRecord record) {
    validateDate(record.date);
    if (record.totalMl < 0) {
      throw ArgumentError.value(
        record.totalMl,
        'totalMl',
        'must not be negative',
      );
    }
    validateRange(record.effectiveGoalMl, 500, 10000, 'effectiveGoalMl');
  }

  Future<int> upsertDailyRecord(DailyRecord record) async {
    _validate(record);
    final Database db = await _databaseHelper.database;
    final Map<String, dynamic> values = record.toMap();
    values.remove('id');
    return db.insert(
      'daily_records',
      values,
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<DailyRecord?> getDailyRecord(int userId, String date) async {
    validateDate(date);
    final Database db = await _databaseHelper.database;
    final List<Map<String, Object?>> rows = await db.query(
      'daily_records',
      where: 'user_id = ? AND date = ?',
      whereArgs: [userId, date],
      limit: 1,
    );
    return rows.isEmpty ? null : DailyRecord.fromMap(rows.first);
  }

  Future<List<DailyRecord>> getRecordsByDateRange(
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
      'daily_records',
      where: 'user_id = ? AND date >= ? AND date <= ?',
      whereArgs: [userId, startDate, endDate],
      orderBy: 'date ASC',
    );
    return rows.map(DailyRecord.fromMap).toList();
  }
}
