import 'dart:ui' show IsolateNameServer;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' show TimeOfDay;
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../data/repositories/reminder_delivery_repository.dart';
import '../models/intake_input.dart';
import '../viewmodels/reminder_schedule.dart';

const _notificationId = 1001;
const _checkInId = 1002;
const _channel = MethodChannel('hydrotrack/reminders');

/// Android invokes this callback in a separate engine, including when the
/// application is closed. Never rely on the foreground view model here.
@pragma('vm:entry-point')
Future<void> handleReminderAction(NotificationResponse response) async {
  final ticket = response.payload;
  final action = response.actionId;
  if (ticket == null ||
      action == null ||
      response.id != (action == 'set_goal' ? _checkInId : _notificationId)) {
    return;
  }
  final service = NotificationService.instance;
  ReminderResult? result;
  try {
    result = await service._delivery.reply(
      ticket,
      action,
      response.input ?? '',
      DateTime.now(),
    );
    if (result == null) return;
  } catch (e) {
    debugPrint('Reminder reply failed: $e');
  }
  if (result != null && result.saved) {
    IsolateNameServer.lookupPortByName(NotificationService.changePort)
        ?.send(result.userId);
  }
  try {
    await service._feedback(
      ticket,
      action,
      result?.message ?? 'Could not save. Try again.',
      result?.saved ?? false,
    );
  } catch (error) {
    // A failed confirmation must not ask the user to retry a committed write.
    debugPrint('Reminder feedback failed: $error');
  }
}

class NotificationService {
  NotificationService._();
  static final NotificationService instance = NotificationService._();
  static const changePort = 'hydrotrack.reminder.changed';

  final _plugin = FlutterLocalNotificationsPlugin();
  final _delivery = ReminderDeliveryRepository();
  Future<void>? _initializing;
  int? _userId;

  Future<void> init() async {
    try {
      await (_initializing ??= _initialize());
    } catch (_) {
      _initializing = null;
      rethrow;
    }
  }

  Future<void> _initialize() async {
    const settings = InitializationSettings(
      android: AndroidInitializationSettings('ic_hydration'),
    );
    await _plugin.initialize(
      settings: settings,
      onDidReceiveBackgroundNotificationResponse: handleReminderAction,
    );
  }

  AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();

  Future<bool> permissionGranted() async {
    await init();
    return await _android?.areNotificationsEnabled() ?? false;
  }

