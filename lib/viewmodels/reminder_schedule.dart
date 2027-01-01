import 'dart:collection';

import 'package:flutter/material.dart';

import '../data/repositories/database_validation.dart';
import '../data/repositories/repositories.dart';
import '../models/custom_reminder_time.dart';
import '../models/hydro_enums.dart';
import '../models/reminder.dart';
import '../models/reminder_settings.dart';

class ReminderScheduleException implements Exception {
  const ReminderScheduleException(this.message);
  final String message;
}

/// One user's schedule. Only publish changes after the database accepts them.
class ReminderSchedule {
  ReminderSchedule._(this._settings, this._times);

  static const _duplicate = ReminderScheduleException(
    'A reminder already exists at this time.',
  );
  final _reminders = ReminderRepository();
  ReminderSettings _settings;
  final List<CustomReminderTime> _times;

  ReminderMode get mode => _settings.mode == 'times'
      ? ReminderMode.customTimes
      : ReminderMode.interval;
  int get intervalHours => _settings.intervalHours;
  TimeOfDay get activeStart => _parse(_settings.activeStart);
  TimeOfDay get activeEnd => _parse(_settings.activeEnd);
  bool get dailyCheckIn => _settings.morningCheckin;
  bool get vibrationOnly => _settings.vibrationOnly;
  bool get pauseAtGoal => _settings.pauseAtGoal;
  late final times = UnmodifiableListView(_times);
  int get userId => _settings.userId;

  static int minuteOfDay(TimeOfDay time) => time.hour * 60 + time.minute;

  bool isActive(TimeOfDay time) {
    final start = minuteOfDay(activeStart);
    return (minuteOfDay(time) - start) % 1440 <
        (minuteOfDay(activeEnd) - start) % 1440;
  }

  // A check-in and a drink at the same minute share one device alarm.
  List<int> get deliveryMinutes {
    final slots = drinkMinutes;
    if (dailyCheckIn) slots.add(minuteOfDay(activeStart));
    return slots.toList()..sort();
  }

  Set<int> get drinkMinutes {
    final start = minuteOfDay(activeStart);
    final duration = (minuteOfDay(activeEnd) - start) % 1440;
    final slots = <int>{};
    if (mode == ReminderMode.interval) {
      for (var offset = 0; offset < duration; offset += intervalHours * 60) {
        slots.add((start + offset) % 1440);
      }
    } else {
      for (final item in times) {
        if (item.enabled && isActive(item.time)) {
          slots.add(minuteOfDay(item.time));
        }
      }
    }
    return slots;
  }

  ({TimeOfDay? nextTime, String statusLabel}) nextAt(
    TimeOfDay now, {
    required bool reachedGoal,
  }) {
    final slots = deliveryMinutes;
    if (slots.isEmpty) {
      return (nextTime: null, statusLabel: 'No active custom times');
    }
    final current = minuteOfDay(now);
    final paused = pauseAtGoal && reachedGoal;
    final next = paused
        ? slots.first + 1440
        : slots.firstWhere(
            (slot) => slot > current,
            orElse: () => slots.first + 1440,
          );
    final diff = next - current;
    final hours = diff ~/ 60;
    final minutes = diff % 60;
    return (
      nextTime: TimeOfDay(hour: next ~/ 60 % 24, minute: next % 60),
      statusLabel: paused
          ? 'Tomorrow · Daily goal reached'
          : hours > 0
          ? 'in ${hours}h ${minutes}m'
          : 'in ${minutes}m',
    );
  }

  static TimeOfDay _parse(String value) {
    validateTime(value);
    return TimeOfDay(
      hour: int.parse(value.substring(0, 2)),
      minute: int.parse(value.substring(3)),
    );
  }

  static String _format(TimeOfDay time) =>
      '${time.hour.toString().padLeft(2, '0')}:'
      '${time.minute.toString().padLeft(2, '0')}';

