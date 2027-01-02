import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:hydrotrack/data/database/database_helper.dart';
import 'package:hydrotrack/viewmodels/hydro_viewmodel.dart';
import 'package:hydrotrack/widgets/add_water_sheet.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await DatabaseHelper.instance.resetDatabase(inMemory: true);
  });

  tearDown(() async {
    await DatabaseHelper.instance.close();
  });

  Future<HydroViewModel> openSheet(WidgetTester tester, String? source) async {
    final viewModel = HydroViewModel();
    await tester.pumpWidget(
      ChangeNotifierProvider<HydroViewModel>.value(
        value: viewModel,
        child: MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => showAddWaterSheet(context, source: source),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    return viewModel;
  }

  for (final origin in <String?>[null, 'notification']) {
    testWidgets('typed amount, origin $origin', (tester) async {
      final viewModel = await openSheet(tester, origin);
      await tester.enterText(find.byType(TextField), '300');
      await tester.tap(find.text('Add'));
      await tester.pumpAndSettle();

      expect(viewModel.todayEntries.single.source, origin ?? 'custom');
    });

    testWidgets('preset amount, origin $origin', (tester) async {
      final viewModel = await openSheet(tester, origin);
      await tester.tap(find.byType(ActionChip).first);
      await tester.pumpAndSettle();

      expect(viewModel.todayEntries.single.source, origin ?? 'quick');
    });
  }

test('source is kept in the database through edit and Undo', () async {
    final viewModel = HydroViewModel();
    Future<String> reloadedSource() async {
      await Future<void>.delayed(const Duration(milliseconds: 50));
      viewModel.signOut();
      await viewModel.signIn(
        emailOrUsername: 'source-user',
        password: 'password123',
      );
      return viewModel.todayEntries.single.source;
    }

    await viewModel.register(
      displayNameInput: 'Source User',
      emailOrUsername: 'source-user',
      password: 'password123',
    );
    viewModel.addDrink(300, source: 'notification');
    expect(await reloadedSource(), 'notification');

    final entry = viewModel.todayEntries.single;
    viewModel.updateDrink(entry, 400, entry.timestamp);
    expect(await reloadedSource(), 'notification');

    viewModel.deleteDrinkWithUndo(viewModel.todayEntries.single);
    viewModel.toastUndoCallback!();
    expect(await reloadedSource(), 'notification');
  });
}
