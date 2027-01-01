import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../services/notification_service.dart';
import '../models/hydro_enums.dart';
import '../viewmodels/hydro_viewmodel.dart';
import '../widgets/wheel_time_picker.dart';

class RemindersTab extends StatefulWidget {
  const RemindersTab({super.key, this.notificationService});

  final NotificationService? notificationService;

  @override
  State<RemindersTab> createState() => _RemindersTabState();
}

class _RemindersTabState extends State<RemindersTab> {
  NotificationService get _notifications =>
      widget.notificationService ?? NotificationService.instance;

  bool _prompted = false;
  bool _requesting = false;
  String? _hoursError;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final vm = context.watch<HydroViewModel>();
    if (kIsWeb ||
        defaultTargetPlatform != TargetPlatform.android ||
        _prompted ||
        vm.currentTabIndex != 2 ||
        !vm.remindersAvailable) {
      return;
    }
    _prompted = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted &&
          vm.currentTabIndex == 2 &&
          !vm.notificationPermissionGranted) {
        _requestPermission(context);
      }
    });
  }

  Future<void> _openSettings() async {
    try {
      await _notifications.openSettings();
    } catch (_) {
      if (mounted) {
        context.read<HydroViewModel>().showToast(
          'Could not open Android settings.',
        );
      }
    }
  }

  void _saveHours(TimeOfDay start, TimeOfDay end) {
    setState(() {
      _hoursError = start == end
          ? 'Start and end time cannot be the same.'
          : null;
    });
    if (_hoursError == null) {
      context.read<HydroViewModel>().setActiveHours(start, end);
    }
  }

  Future<bool> _requestPermission(BuildContext context) async {
    if (_requesting) return false;
    _requesting = true;
    final state = context.read<HydroViewModel>();
    try {
      final granted = await _notifications.requestAndroidPermission();
      if (!context.mounted) return false;
      await state.setNotificationPermission(granted);
      if (!context.mounted) return false;
      if (!granted) state.showToast('Permission denied in system settings');
      return granted;
    } catch (e) {
      debugPrint('Notification permission failed: $e');
      if (context.mounted) {
        state.showToast('Could not check notification permission.');
      }
      return false;
    } finally {
      _requesting = false;
    }
  }

  Future<void> _sendTest(BuildContext context, {required bool checkIn}) async {
    if (!await _requestPermission(context) || !context.mounted) return;
    final state = context.read<HydroViewModel>();
    try {
      await _notifications.showHydrationNotification(
        title: checkIn ? 'Daily check-in' : 'Doing okay. Keep it flowing!',
        body: checkIn
            ? "Today's goal is ${state.formatVolume(state.effectiveGoalMl)}. Reply with a goal in ${state.unit.name}."
            : '${state.formatDisplayUnits(state.remainingTodayDisplayUnits)} to go today.',
        add250Label: '+${state.formatVolume(250)}',
        add500Label: '+${state.formatVolume(500)}',
        isCheckIn: checkIn,
        vibrationOnly: state.vibrationOnly,
      );
      if (context.mounted) {
        state.showToast(
          checkIn
              ? 'Sent Android check-in notification'
              : 'Sent Android reminder notification',
        );
      }
    } catch (e) {
      debugPrint('Test notification failed: $e');
      if (context.mounted) state.showToast('Could not send test notification.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<HydroViewModel>();
    if (!state.remindersAvailable) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.notifications_off_outlined, size: 36),
            const SizedBox(height: 12),
            const Text('Could not load your reminders.'),
            TextButton(
              onPressed: state.retryLoadReminders,
              child: const Text('Try again'),
            ),
          ],
        ),
      );
    }
    final isAndroid =
        !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
    final primary = Theme.of(context).colorScheme.primary;

    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
        children: [
          // Header + Test Check-in & Test Alert Buttons
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                'Reminders',
                style: Theme.of(context).textTheme.headlineSmall
                    ?.copyWith(fontWeight: FontWeight.w800),
              ),
              if (isAndroid)
                Wrap(
                  spacing: 6,
                  children: [
                    OutlinedButton(
                      onPressed: () => _sendTest(context, checkIn: true),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 8,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: const Text(
                        'Test check-in',
                        style: TextStyle(fontSize: 12),
                      ),
                    ),
                    FilledButton.tonal(
                      onPressed: () => _sendTest(context, checkIn: false),
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: const Text(
                        'Test alert',
                        style: TextStyle(fontSize: 12),
                      ),
                    ),
                  ],
                ),
            ],
          ),

          const SizedBox(height: 14),

          // Android Notification Permission Banner
          if (isAndroid && !state.notificationPermissionGranted)
            Container(
              margin: const EdgeInsets.only(bottom: 14),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFF59E0B).withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: const Color(0xFFF59E0B).withValues(alpha: 0.4),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Your schedule is saved. Allow Android notifications to receive reminders.',
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: [
                      FilledButton(
                        onPressed: () async {
                          if (await _requestPermission(context) &&
                              context.mounted) {
                            state.showToast('Notifications enabled');
                          }
                        },
                        style: FilledButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        child: const Text('Allow'),
                      ),
                      TextButton(
                        onPressed: _openSettings,
                        child: const Text('Open Settings'),
                      ),
                    ],
                  ),
                ],
              ),
            ),

          if (state.reminderDeliveryError case final error?)
            ListTile(
              title: Text(error),
              trailing: TextButton(
                onPressed: state.refreshReminderDelivery,
                child: const Text('Retry'),
              ),
            ),

          // Next Reminder Hero Card
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Theme.of(context).cardColor,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Theme.of(context).dividerColor),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(11),
                  decoration: BoxDecoration(
                    color: primary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(Icons.schedule_rounded, color: primary, size: 24),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Next reminder',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: Theme.of(context).colorScheme.onSurface
                              .withValues(alpha: 0.6),
                        ),
                      ),
                      const SizedBox(height: 2),
                      const _NextReminderText(),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 18),

          // Schedule Mode Selector
          const Text(
            'Schedule mode',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _ModeCard(
                  title: 'Every few hours',
                  subtitle: 'Steady interval',
                  icon: Icons.autorenew_rounded,
                  selected: state.reminderMode == ReminderMode.interval,
                  onTap: () => state.setReminderMode(ReminderMode.interval),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _ModeCard(
                  title: 'Set times',
                  subtitle: 'Exact daily list',
                  icon: Icons.alarm_rounded,
                  selected: state.reminderMode == ReminderMode.customTimes,
                  onTap: () => state.setReminderMode(ReminderMode.customTimes),
                ),
              ),
            ],
          ),

          const SizedBox(height: 16),

          // Mode-Specific Panel
          if (state.reminderMode == ReminderMode.interval)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Theme.of(context).cardColor,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: Theme.of(context).dividerColor),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Remind me every',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    children: [1, 2, 3, 4].map((hrs) {
                      final selected = state.intervalHours == hrs;
                      return ChoiceChip(
                        label: Text('$hrs hr'),
                        selected: selected,
                        onSelected: (_) => state.setIntervalHours(hrs),
                      );
                    }).toList(),
                  ),
                ],
              ),
            )
          else
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Theme.of(context).cardColor,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: Theme.of(context).dividerColor),
              ),
              child: Column(
                children: [
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    children: [
                      const Text(
                        'Custom reminder times',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      TextButton.icon(
                        onPressed: () async {
                          final picked = await showWheelTimePicker(
                            context,
                            initialTime: const TimeOfDay(hour: 14, minute: 0),
                            title: 'New reminder',
                          );
                          if (context.mounted && picked != null) {
                            state.addCustomReminder(picked);
                          }
                        },
                        icon: const Icon(Icons.add_rounded, size: 18),
                        label: const Text('Add time'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  if (state.customTimes.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 16),
                      child: Text(
                        'No times yet. Add a time for a daily reminder.',
                      ),
                    ),
                  ...state.customTimes.map((item) {
                    return Padding(
                      key: ValueKey(item.id),
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        children: [
                          Expanded(
                            child: TextButton.icon(
                              style: TextButton.styleFrom(
                                alignment: Alignment.centerLeft,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 4,
                                ),
                              ),
                              onPressed: () async {
                                final updated = await showWheelTimePicker(
                                  context,
                                  initialTime: item.time,
                                  title: 'Edit reminder',
                                );
                                if (context.mounted && updated != null) {
                                  state.updateCustomReminderTime(
                                    item.id,
                                    updated,
                                  );
                                }
                              },
                              icon: const Icon(
                                Icons.edit_outlined,
                                size: 18,
                                semanticLabel: 'Edit reminder',
                              ),
                              label: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    item.time.format(context),
                                    style: const TextStyle(
                                      fontSize: 17,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  if (!state.isActiveTime(item.time))
                                    const Text('Skipped: in quiet hours'),
                                ],
                              ),
                            ),
                          ),
                          Switch(
                            value: item.enabled,
                            onChanged: (v) =>
                                state.toggleCustomReminder(item.id, v),
                          ),
                          IconButton(
                            onPressed: () =>
                                state.deleteCustomReminderWithUndo(item),
                            icon: const Icon(
                              Icons.delete_outline_rounded,
                              size: 20,
                            ),
                            tooltip: 'Delete time',
                          ),
                        ],
                      ),
                    );
                  }),
                ],
              ),
            ),

          const SizedBox(height: 18),

          // Active Hours (Quiet Hours Window)
          const Text(
            'Active hours',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Theme.of(context).cardColor,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Theme.of(context).dividerColor),
            ),
            child: Row(
              children: [
                Expanded(
                  child: _TimeBox(
                    label: 'Start',
                    value: state.activeStart.format(context),
                    onTap: () async {
                      final picked = await showWheelTimePicker(
                        context,
                        initialTime: state.activeStart,
                        title: 'Active start',
                      );
                      if (context.mounted && picked != null) {
                        _saveHours(picked, state.activeEnd);
                      }
                    },
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 10),
                  child: Icon(Icons.arrow_forward_rounded, size: 18),
                ),
                Expanded(
                  child: _TimeBox(
                    label: 'End (Quiet after)',
                    value: state.activeEnd.format(context),
                    onTap: () async {
                      final picked = await showWheelTimePicker(
                        context,
                        initialTime: state.activeEnd,
                        title: 'Quiet hours start',
                      );
                      if (context.mounted && picked != null) {
                        _saveHours(state.activeStart, picked);
                      }
                    },
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 18),

          if (_hoursError case final error?)
            Text(
              error,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          Text(
            'Quiet hours · ${state.activeEnd.format(context)} – ${state.activeStart.format(context)}',
          ),
          const SizedBox(height: 14),

          // Alert Behavior Switches
          const Text(
            'Alert preferences',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 10),
          Material(
            color: Theme.of(context).cardColor,
            clipBehavior: Clip.antiAlias,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
              side: BorderSide(color: Theme.of(context).dividerColor),
            ),
            child: Column(
              children: [
                SwitchListTile(
                  title: const Text(
                    'Daily check-in',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    'Set your goal at ${state.activeStart.format(context)}',
                  ),
                  value: state.dailyCheckIn,
                  onChanged: (v) => state.setReminderSwitches(checkIn: v),
                ),
                const Divider(height: 1),
                SwitchListTile(
                  title: const Text(
                    'Vibration only',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: const Text('Silent haptic alert without sound'),
                  value: state.vibrationOnly,
                  onChanged: (v) => state.setReminderSwitches(vibeOnly: v),
                ),
                const Divider(height: 1),
                SwitchListTile(
                  title: const Text(
                    'Pause at goal',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: const Text('Stop reminders once 100% is reached'),
                  value: state.pauseAtGoal,
                  onChanged: (v) => state.setReminderSwitches(pauseGoal: v),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _NextReminderText extends StatefulWidget {
  const _NextReminderText();

  @override
  State<_NextReminderText> createState() => _NextReminderTextState();
}

class _NextReminderTextState extends State<_NextReminderText> {
  Timer? _timer;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // AppShell keeps inactive tabs mounted in an IndexedStack.
    _timer?.cancel();
    if (context.watch<HydroViewModel>().currentTabIndex == 2) {
      _scheduleTick();
    }
  }

  void _scheduleTick() {
    final delay = Duration(seconds: 60 - DateTime.now().second);
    _timer = Timer(delay, () {
      setState(() {});
      _scheduleTick();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<HydroViewModel>();
    if (!kIsWeb &&
        defaultTargetPlatform == TargetPlatform.android &&
        (!vm.notificationPermissionGranted ||
            vm.reminderDeliveryError != null)) {
      return const Text(
        'Paused',
        style: TextStyle(fontWeight: FontWeight.w800),
      );
    }
    final summary = vm.nextReminderSummary;
    return Text(
      summary.nextTime != null
          ? '${summary.nextTime!.format(context)} (${summary.statusLabel})'
          : summary.statusLabel,
      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
    );
  }
}

class _ModeCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  const _ModeCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: selected
              ? primary.withValues(alpha: 0.1)
              : Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: selected ? primary : Theme.of(context).dividerColor,
            width: selected ? 1.8 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: selected ? primary : null, size: 22),
            const SizedBox(height: 8),
            Text(
              title,
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 13.5,
                color: selected ? primary : null,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              style: TextStyle(
                fontSize: 11.5,
                color: Theme.of(context).colorScheme.onSurface
                    .withValues(alpha: 0.6),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TimeBox extends StatelessWidget {
  final String label;
  final String value;
  final VoidCallback onTap;

  const _TimeBox({
    required this.label,
    required this.value,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Theme.of(context).dividerColor),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                color: Theme.of(context).colorScheme.onSurface
                    .withValues(alpha: 0.6),
              ),
            ),
            const SizedBox(height: 3),
            Text(
              value,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
            ),
          ],
        ),
      ),
    );
  }
}
