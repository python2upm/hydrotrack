import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:hydrotrack/data/database/database_helper.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  tearDown(() async {
    await DatabaseHelper.instance.close();
  });

  test(
    'creates schema, seeds badges, and trigger creates user defaults',
    () async {
      final Database db = await DatabaseHelper.instance.getDatabase(
        inMemory: true,
      );

      final int userId = await db.insert('users', {
        'username': 'test_user',
        'password_hash': 'hash',
        'salt': 'salt',
        'created_at': '2026-12-28T00:00:00Z',
      });

      expect(await db.query('badges'), hasLength(3));
      expect(
        await db.query(
          'goal_settings',
          where: 'user_id = ?',
          whereArgs: [userId],
        ),
        hasLength(1),
      );
      expect(
        await db.query(
          'reminder_settings',
          where: 'user_id = ?',
          whereArgs: [userId],
        ),
        hasLength(1),
      );
      expect(
        await db.query('streaks', where: 'user_id = ?', whereArgs: [userId]),
        hasLength(1),
      );

      final List<Map<String, Object?>> foreignKeys = await db.rawQuery(
        'PRAGMA foreign_keys',
      );
      expect(foreignKeys.first['foreign_keys'], 1);
    },
  );
}
