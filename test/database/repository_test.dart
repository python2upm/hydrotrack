import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:hydrotrack/data/database/database_helper.dart';
import 'package:hydrotrack/data/repositories/repositories.dart';
import 'package:hydrotrack/models/database_models.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    await DatabaseHelper.instance.resetDatabase(inMemory: true);
  });

  tearDown(() async {
    await DatabaseHelper.instance.close();
  });

  test(
    'creates all tables, seeds badges, and trigger creates defaults',
    () async {
      final db = await DatabaseHelper.instance.database;
      final tableRows = await db.rawQuery(
        "SELECT name FROM sqlite_master WHERE type = 'table'",
      );
      final tableNames = tableRows
          .map((row) => row['name'] as String)
          .where((name) => !name.startsWith('sqlite_'))
          .toSet();

      expect(
        tableNames,
        containsAll([
          'users',
          'goal_settings',
          'intake_logs',
          'daily_records',
          'goal_adjustments',
          'reminders',
          'reminder_settings',
          'streaks',
          'badges',
          'user_badges',
        ]),
      );
      expect(await db.query('badges'), hasLength(3));

      final userId = await db.insert('users', {
        'username': 'TriggerUser',
        'password_hash': 'hash',
        'salt': 'salt',
        'created_at': '2026-12-28T00:00:00Z',
      });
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
    },
  );

  test('deleting a user cascades dependent rows', () async {
    final users = UserRepository();
    final intakeLogs = IntakeLogRepository();
    final dailyRecords = DailyRecordRepository();
    final adjustments = GoalAdjustmentRepository();
    final reminders = ReminderRepository();
    final userBadges = UserBadgeRepository();
    final badgeRepository = BadgeRepository();
    final db = await DatabaseHelper.instance.database;

    final userId = await users.createUser(
      const User(
        username: 'CascadeUser',
        passwordHash: 'hash',
        salt: 'salt',
        createdAt: '2026-12-28T00:00:00Z',
      ),
    );
    await intakeLogs.insertLog(
      IntakeLog(
        userId: userId,
        date: '2026-12-28',
        volumeMl: 250,
        loggedAt: '2026-12-28T08:00:00Z',
        source: 'quick',
      ),
    );
    await dailyRecords.upsertDailyRecord(
      DailyRecord(userId: userId, date: '2026-12-28', effectiveGoalMl: 2000),
    );
    await adjustments.upsertAdjustment(
      GoalAdjustment(userId: userId, date: '2026-12-28', hotWeatherOn: true),
    );
    await reminders.insertReminder(Reminder(userId: userId, time: '08:30'));
    final badges = await badgeRepository.getAllBadges();
    await userBadges.awardBadge(
      UserBadge(
        userId: userId,
        badgeId: badges.first.id!,
        earnedAt: '2026-12-28T09:00:00Z',
      ),
    );

    await users.deleteUser(userId);

    for (final table in [
      'goal_settings',
      'intake_logs',
      'daily_records',
      'goal_adjustments',
      'reminders',
      'reminder_settings',
      'streaks',
      'user_badges',
    ]) {
      final rows = await db.query(
        table,
        where: 'user_id = ?',
        whereArgs: [userId],
      );
      expect(rows, isEmpty, reason: '$table should cascade');
    }
  });

  test('basic CRUD passes for every repository', () async {
    final users = UserRepository();
    final goalSettings = GoalSettingsRepository();
    final intakeLogs = IntakeLogRepository();
    final dailyRecords = DailyRecordRepository();
    final adjustments = GoalAdjustmentRepository();
    final reminders = ReminderRepository();
    final reminderSettings = ReminderSettingsRepository();
    final streaks = StreakRepository();
    final badges = BadgeRepository();
    final userBadges = UserBadgeRepository();

    final userId = await users.createUser(
      const User(
        username: 'CRUDUser',
        passwordHash: 'hash',
        salt: 'salt',
        unit: 'oz',
        theme: 'dark',
        tier: 'plus',
        createdAt: '2026-12-28T00:00:00Z',
      ),
    );
    expect(await users.getUserByUsername('cruduser'), isNotNull);
    expect((await users.getUserById(userId))?.username, 'CRUDUser');
    expect(
      await users.updateUser(
        User(
          id: userId,
          username: 'UpdatedUser',
          passwordHash: 'new_hash',
          salt: 'new_salt',
          displayName: 'Updated',
          unit: 'ml',
          theme: 'light',
          tier: 'free',
          createdAt: '2026-12-28T00:00:00Z',
        ),
      ),
      1,
    );

    expect(await goalSettings.updateBaseGoal(userId, 2500), 1);
    expect((await goalSettings.getByUserId(userId))?.baseGoalMl, 2500);

    final logId = await intakeLogs.insertLog(
      IntakeLog(
        userId: userId,
        date: '2026-12-28',
        volumeMl: 300,
        loggedAt: '2026-12-28T08:00:00Z',
        source: 'custom',
      ),
    );
    expect(await intakeLogs.getDailyTotalMl(userId, '2026-12-28'), 300);
    expect(
      await intakeLogs.updateLog(
        IntakeLog(
          id: logId,
          userId: userId,
          date: '2026-12-28',
          volumeMl: 450,
          loggedAt: '2026-12-28T08:30:00Z',
          source: 'hold',
        ),
      ),
      1,
    );
    expect(await intakeLogs.getDailyTotalMl(userId, '2026-12-28'), 450);
    expect(
      (await intakeLogs.getLogsByUserAndDate(userId, '2026-12-28')),
      hasLength(1),
    );
    expect(
      (await intakeLogs.getLogsByDateRange(userId, '2026-12-27', '2026-12-29')),
      hasLength(1),
    );

    await dailyRecords.upsertDailyRecord(
      DailyRecord(
        userId: userId,
        date: '2026-12-28',
        totalMl: 450,
        effectiveGoalMl: 2500,
        goalMet: false,
      ),
    );
    await dailyRecords.upsertDailyRecord(
      DailyRecord(
        userId: userId,
        date: '2026-12-28',
        totalMl: 2500,
        effectiveGoalMl: 2500,
        goalReachedAt: '2026-12-28T10:00:00Z',
        goalMet: true,
      ),
    );
    expect(
      (await dailyRecords.getDailyRecord(userId, '2026-12-28'))?.goalMet,
      isTrue,
    );
    expect(
      (await dailyRecords.getRecordsByDateRange(
        userId,
        '2026-12-27',
        '2026-12-29',
      )),
      hasLength(1),
    );

    await adjustments.upsertAdjustment(
      GoalAdjustment(
        userId: userId,
        date: '2026-12-28',
        exerciseOn: true,
        exerciseMinutes: 30,
        hotWeatherOn: true,
      ),
    );
    expect(
      (await adjustments.getAdjustmentByDate(
        userId,
        '2026-12-28',
      ))?.exerciseMinutes,
      30,
    );

    final reminderId = await reminders.insertReminder(
      Reminder(userId: userId, time: '09:00'),
    );
    expect((await reminders.getRemindersByUser(userId)), hasLength(1));
    expect(await reminders.toggleReminderEnabled(reminderId, false), 1);
    expect(
      await reminders.updateReminder(
        Reminder(id: reminderId, userId: userId, time: '09:30', enabled: true),
      ),
      1,
    );

    expect(
      await reminderSettings.updateReminderSettings(
        ReminderSettings(
          userId: userId,
          mode: 'times',
          intervalHours: 3,
          activeStart: '06:00',
          activeEnd: '22:00',
          morningCheckin: false,
          vibrationOnly: false,
          pauseAtGoal: false,
        ),
      ),
      1,
    );
    expect((await reminderSettings.getByUserId(userId))?.mode, 'times');

    expect(
      await streaks.updateStreak(
        Streak(
          userId: userId,
          currentStreak: 7,
          longestStreak: 12,
          lastEvaluatedDate: '2026-12-28',
        ),
      ),
      1,
    );
    expect((await streaks.getByUserId(userId))?.longestStreak, 12);

    final allBadges = await badges.getAllBadges();
    expect(allBadges.map((badge) => badge.days).toList(), [3, 7, 30]);
    final badgeId = allBadges.first.id!;
    expect(
      await userBadges.awardBadge(
        UserBadge(
          userId: userId,
          badgeId: badgeId,
          earnedAt: '2026-12-28T12:00:00Z',
        ),
      ),
      isA<int>(),
    );
    await userBadges.awardBadge(
      UserBadge(
        userId: userId,
        badgeId: badgeId,
        earnedAt: '2026-12-28T13:00:00Z',
      ),
    );
    expect(await userBadges.getEarnedBadgesByUser(userId), hasLength(1));

    expect(await adjustments.deleteAdjustment(userId, '2026-12-28'), 1);
    expect(await reminders.deleteReminder(reminderId), 1);
    expect(await intakeLogs.deleteLog(logId), 1);
  });

  test('dart validation rejects constraint violations', () async {
    final goalSettings = GoalSettingsRepository();
    final intakeLogs = IntakeLogRepository();
    final adjustments = GoalAdjustmentRepository();
    final reminderSettings = ReminderSettingsRepository();

    await expectLater(goalSettings.updateBaseGoal(1, 499), throwsArgumentError);
    await expectLater(
      intakeLogs.insertLog(
        IntakeLog(
          userId: 1,
          date: '2026-12-28',
          volumeMl: 0,
          loggedAt: '2026-12-28T08:00:00Z',
          source: 'custom',
        ),
      ),
      throwsArgumentError,
    );
    await expectLater(
      adjustments.upsertAdjustment(
        GoalAdjustment(
          userId: 1,
          date: '2026-12-28',
          exerciseOn: true,
          exerciseMinutes: 0,
        ),
      ),
      throwsArgumentError,
    );
    await expectLater(
      reminderSettings.updateReminderSettings(
        ReminderSettings(userId: 1, activeStart: '07:00', activeEnd: '07:00'),
      ),
      throwsArgumentError,
    );
  });
}
