import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:hydrotrack/main.dart';
import 'package:hydrotrack/viewmodels/hydro_viewmodel.dart';

void main() {
  testWidgets('HydroTrack app smoke test', (WidgetTester tester) async {
    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => HydroViewModel(),
        child: const HydroTrackApp(),
      ),
    );

    expect(find.text('Welcome to HydroTrack'), findsOneWidget);
  });
}
