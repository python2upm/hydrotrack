import 'package:sqflite/sqflite.dart';

import '../../models/reminder.dart';
import '../database/database_helper.dart';
import 'database_validation.dart';

class ReminderRepository {
  ReminderRepository({DatabaseHelper? databaseHelper})
    : _databaseHelper = databaseHelper ?? DatabaseHelper.instance;

  final DatabaseHelper _databaseHelper;

  static bool isDuplicateTime(Object error) =>
      error is DatabaseException && error.isUniqueConstraintError();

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

  Future<int> updateReminder(Reminder reminder, {Reminder? expected}) async {
    if (reminder.id == null) {
      throw ArgumentError.value(reminder.id, 'id', 'must not be null');
    }
    _validate(reminder);
    final Database db = await _databaseHelper.database;
    final Map<String, dynamic> values = reminder.toMap();
    values.remove('id');
    values.remove('user_id');
    final match = _match(reminder.id!, reminder.userId, expected);
    return db.update(
      'reminders',
      values,
      where: match.where,
      whereArgs: match.args,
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

  Future<int> deleteReminder(int id, {int? userId, Reminder? expected}) async {
    final Database db = await _databaseHelper.database;
    final match = _match(id, userId, expected);
    return db.delete('reminders', where: match.where, whereArgs: match.args);
  }

  // A stale editor must not overwrite or delete a more recent time or toggle.
  ({String where, List<Object?> args}) _match(
    int id,
    int? userId,
    Reminder? expected,
  ) {
    final fields = {...?expected?.toMap(), 'id': id, 'user_id': ?userId};
    return (
      where: fields.keys.map((key) => '$key = ?').join(' AND '),
      args: fields.values.toList(),
    );
  }
}
