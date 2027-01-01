import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hydrotrack/data/database/database_helper.dart';
import 'package:hydrotrack/data/repositories/repositories.dart';
import 'package:hydrotrack/models/hydro_enums.dart';
import 'package:hydrotrack/screens/reminders_tab.dart';
import 'package:hydrotrack/services/notification_service.dart';
import 'package:hydrotrack/viewmodels/hydro_viewmodel.dart';
import 'package:hydrotrack/widgets/undo_toast.dart';
import 'package:provider/provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

TimeOfDay at(int hour, [int minute = 0]) =>
    TimeOfDay(hour: hour, minute: minute);

class _ClockViewModel extends HydroViewModel {
  TimeOfDay now = at(8, 59);

  @override
  ({TimeOfDay? nextTime, String statusLabel}) get nextReminderSummary =>
      nextReminderAt(now);
}

class _TestNotifications extends Fake implements NotificationService {
  bool granted = false;
  int attempts = 0;
  int requests = 0;
  int settingsOpened = 0;

  @override
  Future<void> openSettings() async {
    settingsOpened++;
  }

  @override
  Future<bool> requestAndroidPermission() async {
    requests++;
    return granted;
  }

  @override
  Future<void> showHydrationNotification({
    required String title,
    required String body,
    required String add250Label,
    required String add500Label,
    bool isCheckIn = false,
    bool vibrationOnly = false,
  }) async {
    attempts++;
    throw StateError('Test notification unavailable');
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfiNoIsolate;
  });

  setUp(() async {
    await DatabaseHelper.instance.resetDatabase(inMemory: true);
  });

  tearDown(DatabaseHelper.instance.close);

  Future<HydroViewModel> signedIn() async {
    final vm = HydroViewModel();
    addTearDown(vm.dispose);
    await vm.signIn(emailOrUsername: 'river');
    return vm;
  }

  test(
    'missing preferences recover defaults without losing saved times',
    () async {
      final vm = await signedIn();
      await vm.addCustomReminder(at(9));
      final userId = (await UserRepository().getUserByUsername('river'))!.id!;
      final db = await DatabaseHelper.instance.database;
      await db.delete(
        'reminder_settings',
        where: 'user_id = ?',
        whereArgs: [userId],
      );

      await vm.signIn(emailOrUsername: 'river');
      expect(vm.remindersAvailable, isTrue);
      expect(vm.customTimes.single.time, at(9));
      expect(vm.intervalHours, 2);
      await vm.setIntervalHours(3);
      expect(
        (await ReminderSettingsRepository().getByUserId(userId))?.intervalHours,
        3,
      );
    },
  );

  test('pause at goal agrees with Today when ounces round to 100%', () async {
    final vm = await signedIn();
    vm.setUnit(WaterUnit.oz);
    vm.addDrink(1997);
    await vm.setReminderSwitches(pauseGoal: true);
    expect(vm.displayCompletionRatio, 1);
    expect(vm.nextReminderSummary.nextTime, at(7));
    expect(vm.nextReminderSummary.statusLabel, contains('Tomorrow'));
    expect(vm.nextReminderSummary.statusLabel, contains('Daily goal reached'));
    await vm.setReminderSwitches(pauseGoal: false);
    expect(vm.nextReminderSummary.nextTime, isNotNull);
  });

  test('a double tap on delete keeps the undo action', () async {
    final vm = await signedIn();
    await vm.addCustomReminder(at(9));
    final item = vm.customTimes.single;
    await Future.wait([
      vm.deleteCustomReminderWithUndo(item),
      vm.deleteCustomReminderWithUndo(item),
    ]);
    expect(vm.customTimes, isEmpty);
    expect(vm.toastUndoCallback, isNotNull);
    vm.toastUndoCallback!();
    await vm.signIn(emailOrUsername: 'river');
    expect(vm.customTimes.single.time, at(9));
  });

  test(
    'signing out while loading cannot restore a previous schedule',
    () async {
      final vm = await signedIn();
      await vm.addCustomReminder(at(10));
      vm.signOut();
      final loading = vm.signIn(emailOrUsername: 'river');
      vm.signOut();
      await loading;
      expect(vm.isAuthenticated, isFalse);
      expect(vm.remindersAvailable, isFalse);
      expect(vm.customTimes, isEmpty);
    },
  );

  test(
    'an empty account handle cannot reopen the signed-out schedule',
    () async {
      final vm = await signedIn();
      await vm.addCustomReminder(at(9));
      vm.signOut();
      await vm.signIn(emailOrUsername: '@example.com');
      expect(vm.isAuthenticated, isFalse);
      expect(vm.customTimes, isEmpty);
    },
  );

  test('a pending save can finish after the view model is disposed', () async {
    final vm = HydroViewModel();
    await vm.signIn(emailOrUsername: 'river');
    final adding = vm.addCustomReminder(at(10));
    vm.dispose();
    await adding;
    final fresh = await signedIn();
    expect(fresh.customTimes.single.time, at(10));
  });

  test(
    'a stale toggle or delete cannot overwrite a more recent edit',
    () async {
      final first = await signedIn();
      await first.addCustomReminder(at(9));
      final second = await signedIn();
      final id = first.customTimes.single.id;

      await first.updateCustomReminderTime(id, at(10));
      await second.toggleCustomReminder(id, false);
      expect(second.customTimes.single.time, at(10));
      expect(second.toastMessage, contains('changed'));
      await second.toggleCustomReminder(id, false);
      await first.deleteCustomReminderWithUndo(first.customTimes.single);
      expect(first.customTimes.single.enabled, isFalse);
      expect(first.toastUndoCallback, isNull);
      final fresh = await signedIn();
      expect(fresh.customTimes.single.time, at(10));
      expect(fresh.customTimes.single.enabled, isFalse);
    },
  );

  test('a duplicate from another view refreshes the saved times', () async {
    final first = await signedIn();
    final second = await signedIn();
    await first.addCustomReminder(at(8, 15));
    await second.addCustomReminder(at(8, 15));
    expect(second.toastMessage, contains('already exists'));
    expect(second.customTimes.single.id, first.customTimes.single.id);
  });

  test(
    'a stale preference save refreshes without resetting other changes',
    () async {
      final first = await signedIn();
      final second = await signedIn();
      await first.setActiveHours(at(20), at(5));
      await second.setIntervalHours(4);
      expect(second.activeStart, at(20));
      expect(second.toastMessage, contains('changed'));
      await second.setIntervalHours(4);
      final fresh = await signedIn();
      expect(fresh.activeEnd, at(5));
      expect(fresh.intervalHours, 4);
    },
  );

  test(
    'restores preferences and sorted times with their database IDs',
    () async {
      final vm = await signedIn();
      expect(vm.customTimes, isEmpty);
      expect(vm.activeStart, at(7));
      expect(vm.activeEnd, at(23));
      expect(vm.vibrationOnly, isTrue);

      await Future.wait([
        vm.setIntervalHours(4),
        vm.setActiveHours(at(20, 15), at(6, 5)),
        vm.setReminderSwitches(
          checkIn: false,
          vibeOnly: false,
          pauseGoal: false,
        ),
        vm.setReminderMode(ReminderMode.customTimes),
        vm.addCustomReminder(at(21, 30)),
        vm.addCustomReminder(at(1, 5)),
      ]);
      final id = vm.customTimes.last.id;
      await vm.toggleCustomReminder(id, false);
      await vm.updateCustomReminderTime(id, at(0, 7));
      final userId = (await UserRepository().getUserByUsername('river'))!.id!;
      final saved = await ReminderRepository().getRemindersByUser(userId);
      expect(saved.map((r) => r.time), ['00:07', '01:05']);

      final fresh = await signedIn();
      expect(fresh.reminderMode, ReminderMode.customTimes);
      expect(fresh.intervalHours, 4);
      expect(fresh.activeStart, at(20, 15));
      expect(fresh.activeEnd, at(6, 5));
      expect(fresh.dailyCheckIn, isFalse);
      expect(fresh.vibrationOnly, isFalse);
      expect(fresh.pauseAtGoal, isFalse);
      expect(fresh.customTimes.map((r) => r.time), [at(0, 7), at(1, 5)]);
      expect(fresh.customTimes.first.id, id);
      expect(fresh.customTimes.first.enabled, isFalse);
      await fresh.deleteCustomReminderWithUndo(fresh.customTimes.first);
      await fresh.setReminderMode(ReminderMode.interval);
      await vm.signIn(emailOrUsername: 'river');
      expect(vm.reminderMode, ReminderMode.interval);
      expect(vm.customTimes.single.time, at(1, 5));
    },
  );

  test('undo restores the latest queued edit and enabled state', () async {
    final vm = await signedIn();
    await vm.addCustomReminder(at(9));
    final original = vm.customTimes.single;
    vm.updateCustomReminderTime(original.id, at(10));
    vm.toggleCustomReminder(original.id, false);
    await vm.deleteCustomReminderWithUndo(original);
    vm.toastUndoCallback!();
    vm.signOut();
    await vm.signIn(emailOrUsername: 'river');
    expect(vm.customTimes.single.time, at(10));
    expect(vm.customTimes.single.enabled, isFalse);
  });

  test('sign-out isolates pending writes, stale deletes and undo', () async {
    final vm = await signedIn();
    await vm.addCustomReminder(at(9));
    final old = vm.customTimes.single;
    await vm.deleteCustomReminderWithUndo(old);
    final undo = vm.toastUndoCallback!;
    vm.setReminderMode(ReminderMode.customTimes);
    vm.addCustomReminder(at(10));
    vm.signOut();
    expect(vm.customTimes, isEmpty);
    expect(vm.toastUndoCallback, isNull);
    await vm.signIn(emailOrUsername: 'lake');
    expect(vm.reminderMode, ReminderMode.interval);
    expect(vm.customTimes, isEmpty);
    undo();
    await vm.addCustomReminder(at(10));
    final other = vm.customTimes.single;
    vm.signOut();
    await vm.signIn(emailOrUsername: 'river');
    expect(vm.reminderMode, ReminderMode.customTimes);
    expect(vm.customTimes.single.time, at(10));
    await vm.deleteCustomReminderWithUndo(other);
    expect(vm.toastMessage, contains('Could not save'));
    await vm.signIn(emailOrUsername: 'lake');
    expect(vm.customTimes.single.id, other.id);
  });

  test('rejects duplicates, equal bounds and out-of-range intervals', () async {
    final vm = await signedIn();
    await vm.addCustomReminder(at(8));
    await vm.addCustomReminder(at(8));
    expect(vm.toastMessage, contains('already exists'));
    await vm.addCustomReminder(at(9));
    await vm.updateCustomReminderTime(vm.customTimes.last.id, at(8));
    expect(vm.toastMessage, contains('already exists'));
    expect(vm.customTimes.map((r) => r.time), [at(8), at(9)]);
    await vm.setActiveHours(at(5), at(5));
    expect(vm.toastMessage, contains('must be different'));
    for (final hours in [0, 5]) {
      await vm.setIntervalHours(hours);
      expect(vm.toastMessage, contains('1 to 4'));
    }
    await vm.signIn(emailOrUsername: 'river');
    expect(vm.intervalHours, 2);
    expect(vm.activeStart, at(7));
    expect(vm.activeEnd, at(23));
    expect(vm.customTimes.map((r) => r.time), [at(8), at(9)]);
  });

  test(
    'a failed write leaves the last saved state and the queue usable',
    () async {
      final vm = await signedIn();
      final db = await DatabaseHelper.instance.database;
      await vm.addCustomReminder(at(12));
      await db.execute('''
      CREATE TRIGGER reject_update BEFORE UPDATE ON reminders
      BEGIN SELECT RAISE(ABORT, 'test failure'); END
    ''');
      await vm.updateCustomReminderTime(vm.customTimes.single.id, at(14));
      expect(vm.toastMessage, contains('Could not save'));
      expect(vm.customTimes.single.time, at(12));
      await vm.addCustomReminder(at(16));
      expect(vm.customTimes.map((r) => r.time), [at(12), at(16)]);
    },
  );

  test('a failed load hides old data and can be retried', () async {
    final vm = await signedIn();
    final db = await DatabaseHelper.instance.database;
    await vm.addCustomReminder(at(9));
    await db.execute('ALTER TABLE reminders RENAME TO unavailable');
    await vm.signIn(emailOrUsername: 'river');
    expect(vm.remindersAvailable, isFalse);
    expect(vm.customTimes, isEmpty);
    await db.execute('ALTER TABLE unavailable RENAME TO reminders');
    await vm.retryLoadReminders();
    expect(vm.customTimes.single.time, at(9));
  });

  test('next reminder respects overnight windows and disabled times', () async {
    final vm = await signedIn();
    await vm.setActiveHours(at(20), at(6));
    expect(vm.nextReminderAt(at(19, 59)).nextTime, at(20));
    expect(vm.nextReminderAt(at(23, 30)).nextTime, at(0));
    expect(vm.nextReminderAt(at(5)).nextTime, at(20));
    await vm.setReminderMode(ReminderMode.customTimes);
    await vm.addCustomReminder(at(6));
    await vm.addCustomReminder(at(12));
    // The check-in still runs at the start even when all chosen times are quiet.
    expect(vm.nextReminderAt(at(9)).nextTime, at(20));
    await vm.setReminderSwitches(checkIn: false);
    expect(vm.nextReminderSummary.nextTime, isNull);
    await vm.addCustomReminder(at(1));
    expect(vm.nextReminderAt(at(23)).nextTime, at(1));
    await vm.toggleCustomReminder(vm.customTimes.first.id, false);
    expect(vm.nextReminderSummary.nextTime, isNull);
  });

  testWidgets(
    'permission is requested only on entering Reminders, denial links to settings',
    (tester) async {
      final vm = await signedIn();
      final notifications = _TestNotifications();
      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: vm,
          child: MaterialApp(
            home: Scaffold(
              body: RemindersTab(notificationService: notifications),
            ),
          ),
        ),
      );
      expect(notifications.requests, 0);
      vm.setTab(2);
      await tester.pumpAndSettle();
      expect(notifications.requests, 1);
      expect(find.text('Paused'), findsOneWidget);
      await tester.tap(find.text('Open Settings'));
      await tester.pumpAndSettle();
      expect(notifications.settingsOpened, 1);
      await vm.setIntervalHours(3);
      await tester.pumpAndSettle();
      expect(notifications.requests, 1);
      notifications.granted = true;
      await tester.tap(find.text('Allow'));
      await tester.pumpAndSettle();
      expect(find.text('Paused'), findsNothing);
      expect(find.text('Open Settings'), findsNothing);
      await tester.pumpWidget(const SizedBox());
    },
    variant: TargetPlatformVariant.only(TargetPlatform.android),
  );

  testWidgets('test alerts respect permission and report delivery errors', (
    tester,
  ) async {
    final vm = await signedIn();
    final notifications = _TestNotifications();
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: vm,
        child: MaterialApp(
          home: Scaffold(
            body: RemindersTab(notificationService: notifications),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Test alert'));
    await tester.pumpAndSettle();
    expect(notifications.attempts, 0);
    expect(vm.toastMessage, contains('Permission denied'));
    expect(find.text('Allow'), findsOneWidget);

    notifications.granted = true;
    await tester.tap(find.text('Test check-in'));
    await tester.pumpAndSettle();
    expect(notifications.attempts, 1);
    expect(vm.toastMessage, contains('Could not send'));
    expect(find.text('Allow'), findsNothing);
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  testWidgets('next reminder advances while the tab stays open', (
    tester,
  ) async {
    final vm = _ClockViewModel();
    addTearDown(vm.dispose);
    await vm.signIn(emailOrUsername: 'river');
    await vm.setNotificationPermission(true);
    vm.setTab(2);
    await tester.pumpWidget(
      ChangeNotifierProvider<HydroViewModel>.value(
        value: vm,
        child: const MaterialApp(home: Scaffold(body: RemindersTab())),
      ),
    );
    expect(find.textContaining('in 1m'), findsOneWidget);
    vm.now = at(9);
    await tester.pump(const Duration(minutes: 1));
    expect(find.textContaining('in 2h 0m'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('add, edit, toggle, delete and undo on a narrow screen', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final vm = await signedIn();
    vm.clearToast();
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: vm,
        child: const MaterialApp(
          home: Scaffold(
            body: Stack(children: [RemindersTab(), UndoToastOverlay()]),
          ),
        ),
      ),
    );
    Future<void> tap(Finder finder) async {
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    await tap(find.text('Set times'));
    expect(find.textContaining('No times yet'), findsOneWidget);
    await tap(find.text('Add time'));
    await tap(find.text('Done'));
    expect(vm.customTimes.single.time, at(14));
    await tap(find.text('Add time'));
    await tap(find.text('Done'));
    expect(find.textContaining('already exists'), findsOneWidget);
    await tap(find.byIcon(Icons.edit_outlined));
    expect(find.text('Edit reminder'), findsOneWidget);
    await tester.drag(
      find.byType(ListWheelScrollView).first,
      const Offset(0, -42),
    );
    await tester.pumpAndSettle();
    await tap(find.text('Done'));
    final edited = vm.customTimes.single;
    expect(edited.time, isNot(at(14)));
    await tap(find.byType(Switch).first);
    expect(vm.customTimes.single.enabled, isFalse);
    await tap(find.byTooltip('Delete time'));
    expect(vm.customTimes, isEmpty);
    await tap(find.text('Undo'));
    expect(vm.customTimes.single.time, edited.time);
    expect(vm.customTimes.single.enabled, isFalse);
    final userId = (await UserRepository().getUserByUsername('river'))!.id!;
    final saved = await ReminderRepository().getRemindersByUser(userId);
    expect(saved.single.id, vm.customTimes.single.id);
    expect(saved.single.enabled, isFalse);
    await tester.pumpWidget(const SizedBox());
  });
}
