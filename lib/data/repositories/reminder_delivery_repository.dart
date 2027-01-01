import 'package:sqflite/sqflite.dart';

import '../../models/goal_settings.dart';
import '../../models/hydro_enums.dart';
import '../../models/intake_input.dart';
import '../../models/intake_log.dart';
import '../database/database_helper.dart';

typedef ReminderResult = ({int userId, String message, bool saved});

/// Shared by the app, Android alarms and notification action isolates.
/// Only the latest banner of each kind has a valid reply ID. Consuming it
/// and applying the action in one transaction makes duplicate taps harmless.
class ReminderDeliveryRepository {
  Future<Database> get _db => DatabaseHelper.instance.database;

  static String day(DateTime date) => date.toIso8601String().split('T').first;

  /// Returns true if banners from a different account may still be visible.
  Future<bool> bind(int userId, int bonusMl, DateTime today) async {
    final db = await _db;
    return db.transaction((txn) async {
      final values = {'bonus_ml': bonusMl, 'bonus_date': day(today)};
      final changed = await txn.update(
        'reminder_delivery',
        values,
        where: 'user_id = ?',
        whereArgs: [userId],
      );
      if (changed == 0) {
        await txn.insert('reminder_delivery', {
          'slot': 1,
          'user_id': userId,
          ...values,
        }, conflictAlgorithm: ConflictAlgorithm.replace);
      }
      return changed == 0;
    });
  }

  Future<void> clear() async {
    await (await _db).delete('reminder_delivery');
  }

  Future<({WaterUnit unit, int goal, int consumed})?> progress(
    int userId,
    DateTime now,
  ) async {
    final db = await _db;
    return db.transaction((txn) async {
      final rows = await txn.rawQuery(
        '''
        SELECT unit, base_goal_ml, bonus_date, bonus_ml
        FROM reminder_delivery d JOIN users u ON u.id = d.user_id
        JOIN goal_settings g ON g.user_id = d.user_id WHERE d.user_id = ?
      ''',
        [userId],
      );
      if (rows.isEmpty) return null;
      final row = rows.single;
      final unit = WaterUnit.values.byName(row['unit'] as String);
      final bonus = row['bonus_date'] == day(now) ? row['bonus_ml'] as int : 0;
      final target = ((row['base_goal_ml'] as int) + bonus).clamp(
        GoalSettings.minMl,
        GoalSettings.maxMl,
      );
      final logs = await txn.query(
        'intake_logs',
        columns: ['volume_ml'],
        where: 'user_id = ? AND date = ?',
        whereArgs: [userId, day(now)],
      );
      // Today sums the individually displayed (rounded) ounces.
      final consumed = logs.fold<int>(
        0,
        (total, log) => total + unit.displayAmount(log['volume_ml'] as int),
      );
      return (unit: unit, goal: unit.displayAmount(target), consumed: consumed);
    });
  }

  Future<String?> issueReply(int userId, {required bool checkIn}) async {
    final db = await _db;
    return db.transaction((txn) async {
      final id = (await txn.rawQuery('SELECT hex(randomblob(16)) AS id'))
          .single['id'];
      final ticket = id as String;
      final count = await txn.update(
        'reminder_delivery',
        {checkIn ? 'goal_reply_id' : 'drink_reply_id': ticket},
        where: 'user_id = ?',
        whereArgs: [userId],
      );
      return count == 1 ? ticket : null;
    });
  }

  Future<ReminderResult?> reply(
    String ticket,
    String action,
    String input,
    DateTime now,
  ) async {
    final column = action == 'set_goal' ? 'goal_reply_id' : 'drink_reply_id';
    final db = await _db;
    return db.transaction((txn) async {
      final rows = await txn.rawQuery(
        '''
        SELECT user_id, unit FROM reminder_delivery d
        JOIN users u ON u.id = d.user_id WHERE $column = ?
      ''',
        [ticket],
      );
      if (rows.isEmpty) return null;
      final userId = rows.single['user_id'] as int;
      final unit = WaterUnit.values.byName(rows.single['unit'] as String);
      String message;
      if (action == 'set_goal') {
        final value = unit.parseGoalInput(input);
        if (value.ml == null) {
          return (userId: userId, message: value.error!, saved: false);
        }
        final count = await txn.update(
          'goal_settings',
          {'base_goal_ml': value.ml},
          where: 'user_id = ?',
          whereArgs: [userId],
        );
        if (count != 1) throw StateError('Missing goal');
        message = 'Daily goal set to ${unit.formatGoal(value.ml!)}.';
      } else {
        final int ml;
        if (action == 'custom_drink') {
          final value = unit.parseIntake(input);
          if (value.ml == null) {
            return (userId: userId, message: value.error!, saved: false);
          }
          ml = value.ml!;
        } else if (action == 'add_250' || action == 'add_500') {
          ml = action == 'add_250' ? 250 : 500;
        } else {
          return null;
        }
        final log = IntakeLog(
          userId: userId,
          date: day(now),
          volumeMl: ml,
          loggedAt: now.toIso8601String(),
          source: 'notification',
        );
        await txn.insert('intake_logs', log.toMap()..remove('id'));
        if (Sqflite.firstIntValue(await txn.rawQuery('SELECT changes()')) !=
            1) {
          throw StateError('Drink was not saved');
        }
        message = 'Logged ${unit.displayAmount(ml)} ${unit.name}.';
      }
      final count = await txn.update(
        'reminder_delivery',
        {column: null},
        where: '$column = ?',
        whereArgs: [ticket],
      );
      if (count != 1) throw StateError('Expired notification');
      return (userId: userId, message: message, saved: true);
    });
  }
}
