import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../data/repositories/repositories.dart';
import '../models/custom_reminder_time.dart';
import '../models/day_history.dart';
import '../models/drink_entry.dart';
import '../models/goal_settings.dart';
import '../models/hydro_enums.dart';
import '../models/intake_input.dart';
import '../models/intake_log.dart';
import '../models/user.dart';
import '../services/notification_service.dart';
import 'reminder_schedule.dart';

class InsightBucket {
  final String label;
  final String headerTitle;
  final int totalMl;
  final int goalMl;
  final bool metGoal;
  final String statusBadge;

  const InsightBucket({
    required this.label,
    required this.headerTitle,
    required this.totalMl,
    required this.goalMl,
    required this.metGoal,
    required this.statusBadge,
  });
}

class HydroViewModel extends ChangeNotifier {
  static const double mlPerOz = GoalSettings.mlPerOz;
  static const int minGoalMl = GoalSettings.minMl;
  static const int maxGoalMl = GoalSettings.maxMl;

  // Navigation
  int currentTabIndex = 0; // 0: Today, 1: Insights, 2: Reminders, 3: You

  // Auth & Profile
  bool isAuthenticated = false;
  String displayName = 'Shawn';
  String username = 'shawnhee';

  // Preferences
  WaterUnit unit = WaterUnit.ml;
  AppThemeSetting themeSetting = AppThemeSetting.auto;

  // Goals & Smart Goal (HydroTrack+)
  int baseGoalMl = 2500;
  bool isPlusUnlocked = false;
  bool exerciseEnabled = false;
  int exerciseMinutes = 30;
  bool hotWeatherEnabled = false;

  // Today's Intake & Streaks
  final List<DrinkEntry> todayEntries = [];
  TimeOfDay? todayGoalReachedAt;
  bool celebrationShownToday = false;
  int currentStreak = 4;
  int longestStreak = 12;

  // History
  final List<DayHistory> history = [];

  HydroViewModel({this._notifications}) {
    _seedInitialHistory();
  }