  Future<bool> requestAndroidPermission() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return false;
    await init();
    return await _android?.requestNotificationsPermission() ?? false;
  }

  Future<void> openSettings() => _channel.invokeMethod('settings');

  Future<void> schedule(int userId, List<int> minutes, int bonusMl) async {
    await init();
    final changedOwner = await _delivery.bind(userId, bonusMl, DateTime.now());
    if (changedOwner || minutes.isEmpty) await _clearBanners();
    _userId = userId;
    await _channel.invokeMethod<void>('schedule', {
      'userId': userId,
      'minutes': minutes,
    });
  }

  Future<void> _clearBanners() async {
    await _plugin.cancel(id: _notificationId);
    await _plugin.cancel(id: _checkInId);
  }

  Future<void> cancel() async {
    _userId = null;
    try {
      await _delivery.clear();
    } finally {
      await _channel.invokeMethod<void>('cancel');
      await _clearBanners();
    }
  }

  /// Recheck persisted state at delivery time. Android may delay an alarm
  /// beyond quiet hours, or the user may have edited it in the meantime.
  Future<void> deliver(int userId, DateTime due, DateTime now) async {
    if (now.isBefore(due) ||
        ReminderDeliveryRepository.day(due) !=
            ReminderDeliveryRepository.day(now)) {
      return;
    }
    final progress = await _delivery.progress(userId, now);
    if (progress == null) return;
    final schedule = await ReminderSchedule.load(userId);
    final slot = TimeOfDay.fromDateTime(due);
    final checkIn = schedule.dailyCheckIn && slot == schedule.activeStart;
    final drink = schedule.drinkMinutes.contains(
      ReminderSchedule.minuteOfDay(slot),
    );
    if (!schedule.isActive(TimeOfDay.fromDateTime(now)) ||
        (!checkIn && !drink) ||
        (schedule.pauseAtGoal && progress.consumed >= progress.goal) ||
        !await permissionGranted()) {
      return;
    }

    final ratio = progress.consumed / progress.goal;
    final title = switch (ratio) {
      < 0.25 => '💧 I’m thirsty! Share a glass?',
      < 0.75 => '💧 Doing okay. Keep it flowing!',
      < 1 => '💧 Almost there. One more sip!',
      _ => '💧 We did it! I’m happy.',
    };
    final unit = progress.unit;
    final remaining = (progress.goal - progress.consumed).clamp(
      0,
      progress.goal,
    );
    // Android shows three action buttons. Use a silent companion for the
    // fourth (Set goal) when both are due, so one alarm only buzzes once.
    if (drink) {
      await _post(
        userId,
        title,
        '$remaining ${unit.name} to go today.',
        vibrationOnly: schedule.vibrationOnly,
        drinkLabels: (
          '+${unit.displayAmount(250)} ${unit.name}',
          '+${unit.displayAmount(500)} ${unit.name}',
        ),
      );
    }
    if (checkIn) {
      await _post(
        userId,
        drink ? 'Daily check-in' : title,
        'Daily goal ${progress.goal} ${unit.name} · $remaining ${unit.name} to go today.',
        vibrationOnly: schedule.vibrationOnly,
        silent: drink,
      );
    }
  }

  Future<void> showHydrationNotification({
    required String title,
    required String body,
    required String add250Label,
    required String add500Label,
    bool isCheckIn = false,
    bool vibrationOnly = false,
  }) async {
    final owner = _userId;
    if (owner == null) throw StateError('Reminder account unavailable');
    await _post(
      owner,
      title,
      body,
      drinkLabels: isCheckIn ? null : (add250Label, add500Label),
      vibrationOnly: vibrationOnly,
    );
  }

  static const _goal = AndroidNotificationAction(
    'set_goal',
    'Set goal',
    cancelNotification: false,
    inputs: [AndroidNotificationActionInput(label: 'Goal in your saved unit')],
  );
  static const _custom = AndroidNotificationAction(
    'custom_drink',
    'Custom',
    cancelNotification: false,
    inputs: [
      AndroidNotificationActionInput(label: 'Amount in your saved unit'),
    ],
  );

  Future<void> _post(
    int owner,
    String title,
    String body, {
    (String, String)? drinkLabels,
    bool silent = false,
    required bool vibrationOnly,
  }) async {
    final checkIn = drinkLabels == null;
    final ticket = await _delivery.issueReply(owner, checkIn: checkIn);
    if (ticket == null) return;
    await _plugin.show(
      id: checkIn ? _checkInId : _notificationId,
      title: title,
      body: body,
      payload: ticket,
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          vibrationOnly
              ? 'hydrotrack_vibe_channel'
              : 'hydrotrack_reminder_channel',
          vibrationOnly
              ? 'Hydration Reminders (Vibrate)'
              : 'Hydration Reminders',
          channelDescription:
              'Scheduled water intake reminders from HydroTrack',
          importance: Importance.high,
          priority: Priority.high,
          subText: vibrationOnly && !silent ? 'Vibrate' : null,
          silent: silent,
          playSound: !vibrationOnly,
          enableVibration: true,
          actions: checkIn
              ? const [_goal]
              : [
                  AndroidNotificationAction(
                    'add_250',
                    drinkLabels.$1,
                    cancelNotification: false,
                  ),
                  AndroidNotificationAction(
                    'add_500',
                    drinkLabels.$2,
                    cancelNotification: false,
                  ),
                  _custom,
                ],
        ),
      ),
    );
  }

  Future<void> _feedback(
    String ticket,
    String action,
    String message,
    bool saved,
  ) async {
    await _plugin.show(
      id: action == 'set_goal' ? _checkInId : _notificationId,
      title: 'HydroTrack',
      body: message,
      payload: ticket,
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          'hydrotrack_responses',
          'Reminder responses',
          playSound: false,
          enableVibration: false,
          onlyAlertOnce: true,
          timeoutAfter: saved ? 4000 : null,
          actions: saved
              ? const []
              : [
                  if (action == 'set_goal')
                    _goal
                  else if (action == 'custom_drink')
                    _custom
                  else
                    AndroidNotificationAction(
                      action,
                      'Retry',
                      cancelNotification: false,
                    ),
                ],
        ),
      ),
    );
  }
}
