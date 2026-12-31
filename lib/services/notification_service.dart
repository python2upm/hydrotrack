import 'dart:isolate';
import 'dart:ui' show IsolateNameServer;

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../data/repositories/goal_settings_repository.dart';
import '../models/goal_settings.dart';

const _checkInId = 1001;
const _goalPort = 'hydrotrack.goal.changed';
const _goalAction = AndroidNotificationAction(
  'set_goal',
  'Set Goal',
  cancelNotification: false,
  inputs: [
    AndroidNotificationActionInput(label: 'Daily goal in your saved unit'),
  ],
);

AndroidNotificationDetails _details(
  bool vibrationOnly,
  List<AndroidNotificationAction> actions, {
  int? timeoutAfter,
}) => AndroidNotificationDetails(
  vibrationOnly ? 'hydrotrack_vibe_channel' : 'hydrotrack_reminder_channel',
  vibrationOnly ? 'Hydration Reminders (Vibrate)' : 'Hydration Reminders',
  channelDescription: 'Scheduled water intake reminders from HydroTrack',
  importance: Importance.high,
  priority: Priority.high,
  playSound: !vibrationOnly,
  enableVibration: true,
  actions: actions,
  timeoutAfter: timeoutAfter,
);

// Android runs this entry point in another Flutter engine, without the UI.
@pragma('vm:entry-point')
Future<void> handleGoalReply(NotificationResponse response) async {
  if (response.id != _checkInId || response.actionId != _goalAction.id) return;
  final payload = response.payload ?? '';
  final owner = RegExp(r'^goal:([1-9]\d*):([01])$').firstMatch(payload);
  if (owner == null) return;
  final userId = int.tryParse(owner[1]!);
  if (userId == null) return;
  // A cold background engine has no UI port. When the app is running,
  // ignore an old banner if another account has taken over the screen.
  final active = IsolateNameServer.lookupPortByName(_goalPort);
  if (active != null &&
      active != IsolateNameServer.lookupPortByName('$_goalPort.$userId')) {
    return;
  }
  final vibrationOnly = owner[2] == '1';
  var saved = false;
  String message;
  try {
    final result = await GoalSettingsRepository().applyGoalReply(
      userId,
      response.input ?? '',
    );
    final ml = result.ml;
    if (ml == null) {
      message = 'Invalid number. Enter ${result.unit.goalRange}.';
    } else {
      saved = true;
      message = 'Daily goal set to ${result.unit.formatGoal(ml)}.';
      IsolateNameServer.lookupPortByName('$_goalPort.$userId')?.send(userId);
    }
  } catch (e) {
    debugPrint('Check-in save failed: $e');
    message = 'Could not save your goal. Please try again.';
  }

  if (active != IsolateNameServer.lookupPortByName(_goalPort)) return;
  try {
    // Replace the original banner. Only dismiss a confirmed update.
    await FlutterLocalNotificationsPlugin().show(
      id: _checkInId,
      title: 'Daily check-in',
      body: message,
      payload: payload,
      notificationDetails: NotificationDetails(
        android: _details(
          vibrationOnly,
          saved ? const [] : const [_goalAction],
          timeoutAfter: saved ? 4000 : null,
        ),
      ),
    );
  } catch (e) {
    debugPrint('Check-in feedback failed: $e');
  }
}

class NotificationService {
  NotificationService._();
  static final NotificationService instance = NotificationService._();

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _initialized = false;
  int? _checkInUserId;
  ReceivePort? _goalUpdates;

  void listenForGoalReplies(int userId, VoidCallback refresh) {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    _checkInUserId = userId;
    final port = ReceivePort();
    _goalUpdates = port;
    IsolateNameServer.registerPortWithName(port.sendPort, _goalPort);
    IsolateNameServer.registerPortWithName(port.sendPort, '$_goalPort.$userId');
    port.listen((owner) {
      if (owner == userId) refresh();
    });
  }

  Future<void> stopGoalReplies() async {
    if (_goalUpdates == null) return;
    IsolateNameServer.removePortNameMapping('$_goalPort.$_checkInUserId');
    _checkInUserId = null;
    IsolateNameServer.removePortNameMapping(_goalPort);
    _goalUpdates?.close();
    _goalUpdates = null;
    try {
      await _plugin.cancel(id: _checkInId);
    } catch (e) {
      debugPrint('Check-in cancellation failed: $e');
    }
  }

  /// Callback wired from AppShell / HydroViewModel to handle real Android action taps
  void Function(String actionId)? onNotificationAction;

  Future<void> init() async {
    if (_initialized || kIsWeb) return;
    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    const initSettings = InitializationSettings(android: androidInit);
    await _plugin.initialize(
      settings: initSettings,
      onDidReceiveBackgroundNotificationResponse: handleGoalReply,
      onDidReceiveNotificationResponse: (NotificationResponse response) {
        final actionId = response.actionId ?? '';
        if (actionId.isNotEmpty) {
          onNotificationAction?.call(actionId);
        }
      },
    );
    _initialized = true;
  }

  Future<bool> requestAndroidPermission() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return false;
    await init();
    final androidImpl = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    final granted = await androidImpl?.requestNotificationsPermission();
    return granted ?? true;
  }

  Future<void> showHydrationNotification({
    required String title,
    required String body,
    required String add250Label,
    required String add500Label,
    bool isCheckIn = false,
    bool vibrationOnly = false,
  }) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    final owner = _checkInUserId;
    await init();
    if (isCheckIn && (owner == null || owner != _checkInUserId)) {
      throw StateError('Sign in to send a goal check-in.');
    }

    final actions = <AndroidNotificationAction>[
      if (isCheckIn) _goalAction,
      AndroidNotificationAction(
        'add_250',
        add250Label,
        showsUserInterface: true,
        cancelNotification: true,
      ),
      AndroidNotificationAction(
        'add_500',
        add500Label,
        showsUserInterface: true,
        cancelNotification: true,
      ),
      if (!isCheckIn)
        const AndroidNotificationAction(
          'custom_drink',
          'Custom',
          showsUserInterface: true,
          cancelNotification: true,
        ),
    ];

    await _plugin.show(
      id: isCheckIn ? _checkInId : 1002,
      payload: isCheckIn ? 'goal:$owner:${vibrationOnly ? 1 : 0}' : null,
      title: title,
      body: body,
      notificationDetails: NotificationDetails(
        android: _details(vibrationOnly, actions),
      ),
    );
  }
}
