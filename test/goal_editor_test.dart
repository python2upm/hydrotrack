import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hydrotrack/data/database/database_helper.dart';
import 'package:hydrotrack/models/hydro_enums.dart';
import 'package:hydrotrack/screens/you_tab.dart';
import 'package:hydrotrack/viewmodels/hydro_viewmodel.dart';
import 'package:provider/provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfiNoIsolate;
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await DatabaseHelper.instance.resetDatabase(inMemory: true);
  });

  Future<HydroViewModel> openEditor(
    WidgetTester tester, {
    WaterUnit unit = WaterUnit.ml,
  }) async {
    final vm = HydroViewModel();
    addTearDown(vm.dispose);
    await vm.register(
      displayNameInput: 'River',
      emailOrUsername: 'river',
      password: 'password123',
    );
    vm.setUnit(unit);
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
      await vm.signIn(emailOrUsername: 'river', password: 'password123');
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
      vm.signOut();
      await vm.signIn(emailOrUsername: 'river', password: 'password123');
      expect(vm.baseGoalMl, (80.5 * HydroViewModel.mlPerOz).round());
    },
  );
}
