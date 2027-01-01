import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hydrotrack/data/database/database_helper.dart';
import 'package:hydrotrack/data/repositories/reminder_delivery_repository.dart';
import 'package:hydrotrack/data/repositories/repositories.dart';
import 'package:hydrotrack/models/hydro_enums.dart';
import 'package:hydrotrack/services/notification_service.dart';
import 'package:hydrotrack/viewmodels/hydro_viewmodel.dart';
import 'package:path/path.dart' as path;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

TimeOfDay at(int hour, [int minute = 0]) =>
    TimeOfDay(hour: hour, minute: minute);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final helper = DatabaseHelper.instance;
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const alerts = MethodChannel('dexterous.com/flutter/local_notifications');
  const alarms = MethodChannel('hydrotrack/reminders');
  final posts = <Map<dynamic, dynamic>>[];
  final commands = <MethodCall>[];
  late HydroViewModel vm;
  late NotificationService service;
  late bool allowed;
  late bool failSchedule;
  late bool failNextPost;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfiNoIsolate;
    AndroidFlutterLocalNotificationsPlugin.registerWith();
  });

  setUp(() async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    await helper.resetDatabase(inMemory: true);
    allowed = true;
    failSchedule = false;
    failNextPost = false;
    posts.clear();
    commands.clear();
    messenger.setMockMethodCallHandler(alerts, (call) async {
      if (call.method == 'initialize') return true;
      if (call.method == 'areNotificationsEnabled') return allowed;
      if (call.method == 'show') {
        if (failNextPost) {
          failNextPost = false;
          throw PlatformException(code: 'notification unavailable');
        }
        posts.add(call.arguments as Map);
      }
      return null;
    });
    messenger.setMockMethodCallHandler(alarms, (call) async {
      commands.add(call);
      if (failSchedule && call.method == 'schedule') {
        throw PlatformException(code: 'alarm unavailable');
      }
      return null;
    });
    service = NotificationService.instance;
    vm = HydroViewModel(notifications: service);
    await vm.signIn(emailOrUsername: 'river');
  });

  tearDown(() async {
    vm.dispose();
    messenger.setMockMethodCallHandler(alerts, null);
    messenger.setMockMethodCallHandler(alarms, null);
    await helper.close();
    debugDefaultTargetPlatformOverride = null;
  });

  List getSlots() => (commands.last.arguments as Map)['minutes'] as List;
  Map details() => posts.last['platformSpecifics'] as Map;
  Future<void> fire(int hour, {int? lateHour, DateTime? day}) {
    final date = day ?? DateTime.now();
    DateTime time(int h) => DateTime(date.year, date.month, date.day, h);
    return service.deliver(vm.userId!, time(hour), time(lateHour ?? hour));
  }

  Future<void> reply(
    String action, {
    String? input,
    String? payload,
    int? id,
  }) => handleReminderAction(
    NotificationResponse(
      id: id ?? posts.last['id'] as int,
      actionId: action,
      input: input,
      payload: payload ?? posts.last['payload'] as String,
      notificationResponseType:
          NotificationResponseType.selectedNotificationAction,
    ),
  );

  test('OS slots match the saved schedule through mode changes, edits, delete and undo', () async {
    expect(getSlots(), [420, 540, 660, 780, 900, 1020, 1140, 1260]);
    await vm.setActiveHours(at(21, 30), at(5, 30));
    expect(vm.toastMessage, 'Active hours saved. Reminders rescheduled');
    expect(getSlots(), [90, 210, 1290, 1410]);
    await vm.setIntervalHours(4);
    expect(getSlots(), [90, 1290]);
    await vm.setReminderMode(ReminderMode.customTimes);
    expect(getSlots(), [1290]);
    await vm.addCustomReminder(at(21, 30));
    await vm.addCustomReminder(at(5, 30));
    await vm.addCustomReminder(at(2));
    expect(getSlots(), [120, 1290]);
    await vm.setReminderSwitches(checkIn: false);
    final id = vm.customTimes.first.id;
    await vm.toggleCustomReminder(id, false);
    expect(getSlots(), [1290]);
    await vm.toggleCustomReminder(id, true);
    await vm.updateCustomReminderTime(id, at(3));
    expect(getSlots(), [180, 1290]);
    await vm.deleteCustomReminderWithUndo(vm.customTimes.first);
    expect(getSlots(), [1290]);
    vm.toastUndoCallback!();
    await vm.signIn(emailOrUsername: 'river');
    expect(getSlots(), [180, 1290]);
  });

  test(
    'failed alarm registration is retryable and does not lose DB changes',
    () async {
      failSchedule = true;
      await vm.setIntervalHours(4);
      expect(vm.reminderDeliveryError, isNotNull);
      expect(
        (await ReminderSettingsRepository().getByUserId(vm.userId!))!
            .intervalHours,
        4,
      );
      failSchedule = false;
      await vm.refreshReminderDelivery();
      expect(vm.reminderDeliveryError, isNull);
      expect(getSlots(), [420, 660, 900, 1140]);
      allowed = false;
      await vm.refreshReminderDelivery();
      expect(commands.last.method, 'cancel');
      expect(vm.notificationPermissionGranted, isFalse);
      allowed = true;
      await vm.refreshReminderDelivery();
      expect(getSlots(), [420, 660, 900, 1140]);
      await service.openSettings();
      expect(commands.last.method, 'settings');
    },
  );

  test(
    'delivery rejects quiet, early, disabled, outdated and unauthorized alarms',
    () async {
      await fire(21, lateHour: 23);
      await fire(9, lateHour: 8);
      await fire(10);
      await fire(23);
      await vm.setReminderMode(ReminderMode.customTimes);
      await vm.setReminderSwitches(checkIn: false);
      await fire(7);
      await vm.addCustomReminder(at(11));
      await vm.toggleCustomReminder(vm.customTimes.single.id, false);
      await fire(11);
      await vm.toggleCustomReminder(vm.customTimes.single.id, true);
      allowed = false;
      await fire(11);
      expect(posts, isEmpty);
      allowed = true;
      await fire(11);
      expect(posts.single['body'], contains('2000 ml'));
      expect(details()['playSound'], isFalse);
      expect(details()['enableVibration'], isTrue);
      await vm.setReminderSwitches(vibeOnly: false);
      await fire(11);
      expect(details()['playSound'], isTrue);
    },
  );

  test('goal suppression uses current logs, ounces, smart adjustments and local day', () async {
    vm.setUnit(WaterUnit.oz);
    vm.addDrink(1997);
    await vm.setReminderSwitches(pauseGoal: true);
    await fire(9);
    expect(posts, isEmpty);
    await fire(9, day: DateTime.now().add(const Duration(days: 1)));
    expect(posts, hasLength(1));
    vm.unlockPlus();
    vm.setSmartGoal(exercise: false, minutes: 30, hotWeather: true);
    await vm.refreshReminderDelivery();
    await fire(11);
    expect(posts, hasLength(2));
    vm.setSmartGoal(exercise: false, minutes: 30, hotWeather: false);
    await vm.refreshReminderDelivery();
    await fire(13);
    expect(posts, hasLength(2));
    await vm.setReminderSwitches(pauseGoal: false);
    await fire(15);
    expect(posts.last['body'], contains('0 oz'));
    expect(posts, hasLength(3));
  });

  test(
    'inline custom reply retries invalid inputs and logs a valid amount once',
    () async {
      await fire(9);
      final actions = details()['actions'] as List;
      expect(actions.map((a) => a['id']), [
        'add_250',
        'add_500',
        'custom_drink',
      ]);
      expect(actions.every((a) => a['showsUserInterface'] == false), isTrue);
      expect(actions.last['inputs'], hasLength(1));
      for (final bad in ['', '-3', 'abc', '9', '5001', '9' * 400]) {
        await reply('custom_drink', input: bad);
        expect(details()['actions'], hasLength(1));
        expect(details()['timeoutAfter'], isNull);
      }
      await reply('custom_drink', input: '350');
      expect(posts.last['body'], contains('Logged 350 ml'));
      expect(details()['timeoutAfter'], 4000);
      await reply('custom_drink', input: '350');
      await vm.refreshNotificationChanges();
      await vm.refreshNotificationChanges();
      expect(vm.todayEntries.single.source, 'notification');
      expect(vm.todayTotalMl, 350);
      await fire(11);
      await Future.wait([reply('add_250'), reply('add_250')]);
      await fire(13);
      await reply('add_500');
      await vm.signIn(emailOrUsername: 'river');
      expect(vm.todayTotalMl, 1100);
      expect(vm.todayEntries, hasLength(3));
    },
  );

  test(
    'one wakeup supports both a check-in and a custom drink without two alerts',
    () async {
      await fire(7);
      expect(posts, hasLength(2));
      final drink = posts.first;
      final goal = posts.last;
      expect(drink['id'], isNot(goal['id']));
      expect(drink['platformSpecifics']['silent'], isFalse);
      expect(goal['platformSpecifics']['silent'], isTrue);
      expect(drink['platformSpecifics']['actions'].last['id'], 'custom_drink');
      await reply('set_goal', input: '2200');
      await reply(
        'custom_drink',
        input: '360',
        id: drink['id'] as int,
        payload: drink['payload'] as String,
      );
      await vm.refreshNotificationChanges();
      expect(vm.baseGoalMl, 2200);
      expect(vm.todayTotalMl, 360);
      await vm.setReminderMode(ReminderMode.customTimes);
      posts.clear();
      await fire(7);
      expect(posts, hasLength(1));
      expect(details()['silent'], isFalse);
      expect(details()['actions'].single['id'], 'set_goal');
    },
  );

  test('a failed confirmation never invites a second save', () async {
    await fire(9);
    failNextPost = true;
    await reply('add_250');
    expect(posts, hasLength(1));
    await reply('add_250');
    await vm.refreshNotificationChanges();
    expect(vm.todayTotalMl, 250);
  });

  test('a local goal edit wins over a pending background refresh', () async {
    await fire(7);
    await reply('set_goal', input: '2500');
    final refresh = vm.refreshNotificationChanges();
    vm.setBaseGoalMl(3000);
    await refresh;
    expect(vm.baseGoalMl, 3000);
    await vm.signIn(emailOrUsername: 'river');
    expect(vm.baseGoalMl, 3000);
  });

  test('check-in uses the saved unit and changes only the goal', () async {
    await fire(7);
    final actions = details()['actions'] as List;
    expect(actions.first['id'], 'set_goal');
    expect(actions.first['inputs'], hasLength(1));
    vm.setUnit(WaterUnit.oz);
    vm.addDrink(500);
    await vm.setReminderSwitches(checkIn: true);
    await reply('set_goal', input: '16');
    expect(posts.last['body'], contains('oz'));
    await reply('set_goal', input: '80.5');
    await vm.refreshNotificationChanges();
    expect(vm.baseGoalMl, (80.5 * HydroViewModel.mlPerOz).round());
    expect(vm.todayTotalMl, 500);
    await fire(9);
    await reply('custom_drink', input: '12.5');
    await vm.refreshNotificationChanges();
    expect(vm.todayTotalMl, 500 + (12.5 * HydroViewModel.mlPerOz).round());
  });

  test(
    'failed DB writes can be retried and expired actions cannot cross accounts',
    () async {
      final db = await helper.database;
      final river = vm.userId!;
      await fire(9);
      await db.execute(
        'CREATE TEMP TRIGGER block_log BEFORE INSERT ON intake_logs BEGIN SELECT RAISE(ABORT, "busy"); END',
      );
      await reply('add_250');
      expect(posts.last['body'], contains('Could not save'));
      await db.execute('DROP TRIGGER block_log');
      await db.execute(
        'CREATE TEMP TRIGGER ignore_log BEFORE INSERT ON intake_logs BEGIN SELECT RAISE(IGNORE); END',
      );
      await reply('add_250');
      expect(posts.last['body'], contains('Could not save'));
      await db.execute('DROP TRIGGER ignore_log');
      await reply('add_250');
      await fire(11);
      final old = posts.last['payload'] as String;
      vm.signOut();
      await vm.signIn(emailOrUsername: 'lake');
      expect(commands.map((c) => c.method), contains('cancel'));
      await reply('add_500', payload: old);
      await vm.refreshNotificationChanges();
      expect(vm.todayEntries, isEmpty);
      final logs = IntakeLogRepository();
      expect(
        await logs.getDailyTotalMl(
          river,
          ReminderDeliveryRepository.day(DateTime.now()),
        ),
        250,
      );
      final count = posts.length;
      final due = DateTime(2026, 1, 1, 9);
      await service.deliver(river, due, due);
      expect(posts, hasLength(count));
    },
  );

  test('v1 upgrade preserves settings and background action ownership survives reopen', () async {
    final dir = await Directory.systemTemp.createTemp('hydrotrack_reminder_');
    final file = path.join(dir.path, 'test.db');
    addTearDown(() async {
      await helper.close();
      await databaseFactory.deleteDatabase(file);
      await dir.delete();
    });
    await helper.close();
    final db = await helper.getDatabase(path: file);
    await vm.signIn(emailOrUsername: 'river');
    await vm.addCustomReminder(at(18));
    await db.execute('DROP TABLE reminder_delivery');
    await db.setVersion(1);
    await helper.close();
    await helper.getDatabase(path: file);
    await vm.signIn(emailOrUsername: 'river');
    expect(vm.customTimes.single.time, at(18));
    await fire(9);
    await helper.close();
    await helper.getDatabase(path: file);
    await reply('add_250');
    await vm.signIn(emailOrUsername: 'river');
    expect(vm.todayTotalMl, 250);
  });
}