  static Future<ReminderSchedule> load(int userId) async {
    final settings = await ReminderSettingsRepository().getOrCreateForUser(
      userId,
    );
    validateTime(settings.activeStart);
    validateTime(settings.activeEnd);
    if (settings.activeStart == settings.activeEnd ||
        settings.intervalHours < 1 ||
        settings.intervalHours > 4) {
      throw const ReminderScheduleException('Invalid saved reminder settings.');
    }
    final rows = await ReminderRepository().getRemindersByUser(userId);
    return ReminderSchedule._(settings, [
      for (final row in rows)
        CustomReminderTime(
          id: row.id!,
          time: _parse(row.time),
          enabled: row.enabled,
        ),
    ]);
  }

  Future<void> updateSettings({
    ReminderMode? mode,
    int? intervalHours,
    TimeOfDay? start,
    TimeOfDay? end,
    bool? checkIn,
    bool? vibeOnly,
    bool? pauseGoal,
  }) async {
    final next = ReminderSettings(
      userId: _settings.userId,
      mode: (mode ?? this.mode) == ReminderMode.interval ? 'every' : 'times',
      intervalHours: intervalHours ?? this.intervalHours,
      activeStart: start == null ? _settings.activeStart : _format(start),
      activeEnd: end == null ? _settings.activeEnd : _format(end),
      morningCheckin: checkIn ?? dailyCheckIn,
      vibrationOnly: vibeOnly ?? vibrationOnly,
      pauseAtGoal: pauseGoal ?? pauseAtGoal,
    );
    if (next.intervalHours < 1 || next.intervalHours > 4) {
      throw const ReminderScheduleException(
        'Choose an interval from 1 to 4 hours.',
      );
    }
    if (next.activeStart == next.activeEnd) {
      throw const ReminderScheduleException(
        'Start and end times must be different.',
      );
    }
    final count = await ReminderSettingsRepository().updateReminderSettings(
      next,
      expected: _settings,
    );
    if (count != 1) await _handleConflict();
    _settings = next;
  }

  Reminder _savedRow(CustomReminderTime item) => Reminder(
    id: item.id,
    userId: _settings.userId,
    time: _format(item.time),
    enabled: item.enabled,
  );

  Future<Never> _handleConflict([ReminderScheduleException? error]) async {
    final latest = await load(_settings.userId);
    _settings = latest._settings;
    _times
      ..clear()
      ..addAll(latest._times);
    throw error ??
        const ReminderScheduleException(
          'Reminders changed. Review the latest schedule and try again.',
        );
  }

  Future<void> saveTime({int? id, TimeOfDay? time, bool? enabled}) async {
    final index = _times.indexWhere((item) => item.id == id);
    if (id != null && index == -1) throw StateError('Missing reminder');
    final old = index == -1 ? null : _times[index];
    final newTime = time ?? old?.time;
    if (newTime == null) {
      throw const ReminderScheduleException('Choose a reminder time.');
    }
    if (_times.any((item) => item.time == newTime && item.id != id)) {
      throw _duplicate;
    }
    final row = Reminder(
      id: id,
      userId: _settings.userId,
      time: _format(newTime),
      enabled: enabled ?? old?.enabled ?? true,
    );
    try {
      if (id == null) {
        id = await _reminders.insertReminder(row);
      } else {
        final count = await _reminders.updateReminder(
          row,
          expected: _savedRow(old!),
        );
        if (count != 1) await _handleConflict();
        _times.removeAt(index);
      }
    } catch (error) {
      if (!ReminderRepository.isDuplicateTime(error)) rethrow;
      await _handleConflict(_duplicate);
    }
    _times.add(CustomReminderTime(id: id, time: newTime, enabled: row.enabled));
    _times.sort((a, b) => a.time.compareTo(b.time));
  }

  Future<CustomReminderTime> remove(int id) async {
    final index = _times.indexWhere((item) => item.id == id);
    if (index == -1) throw StateError('Missing reminder');
    final count = await _reminders.deleteReminder(
      id,
      userId: _settings.userId,
      expected: _savedRow(_times[index]),
    );
    if (count != 1) await _handleConflict();
    return _times.removeAt(index);
  }
}
