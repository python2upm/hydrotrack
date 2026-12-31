import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hydrotrack/data/database/database_helper.dart';
import 'package:hydrotrack/data/repositories/repositories.dart';
import 'package:hydrotrack/models/hydro_enums.dart';
import 'package:hydrotrack/viewmodels/hydro_viewmodel.dart';
import 'package:path/path.dart' as path;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final helper = DatabaseHelper.instance;
  final goals = GoalSettingsRepository();
  final users = UserRepository();
  late HydroViewModel vm;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfiNoIsolate;
  });

  setUp(() async {
    await helper.resetDatabase(inMemory: true);
    vm = HydroViewModel();
  });

  tearDown(() async {
    vm.dispose();
    await helper.close();
  });

  test('base goal, unit and intake survive reopening the database', () async {
    final directory = await Directory.systemTemp.createTemp('hydrotrack_goal_');
    final file = path.join(directory.path, 'test.db');
    addTearDown(() async {
      await helper.close();
      await databaseFactory.deleteDatabase(file);
      await directory.delete();
    });
    await helper.close();
    await helper.getDatabase(path: file);
    await vm.signIn(emailOrUsername: 'river');
    vm.setUnit(WaterUnit.oz);
    vm.addDrink(750);
    vm.unlockPlus();
    vm.setSmartGoal(exercise: false, minutes: 30, hotWeather: true);
    expect(await vm.setBaseGoalMl(2450), isNull);
    expect(vm.effectiveGoalMl, 2950);
    await helper.close();

    await helper.getDatabase(path: file);
    final reloaded = HydroViewModel();
    addTearDown(reloaded.dispose);
    await reloaded.signIn(emailOrUsername: 'River');
    expect(reloaded.unit, WaterUnit.oz);
    expect(reloaded.baseGoalMl, 2450);
    expect(reloaded.todayTotalMl, 750);
  });

  test(
    'switching accounts isolates pending saves, progress and Smart Goal',
    () async {
      await vm.signIn(emailOrUsername: 'river');
      vm.addDrink(800);
      vm.unlockPlus();
      vm.setSmartGoal(exercise: true, minutes: 30, hotWeather: true);
      final pending = vm.setBaseGoalMl(2700);
      vm.signOut();
      expect(vm.baseGoalMl, 2000);
      expect(vm.todayTotalMl, 0);
      expect(await vm.setBaseGoalMl(3400), isNotNull);
      await vm.signIn(emailOrUsername: 'brook');
      await pending;
      expect(vm.baseGoalMl, 2000);
      expect(vm.effectiveGoalMl, 2000);
      expect(vm.toastMessage, contains('Brook'));
      expect(await vm.setBaseGoalMl(1900), isNull);
      await vm.signIn(emailOrUsername: 'river');
      expect(vm.baseGoalMl, 2700);
      expect(vm.todayTotalMl, 800);
      await vm.signIn(emailOrUsername: 'brook');
      expect(vm.baseGoalMl, 1900);
      expect(vm.todayTotalMl, 0);
    },
  );

  test(
    'missing row is restored on load without inheriting the last goal',
    () async {
      await vm.signIn(emailOrUsername: 'brook');
      final id = (await users.getUserByUsername('brook'))!.id!;
      final db = await helper.database;
      await db.delete('goal_settings', where: 'user_id = ?', whereArgs: [id]);
      await vm.signIn(emailOrUsername: 'river');
      expect(await vm.setBaseGoalMl(4200), isNull);
      await vm.signIn(emailOrUsername: 'brook');
      expect(vm.baseGoalMl, 2000);
      expect((await goals.getByUserId(id))!.baseGoalMl, 2000);
      expect(await vm.setBaseGoalMl(2300), isNull);
      expect((await goals.getByUserId(id))!.baseGoalMl, 2300);
    },
  );

  test('zero affected rows never report success or change progress', () async {
    await vm.signIn(emailOrUsername: 'river');
    final id = (await users.getUserByUsername('river'))!.id!;
    final db = await helper.database;
    await db.execute('''
      CREATE TEMP TRIGGER ignore_goal BEFORE UPDATE ON goal_settings
      BEGIN SELECT RAISE(IGNORE); END
    ''');
    vm.addDrink(1500);
    expect(await vm.setBaseGoalMl(1200), isNotNull);
    expect(vm.baseGoalMl, 2000);
    expect(vm.todayGoalReachedAt, isNull);
    expect(vm.toastMessage, isNot(contains('goal updated')));
    expect((await goals.getByUserId(id))!.baseGoalMl, 2000);
  });

  test(
    'direct invalid updates are rejected, confirmed limits refresh progress',
    () async {
      await vm.signIn(emailOrUsername: 'river');
      final id = (await users.getUserByUsername('river'))!.id!;
      for (final ml in [-1, 0, 499, 10001]) {
        expect(await vm.setBaseGoalMl(ml), isNotNull);
        expect(vm.baseGoalMl, 2000);
        expect((await goals.getByUserId(id))!.baseGoalMl, 2000);
      }
      vm.addDrink(700);
      expect(await vm.setBaseGoalMl(500), isNull);
      expect(vm.todayGoalReachedAt, isNotNull);
      expect(vm.remainingTodayMl, 0);
      vm.markCelebrationShown();
      expect(await vm.setBaseGoalMl(10000), isNull);
      expect(vm.todayGoalReachedAt, isNull);
      expect(vm.celebrationShownToday, isFalse);
      expect(vm.remainingTodayMl, 9300);
      expect((await goals.getByUserId(id))!.baseGoalMl, 10000);
    },
  );
}
