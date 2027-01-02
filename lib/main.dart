import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart';

import '../viewmodels/hydro_viewmodel.dart';
import 'theme/app_theme.dart';
import 'screens/app_shell.dart';
import 'screens/auth_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // The browser needs its own SQLite engine.
  if (kIsWeb) databaseFactory = databaseFactoryFfiWeb;
  runApp(
    ChangeNotifierProvider(
      create: (_) => HydroViewModel(),
      child: const HydroTrackApp(),
    ),
  );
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
      home: state.isRestoringSession
          ? const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          )
          : state.isAuthenticated
            ? const AppShell()
            : const AuthScreen(),
    );
  }
}
