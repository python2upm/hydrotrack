import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:hydrotrack/data/database/database_helper.dart';
import 'package:hydrotrack/models/drink_entry.dart';
import 'package:hydrotrack/models/hydro_enums.dart';
import 'package:hydrotrack/viewmodels/hydro_viewmodel.dart';
import 'package:hydrotrack/widgets/daily_progress_hero.dart';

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

  test('restores and saves the selected volume unit', () async {
    final viewModel = HydroViewModel();
    await viewModel.signIn(emailOrUsername: 'oz-user');

    viewModel.setUnit(WaterUnit.oz);
    viewModel.signOut();
    await viewModel.signIn(emailOrUsername: 'oz-user');

    expect(viewModel.unit, WaterUnit.oz);
    expect(viewModel.formatVolume(500), '17 oz');
  });

  test('oz progress sums the same rounded values shown in the log', () async {
    final viewModel = HydroViewModel();
    await viewModel.signIn(emailOrUsername: 'oz-progress');
    viewModel.setUnit(WaterUnit.oz);
    expect(await viewModel.setBaseGoalMl(2000), isNull);
    viewModel.todayEntries.addAll([
      DrinkEntry(id: 'first', ml: 252, timestamp: DateTime(2026, 12, 29)),
      DrinkEntry(id: 'second', ml: 637, timestamp: DateTime(2026, 12, 29)),
      DrinkEntry(id: 'third', ml: 755, timestamp: DateTime(2026, 12, 29)),
    ]);

    expect(viewModel.todayTotalDisplayUnits, 57);
    expect(viewModel.effectiveGoalDisplayUnits, 68);
    expect(viewModel.remainingTodayDisplayUnits, 11);
  });

  testWidgets('shows the goal popup when rounded oz progress reaches goal', (
    tester,
  ) async {
    final entry = DrinkEntry(
      id: 'near-goal',
      ml: 1997,
      timestamp: DateTime(2026, 12, 29),
    );
    final viewModel = HydroViewModel()
      ..setUnit(WaterUnit.oz)
      ..todayEntries.add(entry);

    expect(viewModel.baseGoalMl, 2000);

    expect(viewModel.todayTotalMl, lessThan(viewModel.effectiveGoalMl));
    expect(viewModel.displayCompletionRatio, 1);

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: viewModel,
        child: const MaterialApp(home: Scaffold(body: DailyProgressHero())),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Goal reached!'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 2400));
    expect(find.text('Goal reached!'), findsNothing);

    viewModel.deleteDrinkWithUndo(entry);
    await tester.pump();
    viewModel.addDrink(1997);
    await tester.pump();
    await tester.pump();

    expect(find.text('Goal reached!'), findsOneWidget);
  });
}
