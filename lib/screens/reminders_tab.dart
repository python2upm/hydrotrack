import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../services/notification_service.dart';
import '../models/hydro_enums.dart';
import '../viewmodels/hydro_viewmodel.dart';
import '../widgets/wheel_time_picker.dart';

class RemindersTab extends StatelessWidget {
  const RemindersTab({super.key});

  Future<void> _sendCheckIn(BuildContext context) async {
    final state = context.read<HydroViewModel>();
    final notifications = NotificationService.instance;
    try {
      final granted = await notifications.requestAndroidPermission();
      if (!context.mounted) return;
      state.setNotificationPermission(granted);
      if (!granted) {
        state.showToast('Enable Android notifications to receive a check-in.');
        return;
      }
      await notifications.showHydrationNotification(
        title: 'Daily check-in',
        body:
            "Today's goal is ${state.formatGoal(state.effectiveGoalMl)}. Reply with a new goal in ${state.unit.name}.",
        add250Label: '+${state.formatVolume(250)}',
        add500Label: '+${state.formatVolume(500)}',
        isCheckIn: true,
        vibrationOnly: state.vibrationOnly,
      );
      if (context.mounted) {
        state.showToast('Sent Android check-in notification');
      }
    } catch (e) {
      if (context.mounted) {
        state.showToast('Could not send check-in. Try again.');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<HydroViewModel>();
    final primary = Theme.of(context).colorScheme.primary;
    final summary = state.nextReminderSummary;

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
              Wrap(
                spacing: 6,
                children: [
                  OutlinedButton(
                    onPressed: () => _sendCheckIn(context),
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
                    onPressed: () async {
                      final granted = await NotificationService.instance
                          .requestAndroidPermission();
                      state.setNotificationPermission(granted);
                      await NotificationService.instance.showHydrationNotification(
                        title: 'Doing okay. Keep it flowing!',
                        body:
                            '${state.formatDisplayUnits(state.remainingTodayDisplayUnits)} to go today.',
                        add250Label: '+${state.formatVolume(250)}',
                        add500Label: '+${state.formatVolume(500)}',
                        isCheckIn: false,
                        vibrationOnly: state.vibrationOnly,
                      );
                      state.showToast('Sent Android reminder notification');
                    },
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
          if (!state.notificationPermissionGranted)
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
              child: Row(
                children: [
                  const Icon(
                    Icons.notifications_active_outlined,
                    color: Color(0xFFD97706),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Text(
                      'Enable Android notifications so HydroTrack can nudge you on time.',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: () async {
                      final ok = await NotificationService.instance
                          .requestAndroidPermission();
                      state.setNotificationPermission(ok);
                      state.showToast(
                        ok
                            ? 'Notifications enabled'
                            : 'Permission denied in system settings',
                      );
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
                ],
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
                      Text(
                        summary.nextTime != null
                            ? '${summary.nextTime!.format(context)} (${summary.statusLabel})'
                            : summary.statusLabel,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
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
                  Row(
                    children: [1, 2, 3, 4].map((hrs) {
                      final selected = state.intervalHours == hrs;
                      return Expanded(
                        child: Padding(
                          padding: EdgeInsets.only(right: hrs == 4 ? 0 : 8),
                          child: ChoiceChip(
                            label: Center(child: Text('$hrs hr')),
                            selected: selected,
                            onSelected: (_) => state.setIntervalHours(hrs),
                          ),
                        ),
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
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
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
                          if (picked != null) {
                            state.addCustomReminder(picked);
                          }
                        },
                        icon: const Icon(Icons.add_rounded, size: 18),
                        label: const Text('Add time'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  ...state.customTimes.map((item) {
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        children: [
                          InkWell(
                            onTap: () async {
                              final updated = await showWheelTimePicker(
                                context,
                                initialTime: item.time,
                                title: 'Edit reminder',
                              );
                              if (updated != null) {
                                state.updateCustomReminderTime(
                                  item.id,
                                  updated,
                                );
                              }
                            },
                            borderRadius: BorderRadius.circular(10),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 4,
                              ),
                              child: Text(
                                item.time.format(context),
                                style: const TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ),
                          const Spacer(),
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
                      if (picked != null) {
                        state.setActiveHours(picked, state.activeEnd);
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
                      if (picked != null) {
                        state.setActiveHours(state.activeStart, picked);
                      }
                    },
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 18),

          // Alert Behavior Switches
          const Text(
            'Alert preferences',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 10),
          Container(
            decoration: BoxDecoration(
              color: Theme.of(context).cardColor,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Theme.of(context).dividerColor),
            ),
            child: Column(
              children: [
                SwitchListTile(
                  title: const Text(
                    'Daily check-in',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: const Text('Morning hydration kickoff nudge'),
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
