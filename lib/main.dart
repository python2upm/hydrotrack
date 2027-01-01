import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart';

import 'services/notification_service.dart';
import 'viewmodels/hydro_viewmodel.dart';
import 'theme/app_theme.dart';
import 'screens/app_shell.dart';
import 'screens/auth_screen.dart';

void main() {
  // The browser needs its own SQLite engine.
  if (kIsWeb) databaseFactory = databaseFactoryFfiWeb;
  runApp(
    ChangeNotifierProvider(
      create: (_) => HydroViewModel(
        notifications:
            !kIsWeb && defaultTargetPlatform == TargetPlatform.android
            ? NotificationService.instance
            : null,
      ),
      child: const HydroTrackApp(),
    ),
  );
}

// Android starts this entry point without constructing the application UI.
@pragma('vm:entry-point')
Future<void> deliverHydrationReminder(List<String> args) async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await NotificationService.instance.deliver(
      int.parse(args[0]),
      DateTime.fromMillisecondsSinceEpoch(int.parse(args[1])),
      DateTime.now(),
    );
  } catch (error) {
    debugPrint('Reminder delivery failed: $error');
  } finally {
    await const MethodChannel('hydrotrack/reminders')
        .invokeMethod<void>('finished');
  }
}

class HydroTrackApp extends StatelessWidget {
  const HydroTrackApp({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<HydroViewModel>();
    return MaterialApp(
      title: 'HydroTrack',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: state.themeMode,
      home: state.isAuthenticated ? const AppShell() : const AuthScreen(),
    );
  }
}
