import 'package:sqflite/sqflite.dart';

import '../../models/reminder.dart';
import '../database/database_helper.dart';
import 'database_validation.dart';

class ReminderRepository {
  ReminderRepository({DatabaseHelper? databaseHelper})
    : _databaseHelper = databaseHelper ?? DatabaseHelper.instance;

  final DatabaseHelper _databaseHelper;

  void _validate(Reminder reminder) {
    validateTime(reminder.time);
  }

  Future<int> insertReminder(Reminder reminder) async {
    _validate(reminder);
    final Database db = await _databaseHelper.database;
    final Map<String, dynamic> values = reminder.toMap();
    values.remove('id');
    return db.insert('reminders', values);
  }

  Future<List<Reminder>> getRemindersByUser(int userId) async {
    final Database db = await _databaseHelper.database;
    final List<Map<String, Object?>> rows = await db.query(
      'reminders',
      where: 'user_id = ?',
      whereArgs: [userId],
      orderBy: 'time ASC',
    );
    return rows.map(Reminder.fromMap).toList();
  }

  Future<int> updateReminder(Reminder reminder) async {
    if (reminder.id == null) {
      throw ArgumentError.value(reminder.id, 'id', 'must not be null');
    }
    _validate(reminder);
    final Database db = await _databaseHelper.database;
    final Map<String, dynamic> values = reminder.toMap();
    values.remove('id');
    return db.update(
      'reminders',
      values,
      where: 'id = ?',
      whereArgs: [reminder.id],
    );
  }

  Future<int> toggleReminderEnabled(int id, bool enabled) async {
    final Database db = await _databaseHelper.database;
    return db.update(
      'reminders',
      {'enabled': enabled ? 1 : 0},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<int> deleteReminder(int id) async {
    final Database db = await _databaseHelper.database;
    return db.delete('reminders', where: 'id = ?', whereArgs: [id]);
  }
}