  void _seedInitialHistory() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    const sampleVolumes = [
      2100,
      2600,
      1800,
      2550,
      2900,
      2400,
      1500,
      2650,
      2750,
      2200,
      2500,
      3100,
      1950,
      2550,
      2800,
      2450,
      1700,
      2600,
      2950,
      2500,
      2300,
      2700,
      1600,
      2550,
      2850,
      2600,
      2150,
      2750,
      2400,
    ];
    for (int i = 0; i < sampleVolumes.length; i++) {
      final daysAgo = sampleVolumes.length - i;
      final date = today.subtract(Duration(days: daysAgo));
      final ml = sampleVolumes[i];
      final met = ml >= 2500;
      history.add(
        DayHistory(
          date: date,
          totalMl: ml,
          goalMl: 2500,
          goalReachedAt: met
              ? TimeOfDay(hour: 16 + (i % 5), minute: (i * 13) % 60)
              : null,
        ),
      );
    }
  }

  // Reminders
  final NotificationService? _notifications;
  Future<void> _deliveryQueue = Future.value();
  String? reminderDeliveryError;
  bool notificationPermissionGranted = false;
  ReminderSchedule? _schedule;
  bool get remindersAvailable => _schedule != null;
  ReminderMode get reminderMode => _schedule?.mode ?? ReminderMode.interval;
  int get intervalHours => _schedule?.intervalHours ?? 2;
  List<CustomReminderTime> get customTimes => _schedule?.times ?? const [];
  TimeOfDay get activeStart =>
      _schedule?.activeStart ?? const TimeOfDay(hour: 7, minute: 0);
  TimeOfDay get activeEnd =>
      _schedule?.activeEnd ?? const TimeOfDay(hour: 23, minute: 0);
  bool get dailyCheckIn => _schedule?.dailyCheckIn ?? true;
  bool get vibrationOnly => _schedule?.vibrationOnly ?? true;
  bool get pauseAtGoal => _schedule?.pauseAtGoal ?? true;

  // Toast / Undo state
  String? toastMessage;
  VoidCallback? toastUndoCallback;
  int toastRevision = 0;

  // --- Database ---
  final _users = UserRepository();
  final _goals = GoalSettingsRepository();
  final _logs = IntakeLogRepository();
  int? _userId;
  int? get userId => _userId;
  String? _loadedDay;
  Object? _signInAttempt;
  final _pendingReminderDeletes = <int, Future<void>>{};
  final Map<String, int> _rowIds = {}; // DrinkEntry.id -> intake_logs.id
  Future<void> _pending = Future.value();

  // Runs database writes one at a time, in the order they were made.
  void _save(Future<void> Function(int userId) write) {
    final userId = _userId;
    if (userId == null) return;
    _pending = _pending.then((_) => write(userId)).catchError((Object e) {
      debugPrint('Database write failed: $e');
      if (_userId == userId) showToast('Could not save your change');
    });
  }

  String _dateKey(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  IntakeLog _toLog(int userId, DrinkEntry e, {int? id}) => IntakeLog(
    id: id,
    userId: userId,
    date: _dateKey(e.timestamp),
    volumeMl: e.ml,
    loggedAt: e.timestamp.toIso8601String(),
    source: e.source,
  );

  void _saveNewEntry(DrinkEntry e) => _save((userId) async {
    _rowIds[e.id] = await _logs.insertLog(_toLog(userId, e));
  });

  Future<void> _loadFromDatabase(Object attempt) async {
    await _pending;
    if (_signInAttempt != attempt) return;
    _rowIds.clear();
    todayEntries.clear();
    todayGoalReachedAt = null;
    celebrationShownToday = false;
    exerciseEnabled = false;
    hotWeatherEnabled = false;

    var user = await _users.getUserByUsername(username);
    if (_signInAttempt != attempt) return;
    if (user == null) {
      // Placeholder credentials until real authentication is built.
      final id = await _users.createUser(
        User(
          username: username,
          passwordHash: 'not-set',
          salt: 'not-set',
          displayName: displayName,
          createdAt: DateTime.now().toIso8601String(),
        ),
      );
      user = await _users.getUserById(id);
    }
    final userId = user!.id!;
    final goal = await _goals.getByUserId(userId);
    final day = _dateKey(DateTime.now());
    final logs = await _logs.getLogsByUserAndDate(userId, day);
    if (_signInAttempt != attempt) return;
    _loadedDay = day;
    displayName = user.displayName ?? displayName;
    unit = WaterUnit.values.byName(user.unit);
    baseGoalMl = goal?.baseGoalMl ?? GoalSettings.defaultMl;
    var total = 0;
    for (final log in logs) {
      final at = DateTime.parse(log.loggedAt);
      final entry = DrinkEntry(
        id: 'db_${log.id}',
        ml: log.volumeMl,
        timestamp: at,
        source: log.source,
      );
      _rowIds[entry.id] = log.id!;
      todayEntries.insert(0, entry); // newest first
      total += log.volumeMl;
      if (total >= effectiveGoalMl) {
        todayGoalReachedAt ??= TimeOfDay.fromDateTime(at);
      }
    }
    celebrationShownToday = todayGoalReachedAt != null;
    _userId = userId;
    final schedule = await ReminderSchedule.load(userId);
    if (_signInAttempt == attempt) _schedule = schedule;
  }

  // --- View-Specific Data Arrangement (MVVM Presentation Getters) ---

  String get userInitials {
    final parts = displayName.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return 'HT';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  List<DayHistory> get full30DaySeries {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    return [
      ...history,
      DayHistory(
        date: today,
        totalMl: todayTotalMl,
        goalMl: effectiveGoalMl,
        goalReachedAt: todayGoalReachedAt,
      ),
    ];
  }

  List<DayHistory> get last7DaysSeries {
    final all = full30DaySeries;
    return all.sublist(math.max(0, all.length - 7));
  }

  List<DayHistory> get last28DaysSeries {
    final all = full30DaySeries;
    return all.sublist(math.max(0, all.length - 28));
  }

  List<InsightBucket> get monthlyWeeklyBuckets {
    final days = last28DaysSeries;
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    String fmtDate(DateTime dt) => '${dt.day} ${months[dt.month - 1]}';

    return List.generate(4, (wIndex) {
      final start = wIndex * 7;
      final end = math.min(start + 7, days.length);
      final slice = start < days.length
          ? days.sublist(start, end)
          : <DayHistory>[];

      final avgTotalMl = slice.isEmpty
          ? 0
          : (slice.fold<int>(0, (s, d) => s + d.totalMl) / slice.length)
                .round();
      final avgGoalMl = slice.isEmpty
          ? effectiveGoalMl
          : (slice.fold<int>(0, (s, d) => s + d.goalMl) / slice.length).round();
      final metDays = slice.where((d) => d.totalMl >= d.goalMl).length;
      final rangeText = slice.isNotEmpty
          ? '${fmtDate(slice.first.date)} – ${fmtDate(slice.last.date)}'
          : '';

      return InsightBucket(
        label: 'W${wIndex + 1}',
        headerTitle: 'Week ${wIndex + 1} · $rangeText (Daily avg)',
        totalMl: avgTotalMl,
        goalMl: avgGoalMl,
        metGoal: avgTotalMl >= avgGoalMl,
        statusBadge: '$metDays / ${slice.length} days met',
      );
    });
  }

  int get _goalBonusMl {
    int bonus = 0;
    if (isPlusUnlocked) {
      if (exerciseEnabled) bonus += ((exerciseMinutes / 30) * 350).round();
      if (hotWeatherEnabled) bonus += 500;
    }
    return bonus;
  }

  int get effectiveGoalMl =>
      (baseGoalMl + _goalBonusMl).clamp(minGoalMl, maxGoalMl);

  int get todayTotalMl => todayEntries.fold(0, (sum, e) => sum + e.ml);

  int get remainingTodayMl => (effectiveGoalMl - todayTotalMl).clamp(0, 10000);

  int get todayTotalDisplayUnits =>
      todayEntries.fold(0, (sum, e) => sum + fromMlForInput(e.ml));

  int get effectiveGoalDisplayUnits => fromMlForInput(effectiveGoalMl);

  int get remainingTodayDisplayUnits =>
      (effectiveGoalDisplayUnits - todayTotalDisplayUnits).clamp(0, 10000);

  double get displayCompletionRatio => effectiveGoalDisplayUnits == 0
      ? 0
      : (todayTotalDisplayUnits / effectiveGoalDisplayUnits).clamp(0.0, 2.0);

  double get completionRatio => effectiveGoalMl == 0
      ? 0
      : (todayTotalMl / effectiveGoalMl).clamp(0.0, 2.0);

  ThemeMode get themeMode {
    switch (themeSetting) {
      case AppThemeSetting.light:
        return ThemeMode.light;
      case AppThemeSetting.dark:
        return ThemeMode.dark;
      case AppThemeSetting.auto:
        return ThemeMode.system;
    }
  }

  // Unit Helpers
  String formatVolume(int ml, {bool includeUnit = true}) {
    if (unit == WaterUnit.ml) {
      return includeUnit ? '$ml ml' : '$ml';
    } else {
      final oz = (ml / mlPerOz).round();
      return includeUnit ? '$oz oz' : '$oz';
    }
  }

  String formatDisplayNumber(int value) {
    final text = value.toString();
    if (unit != WaterUnit.ml) return text;
    return text.replaceAllMapped(RegExp(r'\B(?=(\d{3})+$)'), (_) => ',');
  }

  String formatDisplayUnits(int value) =>
      '${formatDisplayNumber(value)} ${unit.name}';

  int toMl(double inputValue) {
    if (unit == WaterUnit.ml) return inputValue.round();
    return (inputValue * mlPerOz).round();
  }

  int fromMlForInput(int ml) => unit.displayAmount(ml);

  String goalInputText(int ml) => unit.goalInputText(ml);

  ({int? ml, String? error}) parseGoalInput(String text) =>
      unit.parseGoalInput(text);

  String? validateIntakeMl(int ml) => unit.intakeError(ml);

  ({int? ml, String? error}) parseIntakeInput(String text) =>
      unit.parseIntake(text);

  // Actions
  void setTab(int index) {
    currentTabIndex = index;
    notifyListeners();
  }

  void setUnit(WaterUnit newUnit) {
    if (unit == newUnit) return;
    unit = newUnit;
    _save((userId) async {
      final old = await _users.getUserById(userId);
      if (old == null) return;
      await _users.updateUser(
        User(
          id: userId,
          username: old.username,
          passwordHash: old.passwordHash,
          salt: old.salt,
          displayName: old.displayName,
          unit: newUnit.name,
          theme: old.theme,
          tier: old.tier,
          tierSig: old.tierSig,
          createdAt: old.createdAt,
        ),
      );
    });
    notifyListeners();
  }

  void setTheme(AppThemeSetting setting) {
    themeSetting = setting;
    notifyListeners();
  }

  void showToast(String message, {VoidCallback? onUndo}) {
    toastMessage = message;
    toastUndoCallback = onUndo;
    toastRevision++;
    notifyListeners();
  }

  void clearToast() {
    toastMessage = null;
    toastUndoCallback = null;
    notifyListeners();
  }

  String? addDrink(int ml, {DateTime? at, String source = 'custom'}) {
    final error = validateIntakeMl(ml);
    if (error != null) {
      showToast(error);
      return error;
    }
    final wasBelowGoal = todayTotalMl < effectiveGoalMl;
    final entry = DrinkEntry(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      ml: ml,
      timestamp: at ?? DateTime.now(),
      source: source,
    );
    todayEntries.insert(0, entry);
    _saveNewEntry(entry);

    if (wasBelowGoal && todayTotalMl >= effectiveGoalMl) {
      todayGoalReachedAt ??= TimeOfDay.now();
    }
    showToast('Added ${formatVolume(ml)}');
    notifyListeners();
    return null;
  }

  void deleteDrinkWithUndo(DrinkEntry entry) {
    final index = todayEntries.indexOf(entry);
    if (index == -1) return;
    todayEntries.removeAt(index);
    _save((_) async {
      final rowId = _rowIds.remove(entry.id);
      if (rowId != null) await _logs.deleteLog(rowId);
    });
    if (todayTotalMl < effectiveGoalMl) {
      todayGoalReachedAt = null;
    }
    _resetCelebrationIfBelowGoal();
    showToast(
      'Removed ${formatVolume(entry.ml)}',
      onUndo: () {
        todayEntries.insert(index.clamp(0, todayEntries.length), entry);
        _saveNewEntry(entry);
        if (todayTotalMl >= effectiveGoalMl) {
          todayGoalReachedAt ??= TimeOfDay.now();
        }
        notifyListeners();
      },
    );
    notifyListeners();
  }

  String? updateDrink(DrinkEntry entry, int newMl, DateTime newTimestamp) {
    final error = validateIntakeMl(newMl);
    if (error != null) {
      showToast(error);
      return error;
    }
    final wasBelowGoal = todayTotalMl < effectiveGoalMl;
    entry.ml = newMl;
    entry.timestamp = newTimestamp;
    _save((userId) async {
      final rowId = _rowIds[entry.id];
      if (rowId != null) {
        await _logs.updateLog(_toLog(userId, entry, id: rowId));
      }
    });
    todayEntries.sort((a, b) => b.timestamp.compareTo(a.timestamp));

    if (todayTotalMl >= effectiveGoalMl) {
      if (wasBelowGoal) todayGoalReachedAt ??= TimeOfDay.now();
    } else {
      todayGoalReachedAt = null;
    }
    _resetCelebrationIfBelowGoal();
    showToast('Updated entry to ${formatVolume(newMl)}');
    notifyListeners();
    return null;
  }

  void unlockPlus() {
    isPlusUnlocked = true;
    showToast('HydroTrack+ unlocked!');
    notifyListeners();
  }

  void setSmartGoal({
    required bool exercise,
    required int minutes,
    required bool hotWeather,
  }) {
    exerciseEnabled = exercise;
    exerciseMinutes = minutes.clamp(10, 300);
    hotWeatherEnabled = hotWeather;
    _syncDelivery();
    if (todayTotalMl < effectiveGoalMl) {
      todayGoalReachedAt = null;
    }
    showToast('Smart Goal updated (${formatVolume(effectiveGoalMl)})');
    notifyListeners();
  }

  void markCelebrationShown() {
    celebrationShownToday = true;
  }

  void _resetCelebrationIfBelowGoal() {
    if (todayTotalDisplayUnits < effectiveGoalDisplayUnits) {
      celebrationShownToday = false;
    }
  }

  // --- Reminders Actions & Helpers ---
  Future<void> setNotificationPermission(bool granted) {
    notificationPermissionGranted = granted;
    notifyListeners();
    return _syncDelivery();
  }

  Future<void> refreshReminderDelivery() =>
      _syncDelivery(checkPermission: true);

  // Device operations run in order, including cancellation during account
  // switches. A failed alarm registration must not undo a successful DB edit.
  Future<void> _syncDelivery({bool checkPermission = false}) {
    final service = _notifications;
    if (service == null) return Future.value();
    final schedule = _schedule;
    return _deliveryQueue = _deliveryQueue.then((_) async {
      try {
        if (schedule == null) {
          await service.cancel();
          return;
        }
        if (_schedule != schedule) return;
        if (checkPermission) {
          final granted = await service.permissionGranted();
          if (_schedule != schedule) return;
          notificationPermissionGranted = granted;
        }
        if (notificationPermissionGranted) {
          await service.schedule(
            schedule.userId,
            schedule.deliveryMinutes,
            _goalBonusMl,
          );
        } else {
          await service.cancel();
        }
        if (_schedule != schedule) return;
        reminderDeliveryError = null;
      } catch (e) {
        debugPrint('Reminder registration failed: $e');
        if (schedule == null || _schedule != schedule) return;
        reminderDeliveryError = 'Could not sync reminders with Android.';
      }
      notifyListeners();
    });
  }

  // Reconcile background actions without replacing in-memory DrinkEntry
  // objects still used by an editor, pending write or undo callback.
  Future<void> refreshNotificationChanges() {
    final userId = _userId;
    final schedule = _schedule;
    final initialGoal = baseGoalMl;
    if (userId == null) return Future.value();
    return _pending = _pending.then((_) async {
      try {
        final today = _dateKey(DateTime.now());
        final goal = await _goals.getByUserId(userId);
        final logs = await _logs.getLogsByUserAndDate(userId, today);
        if (_userId != userId || _schedule != schedule) return;
        if (_loadedDay != today) {
          _loadedDay = today;
          todayEntries.removeWhere(
            (entry) => _dateKey(entry.timestamp) != today,
          );
          todayGoalReachedAt = null;
          celebrationShownToday = false;
          exerciseEnabled = hotWeatherEnabled = false;
          clearToast();
        }
        final changedGoal =
            goal != null &&
            initialGoal == baseGoalMl &&
            goal.baseGoalMl != baseGoalMl;
        if (changedGoal) baseGoalMl = goal.baseGoalMl;
        final known = _rowIds.values.toSet();
        for (final log in logs) {
          if (log.source != 'notification' || known.contains(log.id)) continue;
          final id = 'db_${log.id}';
          _rowIds[id] = log.id!;
          todayEntries.add(
            DrinkEntry(
              id: id,
              ml: log.volumeMl,
              timestamp: DateTime.parse(log.loggedAt),
              source: log.source,
            ),
          );
        }
        todayEntries.sort((a, b) => b.timestamp.compareTo(a.timestamp));
        if (todayTotalMl >= effectiveGoalMl) {
          todayGoalReachedAt ??= TimeOfDay.now();
        } else {
          todayGoalReachedAt = null;
        }
        if (changedGoal) celebrationShownToday = displayCompletionRatio >= 1;
        notifyListeners();
      } catch (e) {
        if (_userId == userId && _schedule == schedule) {
          showToast('Could not refresh notification changes.');
        }
      }
    });
  }

  Future<void> retryLoadReminders() async {
    final userId = _userId;
    if (userId == null) {
      showToast('Sign in again to load your reminders.');
      return;
    }
    try {
      final schedule = await ReminderSchedule.load(userId);
      if (_userId != userId || remindersAvailable) return;
      _schedule = schedule;
      notifyListeners();
      await refreshReminderDelivery();
    } catch (e) {
      debugPrint('Could not load reminders: $e');
      if (_userId == userId) showToast('Could not load your reminders.');
    }
  }

  // Queue against the captured schedule so a sign-out can detach it immediately
  // while outstanding writes still finish before the next sign-in.
  Future<void> _changeReminder(
    Future<void> Function(ReminderSchedule) change, {
    String? message,
    VoidCallback? onUndo,
    String? rescheduledMessage,
  }) {
    final schedule = _schedule;
    if (schedule == null) {
      showToast('Reminders are unavailable. Please sign in again.');
      return Future.value();
    }
    return _pending = _pending.then((_) async {
      try {
        await change(schedule);
      } on ReminderScheduleException catch (e) {
        if (_schedule == schedule) {
          showToast(e.message);
          await _syncDelivery();
        }
        return;
      } catch (e) {
        debugPrint('Could not save reminder: $e');
        if (_schedule == schedule) {
          showToast('Could not save reminder. Try again.');
        }
        return;
      }
      if (_schedule != schedule) return;
      if (message == null) {
        notifyListeners();
      } else {
        showToast(message, onUndo: onUndo);
      }
      await _syncDelivery();
      if (rescheduledMessage != null &&
          _schedule == schedule &&
          notificationPermissionGranted &&
          reminderDeliveryError == null) {
        showToast(rescheduledMessage);
      }
    });
  }

  Future<void> setReminderMode(ReminderMode mode) =>
      _changeReminder((s) => s.updateSettings(mode: mode));

  Future<void> setIntervalHours(int hours) => _changeReminder(
    (s) => s.updateSettings(intervalHours: hours),
    message: 'Reminder interval set to every ${hours}h',
  );

  Future<void> toggleCustomReminder(int id, bool enabled) =>
      _changeReminder((s) => s.saveTime(id: id, enabled: enabled));

  Future<void> addCustomReminder(TimeOfDay time) =>
      _changeReminder((s) => s.saveTime(time: time), message: 'Added reminder');

  Future<void> updateCustomReminderTime(int id, TimeOfDay newTime) =>
      _changeReminder(
        (s) => s.saveTime(id: id, time: newTime),
        message: 'Updated reminder time',
      );

  Future<void> deleteCustomReminderWithUndo(CustomReminderTime item) {
    // Multiple taps before SQLite responds should produce a single Undo.
    return _pendingReminderDeletes.putIfAbsent(
      item.id,
      () => _deleteReminder(item.id).whenComplete(() {
        _pendingReminderDeletes.remove(item.id);
      }),
    );
  }

  Future<void> _deleteReminder(int id) {
    final schedule = _schedule;
    // A queued edit or toggle may finish before the delete.
    late CustomReminderTime removed;
    return _changeReminder(
      (s) async {
        removed = await s.remove(id);
      },
      message: 'Removed reminder',
      onUndo: () {
        if (_schedule != schedule) return;
        _changeReminder(
          (s) => s.saveTime(time: removed.time, enabled: removed.enabled),
          message: 'Restored reminder',
        );
      },
    );
  }

  Future<void> setActiveHours(TimeOfDay start, TimeOfDay end) =>
      _changeReminder(
        (s) => s.updateSettings(start: start, end: end),
        message: 'Active hours saved.',
        rescheduledMessage: 'Active hours saved. Reminders rescheduled',
      );

  Future<void> setReminderSwitches({
    bool? checkIn,
    bool? vibeOnly,
    bool? pauseGoal,
  }) => _changeReminder(
    (s) => s.updateSettings(
      checkIn: checkIn,
      vibeOnly: vibeOnly,
      pauseGoal: pauseGoal,
    ),
  );

  bool isActiveTime(TimeOfDay time) => _schedule?.isActive(time) ?? false;

  ({TimeOfDay? nextTime, String statusLabel}) get nextReminderSummary =>
      nextReminderAt(TimeOfDay.now());

  ({TimeOfDay? nextTime, String statusLabel}) nextReminderAt(TimeOfDay now) =>
      _schedule?.nextAt(now, reachedGoal: displayCompletionRatio >= 1) ??
      (nextTime: null, statusLabel: 'Reminders unavailable');

  // --- You Tab, Goal & Auth Actions ---
  void setBaseGoalMl(int newGoalMl) {
    baseGoalMl = newGoalMl.clamp(minGoalMl, maxGoalMl);
    final goalToSave = baseGoalMl;
    _save((userId) async {
      await _goals.updateBaseGoal(userId, goalToSave);
    });
    if (todayTotalMl < effectiveGoalMl) {
      todayGoalReachedAt = null;
    } else {
      todayGoalReachedAt ??= TimeOfDay.now();
    }
    showToast('Daily goal updated to ${formatVolume(effectiveGoalMl)}');
    notifyListeners();
  }

  void updateProfile({
    required String newDisplayName,
    required String newUsername,
  }) {
    final trimmedName = newDisplayName.trim();
    final trimmedUser = newUsername.trim().replaceAll('@', '');
    if (trimmedName.isNotEmpty) displayName = trimmedName;
    if (trimmedUser.isNotEmpty) username = trimmedUser.toLowerCase();
    final name = displayName;
    final handle = username;
    _save((userId) async {
      final old = await _users.getUserById(userId);
      if (old == null) return;
      await _users.updateUser(
        User(
          id: userId,
          username: handle,
          passwordHash: old.passwordHash,
          salt: old.salt,
          displayName: name,
          unit: old.unit,
          theme: old.theme,
          tier: old.tier,
          tierSig: old.tierSig,
          createdAt: old.createdAt,
        ),
      );
    });
    showToast('Profile updated');
    notifyListeners();
  }

  static String accountHandle(String input) => input.split('@').first.trim();

  Future<void> signIn({
    required String emailOrUsername,
    String? newDisplayName,
  }) async {
    final cleanHandle = accountHandle(emailOrUsername);
    if (cleanHandle.isEmpty || _signInAttempt != null) return;
    final attempt = Object();
    _signInAttempt = attempt;
    _userId = null;
    _schedule = null;
    reminderDeliveryError = null;
    notificationPermissionGranted = false;
    username = cleanHandle.toLowerCase();
    if (newDisplayName != null && newDisplayName.trim().isNotEmpty) {
      displayName = newDisplayName.trim();
    } else {
      displayName = cleanHandle[0].toUpperCase() + cleanHandle.substring(1);
    }
    var loaded = true;
    try {
      await _loadFromDatabase(attempt);
    } catch (e) {
      debugPrint('Database load failed: $e');
      loaded = false;
    }
    if (_signInAttempt != attempt) return;
    _signInAttempt = null;
    isAuthenticated = true;
    currentTabIndex = 0;
    showToast(
      loaded ? 'Welcome back, $displayName!' : 'Could not load your saved data',
    );
    await refreshReminderDelivery();
  }

  void _detachUser() {
    _signInAttempt = null;
    isAuthenticated = false;
    _userId = null;
    _schedule = null;
    reminderDeliveryError = null;
    notificationPermissionGranted = false;
  }

  void signOut() {
    _detachUser();
    _syncDelivery();
    clearToast();
  }

  @override
  void dispose() {
    _detachUser();
    super.dispose();
  }

  int get totalLifetimeDaysMet {
    final pastMet = history.where((d) => d.totalMl >= d.goalMl).length;
    final todayMet = todayTotalMl >= effectiveGoalMl ? 1 : 0;
    return pastMet + todayMet;
  }

  int get effectiveCurrentStreak =>
      todayTotalMl >= effectiveGoalMl ? currentStreak + 1 : currentStreak;
}
