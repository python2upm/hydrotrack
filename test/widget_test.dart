// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:hydrotrack/main.dart';
import 'package:hydrotrack/viewmodels/hydro_viewmodel.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('shows sign-in screen initially', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    final vm = HydroViewModel();
    await tester.runAsync(() => vm.restoreSession());

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: vm,
        child: const HydroTrackApp(),
      )
    );
    await tester.pump();

    expect(find.text('Welcome to HydroTrack'), findsOneWidget);
    expect(find.text('Sign In'), findsOneWidget);
  });
}
