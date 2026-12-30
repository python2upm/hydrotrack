import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../viewmodels/hydro_viewmodel.dart';
import '../widgets/add_water_sheet.dart';
import '../widgets/daily_progress_hero.dart';
import '../widgets/plus_modal.dart';
import '../widgets/quick_add_pill.dart';
import '../widgets/today_sheets.dart';

class TodayTab extends StatefulWidget {
  const TodayTab({super.key});

  @override
  State<TodayTab> createState() => _TodayTabState();
}

class _TodayTabState extends State<TodayTab> {
  String _formatHeaderDate(DateTime dt) {
    const weekdays = [
      'Monday',
      'Tuesday',
      'Wednesday',
      'Thursday',
      'Friday',
      'Saturday',
      'Sunday',
    ];
    const months = [
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December',
    ];
    return '${weekdays[dt.weekday - 1]} ${dt.day} ${months[dt.month - 1]}';
  }

  String _formatTime(DateTime dt) {
    final hour12 = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
    final min = dt.minute.toString().padLeft(2, '0');
    final period = dt.hour >= 12 ? 'PM' : 'AM';
    return '$hour12:$min $period';
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<HydroViewModel>();
    final primary = Theme.of(context).colorScheme.primary;
    final onSurface = Theme.of(context).colorScheme.onSurface;

    final goalMl = vm.effectiveGoalMl;
    final remainingMl = vm.remainingTodayMl;

    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _formatHeaderDate(DateTime.now()),
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: onSurface.withValues(alpha: 0.6),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Today',
                      style: Theme.of(context).textTheme.headlineMedium
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: primary.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: primary.withValues(alpha: 0.3)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.local_fire_department_outlined,
                      size: 15,
                      color: primary,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      '${vm.effectiveCurrentStreak}-day streak · best ${vm.longestStreak}',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: primary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          const DailyProgressHero(),
          Row(
            children: [
              Expanded(
                child: QuickAddPill(
                  label: '+${vm.formatVolume(100)}',
                  onTap: () => vm.addDrink(100, source: 'quick'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: QuickAddPill(
                  label: '+${vm.formatVolume(250)}',
                  onTap: () => vm.addDrink(250, source: 'quick'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: QuickAddPill(
                  label: '+${vm.formatVolume(500)}',
                  onTap: () => vm.addDrink(500, source: 'quick'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: QuickAddPill(
                  label: 'Custom',
                  highlighted: true,
                  onTap: () => showAddWaterSheet(context),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Icon(
                Icons.local_fire_department_outlined,
                size: 16,
                color: onSurface.withValues(alpha: 0.6),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  remainingMl > 0
                      ? 'Streak at risk. Reach today\'s goal to make it ${vm.currentStreak + 1} days.'
                      : 'Streak extended! You\'re on a ${vm.effectiveCurrentStreak}-day roll.',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: onSurface.withValues(alpha: 0.65),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          InkWell(
            onTap: () => showPlusModal(context),
            borderRadius: BorderRadius.circular(18),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
              decoration: BoxDecoration(
                color: Theme.of(context).cardColor,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: Theme.of(context).dividerColor),
              ),
              child: Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: onSurface.withValues(alpha: 0.06),
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Icon(
                      vm.isPlusUnlocked
                          ? Icons.auto_awesome_rounded
                          : Icons.lock_outline_rounded,
                      size: 18,
                      color: vm.isPlusUnlocked
                          ? primary
                          : onSurface.withValues(alpha: 0.65),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Smart Goal',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          vm.isPlusUnlocked
                              ? 'Active · Target ${vm.formatVolume(goalMl)}'
                              : 'Adjust your target for exercise and heat',
                          style: TextStyle(
                            fontSize: 12,
                            color: onSurface.withValues(alpha: 0.6),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    vm.isPlusUnlocked ? 'Edit' : 'Try HydroTrack+',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: primary,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 18),
          Text(
            'Today\'s log',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: onSurface.withValues(alpha: 0.8),
            ),
          ),
          const SizedBox(height: 8),
          if (vm.todayEntries.isEmpty)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Theme.of(context).cardColor,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Theme.of(context).dividerColor),
              ),
              child: Text(
                'No drinks logged yet today. Hold the bottle or tap a quick-add button above.',
                style: TextStyle(
                  fontSize: 13,
                  color: onSurface.withValues(alpha: 0.6),
                ),
              ),
            )
          else
            ...vm.todayEntries.map((entry) {
              return Column(
                children: [
                  InkWell(
                    onTap: () => showEditDrinkSheet(context, entry),
                    borderRadius: BorderRadius.circular(12),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Row(
                        children: [
                          Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              color: primary.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(11),
                            ),
                            child: Icon(
                              Icons.water_drop_outlined,
                              color: primary,
                              size: 20,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  vm.formatVolume(entry.ml),
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  _formatTime(entry.timestamp),
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    color: onSurface.withValues(alpha: 0.55),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Icon(
                            Icons.chevron_right_rounded,
                            color: onSurface.withValues(alpha: 0.4),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Divider(height: 1, color: Theme.of(context).dividerColor),
                ],
              );
            }),
        ],
      ),
    );
  }
}
