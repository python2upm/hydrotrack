import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hydrotrack/data/database/database_helper.dart';
import 'package:hydrotrack/data/repositories/goal_settings_repository.dart';
import 'package:hydrotrack/models/goal_settings.dart';
import 'package:hydrotrack/models/hydro_enums.dart';
import 'package:hydrotrack/screens/auth_screen.dart';
import 'package:hydrotrack/screens/you_tab.dart';
import 'package:hydrotrack/viewmodels/hydro_viewmodel.dart';
import 'package:hydrotrack/widgets/daily_progress_hero.dart';
import 'package:provider/provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

// Keep real SQLite reads and writes, but control when the UI gets a result.
class _DelayedGoals extends GoalSettingsRepository {
  final loadStarted = Completer<void>();
  Completer<void>? load;
  Completer<void>? save;
  int writes = 0;

  @override
  Future<GoalSettings> loadOrCreate(int userId) async {
    if (!loadStarted.isCompleted) loadStarted.complete();
    await load?.future;
    return super.loadOrCreate(userId);
  }

  @override
  Future<int> updateBaseGoal(
    int userId,
    int baseGoalMl, {
    WaterUnit? unit,
  }) async {
    writes++;
    await save?.future;
    return super.updateBaseGoal(userId, baseGoalMl, unit: unit);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfiNoIsolate;
  });
  setUp(() => DatabaseHelper.instance.resetDatabase(inMemory: true));
  tearDown(DatabaseHelper.instance.close);

  Future<HydroViewModel> openEditor(
    WidgetTester tester, {
    WaterUnit unit = WaterUnit.ml,
    GoalSettingsRepository? goals,
  }) async {
    final vm = HydroViewModel(goals: goals);
    addTearDown(vm.dispose);
    await vm.signIn(emailOrUsername: 'river');
    await vm.setUnit(unit);
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: vm,
        child: const MaterialApp(home: Scaffold(body: YouTab())),
      ),
    );
    await tester.tap(find.text('Change'));
    await tester.pumpAndSettle();
    return vm;
  }

  final field = find.byType(TextField);
  String input(WidgetTester tester) =>
      tester.widget<TextField>(field).controller!.text;

  Future<void> save(WidgetTester tester) async {
    await tester.tap(find.text('Save Goal'));
    await tester.pumpAndSettle();
  }

  Future<void> selectUnit(WidgetTester tester, WaterUnit unit) async {
    await tester.tap(
      find.descendant(
        of: find.byType(SegmentedButton<WaterUnit>).last,
        matching: find.text(unit.name),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
    'Today opens the editor and refreshes the target and remaining intake',
    (tester) async {
      final vm = HydroViewModel();
      addTearDown(vm.dispose);
      await vm.signIn(emailOrUsername: 'river');
      vm.addDrink(750);
      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: vm,
          child: const MaterialApp(
            home: Scaffold(
              // The bottle animates continuously, even under the modal route.
              body: TickerMode(enabled: false, child: DailyProgressHero()),
            ),
          ),
        ),
      );
      await tester.tap(find.textContaining('Set Goal'));
      await tester.pumpAndSettle();
      expect(input(tester), '2000');
      await tester.enterText(field, '1500');
      await save(tester);
      expect(vm.currentTabIndex, 0);
      expect(vm.todayTotalMl, 750);
      expect(vm.displayCompletionRatio, 0.5);
      expect(find.text('750 ml to go'), findsOneWidget);
      expect(find.textContaining('1,500 ml'), findsOneWidget);
      await tester.tap(find.textContaining('Set Goal'));
      await tester.pumpAndSettle();
      await tester.enterText(field, '600');
      await save(tester);
      expect(find.text('Goal reached · 0 ml left'), findsOneWidget);
      expect(find.text('Goal reached!'), findsNothing);
    },
  );

  testWidgets('unit changes convert the draft and cancel without writing', (
    tester,
  ) async {
    final vm = await openEditor(tester);
    await tester.enterText(field, '2350');
    await selectUnit(tester, WaterUnit.oz);
    expect(input(tester), WaterUnit.oz.goalInputText(2350));
    await selectUnit(tester, WaterUnit.ml);
    expect(input(tester), '2350');
    await selectUnit(tester, WaterUnit.oz);
    await tester.tap(find.byTooltip('Cancel'));
    await tester.pumpAndSettle();
    expect(vm.unit, WaterUnit.ml);
    expect(vm.baseGoalMl, 2000);
    vm.signOut();
    await vm.signIn(emailOrUsername: 'river');
    expect(vm.unit, WaterUnit.ml);
    expect(vm.baseGoalMl, 2000);
  });

  testWidgets('failed preference write rolls back the goal and allows retry', (
    tester,
  ) async {
    final vm = await openEditor(tester);
    final db = await DatabaseHelper.instance.database;
    await db.execute('''
      CREATE TEMP TRIGGER block_unit BEFORE UPDATE OF unit ON users
      BEGIN SELECT RAISE(IGNORE); END
    ''');
    await selectUnit(tester, WaterUnit.oz);
    await tester.enterText(field, '80.5');
    await save(tester);
    expect(input(tester), '80.5');
    expect(find.textContaining('Could not save'), findsOneWidget);
    expect(vm.unit, WaterUnit.ml);
    expect(vm.baseGoalMl, 2000);
    final goals = GoalSettingsRepository();
    expect((await goals.getByUserId(vm.userId!))!.baseGoalMl, 2000);
    await db.execute('DROP TRIGGER block_unit');
    await save(tester);
    expect(field, findsNothing);
    final restored = HydroViewModel();
    addTearDown(restored.dispose);
    await restored.signIn(emailOrUsername: 'river');
    expect(restored.unit, WaterUnit.oz);
    expect(restored.baseGoalMl, (80.5 * HydroViewModel.mlPerOz).round());
  });

  testWidgets(
    'sign-in waits for settings and allows retry after a load error',
    (tester) async {
      final goals = _DelayedGoals()..load = Completer<void>();
      final vm = HydroViewModel(goals: goals);
      addTearDown(vm.dispose);
      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: vm,
          child: const MaterialApp(home: AuthScreen()),
        ),
      );
      await tester.tap(find.text('Sign In'));
      await tester.pumpAndSettle();
      expect(find.text('Loading saved data…'), findsOneWidget);
      expect(
        tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
        isNull,
      );
      expect(vm.isAuthenticated, isFalse);
      goals.load!.completeError(StateError('unavailable'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Could not load'), findsOneWidget);
      expect(vm.isAuthenticated, isFalse);
      goals.load = null;
      await tester.tap(find.text('Sign In'));
      await tester.pumpAndSettle();
      expect(vm.isAuthenticated, isTrue);
      expect(find.textContaining('Could not load'), findsNothing);
    },
  );

  testWidgets('failed save keeps draft and old goal until a confirmed retry', (
    tester,
  ) async {
    final goals = _DelayedGoals()..save = Completer<void>();
    final vm = await openEditor(tester, goals: goals);
    await tester.enterText(field, '2780');
    await save(tester);
    expect(find.text('Saving…'), findsOneWidget);
    expect(vm.baseGoalMl, 2000);
    expect(vm.toastMessage, isNot(contains('goal updated')));
    expect(goals.writes, 1);
    goals.save!.completeError(StateError('write failed'));
    await tester.pumpAndSettle();
    expect(input(tester), '2780');
    expect(find.textContaining('Could not save'), findsOneWidget);
    expect(vm.baseGoalMl, 2000);
    expect(vm.toastMessage, isNot(contains('goal updated')));
    goals.save = null;
    await save(tester);
    expect(goals.writes, 2);
    expect(field, findsNothing);
    expect(find.text('2780 ml'), findsOneWidget);
    expect(vm.toastMessage, contains('goal updated'));
  });

  test(
    'a late load cannot overwrite the next account or its write target',
    () async {
      final gate = Completer<void>();
      final goals = _DelayedGoals()..load = gate;
      final vm = HydroViewModel(goals: goals);
      addTearDown(vm.dispose);
      final first = vm.signIn(emailOrUsername: 'river');
      await goals.loadStarted.future;
      expect(await vm.setBaseGoalMl(2900), isNotNull);
      vm.signOut();
      goals.load = null;
      await vm.signIn(emailOrUsername: 'brook');
      expect(await vm.setBaseGoalMl(2400), isNull);
      gate.complete();
      await first;
      expect(vm.username, 'brook');
      expect(vm.baseGoalMl, 2400);
      expect(await vm.setBaseGoalMl(2600), isNull);
      await vm.signIn(emailOrUsername: 'river');
      expect(vm.baseGoalMl, 2000);
      await vm.signIn(emailOrUsername: 'brook');
      expect(vm.baseGoalMl, 2600);
    },
  );

  testWidgets('signing out discards an open draft', (tester) async {
    final vm = await openEditor(tester);
    await tester.enterText(field, '3100');
    vm.signOut();
    await vm.signIn(emailOrUsername: 'brook');
    await tester.pumpAndSettle();
    expect(field, findsNothing);
    expect(vm.baseGoalMl, 2000);
  });

  test('both goal limits round-trip in either unit', () {
    final vm = HydroViewModel();
    addTearDown(vm.dispose);
    for (final unit in WaterUnit.values) {
      vm.setUnit(unit);
      for (final ml in [500, 10000]) {
        expect(vm.parseGoalInput(vm.goalInputText(ml)).ml, ml);
      }
    }
    vm.setUnit(WaterUnit.oz);
    for (final value in ['16.90', '338.15', '85.123']) {
      expect(vm.parseGoalInput(value).ml, isNull);
    }
  });

  testWidgets('Save Goal stays reachable with the keyboard open', (
    tester,
  ) async {
    final vm = await openEditor(tester);
    addTearDown(tester.view.resetViewInsets);
    tester.view.viewInsets = const FakeViewPadding(bottom: 330);
    await tester.enterText(field, '9000');
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Save Goal'));
    await tester.pumpAndSettle();
    await save(tester);
    expect(vm.baseGoalMl, 9000);
  });

  testWidgets(
    'manual goal persists and recalculates progress without clearing intake',
    (tester) async {
      final vm = await openEditor(tester);
      expect(input(tester), '2000');
      vm.addDrink(500);
      await tester.enterText(field, '2350');
      await save(tester);
      expect(field, findsNothing);
      expect(vm.baseGoalMl, 2350);
      expect(vm.todayTotalMl, 500);
      expect(vm.displayCompletionRatio, closeTo(500 / 2350, 0.0001));
      vm.signOut();
      await vm.signIn(emailOrUsername: 'river');
      expect(vm.baseGoalMl, 2350);
    },
  );

  testWidgets(
    'invalid goals stay editable and never get clamped into saved values',
    (tester) async {
      final vm = await openEditor(tester);
      for (final text in [
        '',
        'abc',
        '-500',
        '0',
        '499',
        '10001',
        '2.5',
        '9' * 400,
      ]) {
        await tester.enterText(field, text);
        await save(tester);
        expect(
          tester.widget<TextField>(field).decoration!.errorText,
          isNotEmpty,
        );
        expect(vm.baseGoalMl, 2000);
      }
      await tester.enterText(field, '10000');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(field, findsNothing);
      expect(vm.baseGoalMl, 10000);
    },
  );

  testWidgets(
    'presets and steppers update the same draft and dismissal cancels it',
    (tester) async {
      final vm = await openEditor(tester);
      await tester.enterText(field, '2350');
      await tester.pump();
      await tester.tap(find.byIcon(Icons.add_rounded));
      await tester.pump();
      expect(input(tester), '2450');
      await tester.tap(find.text('3000 ml'));
      await tester.pump();
      expect(input(tester), '3000');
      await tester.enterText(field, '550');
      await tester.pump();
      await tester.tap(find.byIcon(Icons.remove_rounded));
      await tester.pump();
      expect(input(tester), '500');
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      expect(field, findsNothing);
      expect(vm.baseGoalMl, 2000);
    },
  );

  testWidgets(
    'oz input preserves the original ml amount and accepts fractional ounces',
    (tester) async {
      final vm = await openEditor(tester, unit: WaterUnit.oz);
      expect(tester.widget<TextField>(field).decoration!.suffixText, 'oz');
      await save(tester);
      expect(vm.baseGoalMl, 2000);
      await tester.tap(find.text('Change'));
      await tester.pumpAndSettle();
      await tester.enterText(field, '16');
      await save(tester);
      expect(vm.baseGoalMl, 2000);
      await tester.enterText(field, '80.5');
      await save(tester);
      expect(vm.baseGoalMl, (80.5 * HydroViewModel.mlPerOz).round());
      expect(
        find.text('${vm.goalInputText(vm.baseGoalMl)} oz'),
        findsOneWidget,
      );
      vm.signOut();
      await vm.signIn(emailOrUsername: 'river');
      expect(vm.baseGoalMl, (80.5 * HydroViewModel.mlPerOz).round());
    },
  );
}
