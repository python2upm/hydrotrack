import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../data/repositories/repositories.dart';
import '../models/custom_reminder_time.dart';
import '../models/day_history.dart';
import '../models/drink_entry.dart';
import '../models/goal_settings.dart';
import '../models/hydro_enums.dart';
import '../models/intake_log.dart';
import '../models/user.dart';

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
  bool isSigningIn = false;
  String? signInError;
  int _session = 0;
  String displayName = 'Shawn';
  String username = 'shawnhee';

  // Preferences
  WaterUnit unit = WaterUnit.ml;
  AppThemeSetting themeSetting = AppThemeSetting.auto;

  // Goals & Smart Goal (HydroTrack+)
  int _baseGoalMl = GoalSettings.defaultMl;
  int get baseGoalMl => _baseGoalMl;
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

  HydroViewModel({GoalSettingsRepository? goals})
    : _goals = goals ?? GoalSettingsRepository() {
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
  bool notificationPermissionGranted = false;
  ReminderMode reminderMode = ReminderMode.interval;
  int intervalHours = 2;
  final List<CustomReminderTime> customTimes = [
    CustomReminderTime(id: 'r1', time: const TimeOfDay(hour: 9, minute: 0)),
    CustomReminderTime(id: 'r2', time: const TimeOfDay(hour: 12, minute: 30)),
    CustomReminderTime(id: 'r3', time: const TimeOfDay(hour: 16, minute: 0)),
    CustomReminderTime(id: 'r4', time: const TimeOfDay(hour: 19, minute: 30)),
  ];
  TimeOfDay activeStart = const TimeOfDay(hour: 8, minute: 0);
  TimeOfDay activeEnd = const TimeOfDay(hour: 22, minute: 0);
  bool dailyCheckIn = true;
  bool vibrationOnly = false;
  bool pauseAtGoal = true;

  // Toast / Undo state
  String? toastMessage;
  VoidCallback? toastUndoCallback;
  int toastRevision = 0;

  // --- Database ---
  final _users = UserRepository();
  final GoalSettingsRepository _goals;
  final _logs = IntakeLogRepository();
  int? _userId;
  int? get userId => _userId;
  final Map<String, int> _rowIds = {}; // DrinkEntry.id -> intake_logs.id
  Future<void> _pending = Future.value();

  // Runs database writes one at a time, in the order they were made.
  Future<bool> _save(
    Future<void> Function(int userId) write, {
    bool showError = true,
  }) async {
    final userId = _userId;
    if (userId == null) return false;
    final session = _session;
    var saved = true;
    _pending = _pending.then((_) => write(userId)).catchError((Object e) {
      saved = false;
      debugPrint('Database write failed: $e');
      if (showError && session == _session) {
        showToast('Could not save your change');
      }
    });
    await _pending;
    return saved && session == _session;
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
    source: 'custom',
  );

  void _saveNewEntry(DrinkEntry e) => _save((userId) async {
    _rowIds[e.id] = await _logs.insertLog(_toLog(userId, e));
  });

  Future<void> _loadFromDatabase(int session) async {
    await _pending;
    if (session != _session) return;
    _rowIds.clear();

    var user = await _users.getUserByUsername(username);
    if (session != _session) return;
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
    final goal = await _goals.loadOrCreate(userId);

    final logs = await _logs.getLogsByUserAndDate(
      userId,
      _dateKey(DateTime.now()),
    );
    if (session != _session) return;
    displayName = user.displayName ?? displayName;
    unit = WaterUnit.values.byName(user.unit);
    isPlusUnlocked = user.tier == 'plus';
    _baseGoalMl = goal.baseGoalMl;
    var total = 0;
    for (final log in logs) {
      final at = DateTime.parse(log.loggedAt);
      final entry = DrinkEntry(
        id: 'db_${log.id}',
        ml: log.volumeMl,
        timestamp: at,
      );
      _rowIds[entry.id] = log.id!;
      todayEntries.insert(0, entry); // newest first
      total += log.volumeMl;
      if (total >= effectiveGoalMl) {
        todayGoalReachedAt ??= TimeOfDay.fromDateTime(at);
      }
    }
    celebrationShownToday = todayTotalDisplayUnits >= effectiveGoalDisplayUnits;
    _userId = userId;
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

  int get effectiveGoalMl {
    int bonus = 0;
    if (isPlusUnlocked) {
      if (exerciseEnabled) bonus += ((exerciseMinutes / 30) * 350).round();
      if (hotWeatherEnabled) bonus += 500;
    }
    return (baseGoalMl + bonus).clamp(minGoalMl, maxGoalMl);
  }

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

  int fromMlForInput(int ml) {
    if (unit == WaterUnit.ml) return ml;
    return (ml / mlPerOz).round();
  }

  String goalInputText(int ml) => unit.goalInputText(ml);

  String formatGoal(int ml) => unit.formatGoal(ml);

  ({int? ml, String? error}) parseGoalInput(String text) =>
      unit.parseGoalInput(text);

  // Shared intake validation (QA-01)
  String? validateIntakeMl(int ml) {
    if (ml < 10 || ml > 5000) {
      return unit == WaterUnit.ml
          ? 'Enter between 10 and 5,000 ml'
          : 'Enter between 1 and 169 oz';
    }
    return null;
  }

  ({int? ml, String? error}) parseIntakeInput(String text) {
    final t = text.trim();
    if (t.isEmpty) return (ml: null, error: 'Enter an amount');
    if (!RegExp(r'^\d+(\.\d+)?$').hasMatch(t)) {
      return (ml: null, error: 'Enter a valid number');
    }
    final ml = toMl(double.parse(t));
    final error = validateIntakeMl(ml);
    return (ml: error == null ? ml : null, error: error);
  }

  // Actions
  void setTab(int index) {
    currentTabIndex = index;
    notifyListeners();
  }

  Future<void> setUnit(WaterUnit newUnit) async {
    if (unit == newUnit) return;
    if (_userId != null) {
      final saved = await _save((userId) async {
        if (await _users.updateUnit(userId, newUnit) != 1) {
          throw StateError('Unit was not updated');
        }
      });
      if (!saved) return;
    }
    unit = newUnit;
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

  String? addDrink(int ml, {DateTime? at}) {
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
  void setNotificationPermission(bool granted) {
    notificationPermissionGranted = granted;
    notifyListeners();
  }

  void setReminderMode(ReminderMode mode) {
    reminderMode = mode;
    notifyListeners();
  }

  void setIntervalHours(int hours) {
    intervalHours = hours.clamp(1, 6);
    showToast('Reminder interval set to every ${intervalHours}h');
    notifyListeners();
  }

  void toggleCustomReminder(String id, bool enabled) {
    final idx = customTimes.indexWhere((r) => r.id == id);
    if (idx != -1) {
      customTimes[idx].enabled = enabled;
      notifyListeners();
    }
  }

  void addCustomReminder(TimeOfDay time) {
    customTimes.add(
      CustomReminderTime(
        id: 'r_${DateTime.now().microsecondsSinceEpoch}',
        time: time,
        enabled: true,
      ),
    );
    customTimes.sort(
      (a, b) =>
          (a.time.hour * 60 + a.time.minute) -
          (b.time.hour * 60 + b.time.minute),
    );
    showToast('Added reminder');
    notifyListeners();
  }

  void updateCustomReminderTime(String id, TimeOfDay newTime) {
    final idx = customTimes.indexWhere((r) => r.id == id);
    if (idx != -1) {
      customTimes[idx].time = newTime;
      customTimes.sort(
        (a, b) =>
            (a.time.hour * 60 + a.time.minute) -
            (b.time.hour * 60 + b.time.minute),
      );
      showToast('Updated reminder time');
      notifyListeners();
    }
  }

  void deleteCustomReminderWithUndo(CustomReminderTime item) {
    final idx = customTimes.indexOf(item);
    if (idx == -1) return;
    customTimes.removeAt(idx);
    showToast(
      'Removed reminder',
      onUndo: () {
        customTimes.insert(idx.clamp(0, customTimes.length), item);
        notifyListeners();
      },
    );
    notifyListeners();
  }

  void setActiveHours(TimeOfDay start, TimeOfDay end) {
    activeStart = start;
    activeEnd = end;
    showToast('Active hours updated');
    notifyListeners();
  }

  void setReminderSwitches({bool? checkIn, bool? vibeOnly, bool? pauseGoal}) {
    if (checkIn != null) dailyCheckIn = checkIn;
    if (vibeOnly != null) vibrationOnly = vibeOnly;
    if (pauseGoal != null) pauseAtGoal = pauseGoal;
    notifyListeners();
  }

  ({TimeOfDay? nextTime, String statusLabel}) get nextReminderSummary {
    if (pauseAtGoal && todayTotalMl >= effectiveGoalMl) {
      return (nextTime: null, statusLabel: 'Paused · Daily goal reached');
    }

    final now = TimeOfDay.now();
    final nowMins = now.hour * 60 + now.minute;
    final startMins = activeStart.hour * 60 + activeStart.minute;
    final endMins = activeEnd.hour * 60 + activeEnd.minute;

    int? nextMins;

    if (reminderMode == ReminderMode.interval) {
      final step = intervalHours * 60;
      final candidate = nowMins + step;

      if (endMins >= startMins) {
        // Standard daytime active window (e.g. 08:00 – 22:00)
        if (candidate < startMins) {
          nextMins = startMins;
        } else if (candidate <= endMins) {
          nextMins = candidate;
        } else {
          // Past today's end window -> schedule at tomorrow's start
          nextMins = startMins + 24 * 60;
        }
      } else {
        // Overnight active window (e.g. 20:00 – 06:00)
        final isInsideOvernight = nowMins >= startMins || nowMins <= endMins;
        if (!isInsideOvernight && candidate < startMins) {
          nextMins = startMins;
        } else {
          nextMins = candidate;
        }
      }
    } else {
      final activeList = customTimes.where((c) => c.enabled).toList()
        ..sort(
          (a, b) =>
              (a.time.hour * 60 + a.time.minute) -
              (b.time.hour * 60 + b.time.minute),
        );
      if (activeList.isEmpty) {
        return (nextTime: null, statusLabel: 'No active custom times');
      }
      for (final item in activeList) {
        final m = item.time.hour * 60 + item.time.minute;
        if (m > nowMins) {
          nextMins = m;
          break;
        }
      }
      nextMins ??=
          (activeList.first.time.hour * 60 + activeList.first.time.minute) +
          24 * 60;
    }

    final diff = nextMins - nowMins;
    final hrs = diff ~/ 60;
    final mins = diff % 60;
    final normMins = nextMins % (24 * 60);
    final nextTod = TimeOfDay(hour: normMins ~/ 60, minute: normMins % 60);
    final inText = hrs > 0 ? 'in ${hrs}h ${mins}m' : 'in ${mins}m';
    return (nextTime: nextTod, statusLabel: inText);
  }

  // --- You Tab, Goal & Auth Actions ---
  Future<String?> setBaseGoalMl(
    int newGoalMl, {
    WaterUnit? selectedUnit,
  }) async {
    if (newGoalMl < minGoalMl || newGoalMl > maxGoalMl) {
      return 'Enter ${(selectedUnit ?? unit).goalRange}.';
    }
    final session = _session;
    final saved = await _save((userId) async {
      final count = await _goals.updateBaseGoal(
        userId,
        newGoalMl,
        unit: selectedUnit,
      );
      if (count != 1) throw StateError('Goal was not updated');
    }, showError: false);
    if (!isAuthenticated || session != _session) {
      return 'Sign in again to change your goal.';
    }
    if (!saved) return 'Could not save your goal. Try again.';

    if (selectedUnit != null) unit = selectedUnit;
    _applyGoal(newGoalMl);
    showToast('Daily goal updated to ${formatGoal(effectiveGoalMl)}');
    return null;
  }

  // A check-in can update SQLite in a separate Android isolate. Queue the
  // refresh with local saves so an older read cannot overwrite a newer edit.
  Future<void> refreshGoal() async {
    final session = _session;
    final userId = _userId;
    if (userId == null) return;
    return _pending = _pending.then((_) async {
      if (session != _session) return;
      try {
        final goal = await _goals.loadOrCreate(userId);
        if (session != _session || goal.baseGoalMl == baseGoalMl) return;
        _applyGoal(goal.baseGoalMl);
        notifyListeners();
      } catch (e) {
        if (session == _session) showToast('Could not refresh your goal.');
      }
    });
  }

  void _applyGoal(int newGoalMl) {
    _baseGoalMl = newGoalMl;
    if (todayTotalMl < effectiveGoalMl) {
      todayGoalReachedAt = null;
    } else {
      todayGoalReachedAt ??= TimeOfDay.now();
    }
    // Changing the target alone must not trigger a logging celebration.
    celebrationShownToday = todayTotalDisplayUnits >= effectiveGoalDisplayUnits;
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
    if (cleanHandle.isEmpty || isSigningIn) return;
    _detachUser();
    final session = _session;
    isSigningIn = true;
    username = cleanHandle.toLowerCase();
    displayName = newDisplayName?.trim().isNotEmpty == true
        ? newDisplayName!.trim()
        : cleanHandle[0].toUpperCase() + cleanHandle.substring(1);
    notifyListeners();

    try {
      await _loadFromDatabase(session);
    } catch (e) {
      if (session != _session) return;
      debugPrint('Database load failed: $e');
      _detachUser();
      signInError = 'Could not load your saved data. Please try again.';
      notifyListeners();
      return;
    }
    if (session != _session) return;
    isSigningIn = false;
    isAuthenticated = true;
    currentTabIndex = 0;
    showToast('Welcome back, $displayName!');
  }

  // Invalidate outstanding reads and UI callbacks. Writes already queued
  // retain their original user ID and finish before the next load.
  void _detachUser() {
    _session++;
    _userId = null;
    isAuthenticated = false;
    isSigningIn = false;
    signInError = null;
    _baseGoalMl = GoalSettings.defaultMl;
    unit = WaterUnit.ml;
    todayEntries.clear();
    todayGoalReachedAt = null;
    celebrationShownToday = false;
    isPlusUnlocked = false;
    exerciseEnabled = false;
    exerciseMinutes = 30;
    hotWeatherEnabled = false;
    toastMessage = null;
    toastUndoCallback = null;
  }

  void signOut() {
    _detachUser();
    notifyListeners();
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
