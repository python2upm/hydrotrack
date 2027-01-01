import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hydrotrack/data/database/database_helper.dart';
import 'package:hydrotrack/screens/app_shell.dart';
import 'package:hydrotrack/screens/auth_screen.dart';
import 'package:hydrotrack/theme/app_theme.dart';
import 'package:hydrotrack/viewmodels/hydro_viewmodel.dart';
import 'package:hydrotrack/widgets/plus_modal.dart';
import 'package:provider/provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfiNoIsolate;
  });
  setUp(() => DatabaseHelper.instance.resetDatabase(inMemory: true));
  tearDown(DatabaseHelper.instance.close);

  double contrast(Color text, Color background) {
    final a = text.computeLuminance();
    final b = background.computeLuminance();
    return a > b ? (a + .05) / (b + .05) : (b + .05) / (a + .05);
  }

  testWidgets(
    'Smart Goal preview shows only the boost that fits below the cap',
    (tester) async {
      final vm = HydroViewModel()
        ..baseGoalMl = 9800
        ..hotWeatherEnabled = true
        ..isPlusUnlocked = true;
      addTearDown(vm.dispose);
      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: vm,
          child: MaterialApp(
            theme: AppTheme.light(),
            home: Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () => showPlusModal(context),
                  child: const Text('Preview'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Preview'));
      await tester.pumpAndSettle();
      expect(find.text(vm.formatVolume(10000)), findsOneWidget);
      expect(find.text('+${vm.formatVolume(200)} boost'), findsOneWidget);
      expect(vm.baseGoalMl, 9800);
    },
  );

  for (final theme in [AppTheme.light(), AppTheme.dark()]) {
    final mode = theme.brightness.name;
    test('$mode text and status colors remain readable on their surfaces', () {
      final colors = theme.colorScheme;
      for (final style in [
        theme.textTheme.headlineSmall,
        theme.textTheme.titleMedium,
        theme.textTheme.bodyMedium,
      ]) {
        expect(style!.color, isNotNull);
        expect(
          contrast(style.color!, colors.surface),
          greaterThanOrEqualTo(4.5),
        );
      }
      for (final pair in [
        (colors.onSurfaceVariant, colors.surface),
        (colors.onSurfaceVariant, theme.scaffoldBackgroundColor),
        (colors.primary, colors.surface),
        (colors.onPrimary, colors.primary),
        (colors.onPrimaryContainer, colors.primaryContainer),
        (colors.error, colors.surface),
        for (final tone in [colors.warning, colors.success])
          (tone, Color.alphaBlend(tone.withValues(alpha: .14), colors.surface)),
      ]) {
        expect(
          contrast(pair.$1, pair.$2),
          greaterThanOrEqualTo(4.5),
          reason: '${pair.$1} on ${pair.$2}',
        );
      }
    });

    testWidgets('$mode core screens fit a narrow phone with enlarged text', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 640);
      addTearDown(tester.view.reset);
      final vm = HydroViewModel();
      addTearDown(vm.dispose);
      Widget app(Widget home) => ChangeNotifierProvider.value(
        value: vm,
        child: MaterialApp(
          theme: theme,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: const TextScaler.linear(1.2),
              disableAnimations: true,
            ),
            child: child!,
          ),
          home: home,
        ),
      );

      await tester.pumpWidget(app(const AuthScreen()));
      expect(find.text('Sign In'), findsOneWidget);
      await vm.signIn(emailOrUsername: 'river');
      vm.clearToast();
      await tester.pumpWidget(app(const AppShell()));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Custom'), findsOneWidget);

      for (final tab in ['Insights', 'Reminders', 'You', 'Today']) {
        await tester.tap(find.text(tab).last);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: tab);
        final title = tester.widget<Text>(find.text(tab).first);
        expect(title.style?.fontSize, theme.textTheme.headlineSmall!.fontSize);
        expect(
          tester.getTopLeft(find.text(tab).first).dx,
          AppLayout.screen.left,
        );
      }

      expect(tester.getCenter(find.byTooltip('Add water')).dx, closeTo(160, 1));
      await tester.tap(find.byTooltip('Add water'));
      await tester.pumpAndSettle();
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Add'));
      await tester.pumpAndSettle();
      expect(
        tester.getBottomRight(find.text('Add')).dy,
        lessThanOrEqualTo(340),
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });
  }
}
