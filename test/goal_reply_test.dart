import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hydrotrack/data/database/database_helper.dart';
import 'package:hydrotrack/data/repositories/goal_settings_repository.dart';
import 'package:hydrotrack/models/hydro_enums.dart';
import 'package:hydrotrack/services/notification_service.dart';
import 'package:hydrotrack/viewmodels/hydro_viewmodel.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('dexterous.com/flutter/local_notifications');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final posts = <Map<dynamic, dynamic>>[];
  late HydroViewModel vm;
  late NotificationService notifications;
  late String payload;
  late Completer<void> refreshed;
  final goals = GoalSettingsRepository();

  setUpAll(() {
    AndroidFlutterLocalNotificationsPlugin.registerWith();
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfiNoIsolate;
  });

  setUp(() async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    await DatabaseHelper.instance.resetDatabase(inMemory: true);
    vm = HydroViewModel();
    await vm.signIn(emailOrUsername: 'river');
    posts.clear();
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'initialize') return true;
      if (call.method == 'show') posts.add(call.arguments as Map);
      return null;
    });
    notifications = NotificationService.instance;
    refreshed = Completer<void>();
    notifications.listenForGoalReplies(vm.userId!, () async {
      await vm.refreshGoal();
      if (!refreshed.isCompleted) refreshed.complete();
    });
    await notifications.showHydrationNotification(
      title: 'Daily check-in',
      body: 'Set your goal',
      add250Label: '+250 ml',
      add500Label: '+500 ml',
      isCheckIn: true,
      vibrationOnly: true,
    );
    payload = posts.single['payload'] as String;
  });

  tearDown(() async {
    await notifications.stopGoalReplies();
    messenger.setMockMethodCallHandler(channel, null);
    vm.dispose();
    await DatabaseHelper.instance.close();
    debugDefaultTargetPlatformOverride = null;
  });

  Future<void> reply(
    String text, {
    String? owner,
    String action = 'set_goal',
  }) => handleGoalReply(
    NotificationResponse(
      id: posts.first['id'] as int,
      actionId: action,
      input: text,
      payload: owner ?? payload,
      notificationResponseType:
          NotificationResponseType.selectedNotificationAction,
    ),
  );

  Map getDetails() => posts.last['platformSpecifics'] as Map;

  test('check-in keeps inline input active after invalid replies, then refreshes progress', () async {
    final action = (getDetails()['actions'] as List).first;
    expect(action['id'], 'set_goal');
    expect(action['showsUserInterface'], isFalse);
    expect(action['cancelNotification'], isFalse);
    expect(action['inputs'], hasLength(1));
    vm.addDrink(900);
    await vm.refreshGoal();
    for (final input in ['', 'abc', '-50', '0', '499', '10001', '2.5']) {
      await reply(input);
      expect(posts.last['id'], posts.first['id']);
      expect(posts.last['body'], contains('500 to 10,000 ml'));
      expect(posts.last['payload'], payload);
      expect(getDetails()['actions'], hasLength(1));
      expect(getDetails()['timeoutAfter'], isNull);
      expect((await goals.getByUserId(vm.userId!))!.baseGoalMl, 2000);
    }
    expect(refreshed.isCompleted, isFalse);
    await reply(' 1800 ');
    await refreshed.future.timeout(const Duration(seconds: 3));
    expect(posts.last['body'], contains('1800 ml'));
    expect(getDetails()['timeoutAfter'], 4000);
    expect(getDetails()['actions'], isEmpty);
    expect(vm.baseGoalMl, 1800);
    expect(vm.todayTotalMl, 900);
    expect(vm.displayCompletionRatio, 0.5);
  });

  test('a background reply without a UI reads the latest saved unit', () async {
    final river = vm.userId!;
    await vm.setUnit(WaterUnit.oz);
    await notifications.stopGoalReplies();
    await reply('16.90');
    expect(posts.last['body'], contains('oz'));
    expect((await goals.getByUserId(river))!.baseGoalMl, 2000);
    await reply('80.5');
    expect(
      (await goals.getByUserId(river))!.baseGoalMl,
      (80.5 * HydroViewModel.mlPerOz).round(),
    );
    await vm.refreshGoal();
    expect(vm.baseGoalMl, (80.5 * HydroViewModel.mlPerOz).round());
  });

  test(
    'a stale banner cannot update either account after switching users',
    () async {
      final river = vm.userId!;
      await notifications.stopGoalReplies();
      vm.signOut();
      await vm.signIn(emailOrUsername: 'brook');
      notifications.listenForGoalReplies(vm.userId!, vm.refreshGoal);
      await reply('3400');
      expect(posts, hasLength(1));
      expect((await goals.getByUserId(river))!.baseGoalMl, 2000);
      expect((await goals.getByUserId(vm.userId!))!.baseGoalMl, 2000);
    },
  );

  test('ignores malformed payloads and unrelated actions and reports write failures', () async {
    await reply('3000', owner: '');
    await reply('3000', owner: 'goal:0:0');
    await reply('3000', action: 'add_250');
    expect(posts, hasLength(1));
    final db = await DatabaseHelper.instance.database;
    await db.execute('''
      CREATE TEMP TRIGGER ignore_update BEFORE UPDATE ON goal_settings
      BEGIN SELECT RAISE(IGNORE); END
    ''');
    await reply('3000');
    expect(posts.last['body'], contains('Could not save'));
    expect(getDetails()['actions'], hasLength(1));
    expect(refreshed.isCompleted, isFalse);
    expect((await goals.getByUserId(vm.userId!))!.baseGoalMl, 2000);
  });
}
