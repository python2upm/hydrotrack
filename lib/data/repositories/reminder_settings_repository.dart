import 'package:sqflite/sqflite.dart';

import '../../models/reminder_settings.dart';
import '../database/database_helper.dart';
import 'database_validation.dart';

class ReminderSettingsRepository {
  ReminderSettingsRepository({DatabaseHelper? databaseHelper})
    : _databaseHelper = databaseHelper ?? DatabaseHelper.instance;

  final DatabaseHelper _databaseHelper;

  void _validate(ReminderSettings settings) {
    validateAllowed(settings.mode, const ['every', 'times'], 'mode');
    validateRange(settings.intervalHours, 1, 4, 'intervalHours');
    validateTime(settings.activeStart, 'activeStart');
    validateTime(settings.activeEnd, 'activeEnd');
    if (settings.activeStart == settings.activeEnd) {
      throw ArgumentError('activeStart and activeEnd must not be equal');
    }
  }

  Future<ReminderSettings?> getByUserId(int userId) async {
    final Database db = await _databaseHelper.database;
    final List<Map<String, Object?>> rows = await db.query(
      'reminder_settings',
      where: 'user_id = ?',
      whereArgs: [userId],
      limit: 1,
    );
    return rows.isEmpty ? null : ReminderSettings.fromMap(rows.first);
  }

  Future<ReminderSettings> getOrCreateForUser(int userId) async {
    final saved = await getByUserId(userId);
    if (saved != null) return saved;

    // Repair a missing trigger-created row without overwriting a concurrent save.
    final db = await _databaseHelper.database;
    await db.insert('reminder_settings', {
      'user_id': userId,
    }, conflictAlgorithm: ConflictAlgorithm.ignore);
    return await getByUserId(userId) ??
        (throw StateError('Missing reminder settings'));
  }

  Future<int> updateReminderSettings(
    ReminderSettings settings, {
    ReminderSettings? expected,
  }) async {
    _validate(settings);
    final Database db = await _databaseHelper.database;
    final Map<String, dynamic> values = settings.toMap();
    values.remove('user_id');
    // Match the version the editor saw in the same statement as the write.
    final match = {...?expected?.toMap(), 'user_id': settings.userId};
    return db.update(
      'reminder_settings',
      values,
      where: match.keys.map((key) => '$key = ?').join(' AND '),
      whereArgs: match.values.toList(),
    );
  }
}
