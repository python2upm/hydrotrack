import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../theme/app_theme.dart';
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
        padding: AppLayout.screen,
        children: [
          Text(
            _formatHeaderDate(DateTime.now()),
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 4),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              Text('Today', style: Theme.of(context).textTheme.headlineSmall),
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
                    Flexible(
                      child: Text(
                        '${vm.effectiveCurrentStreak}-day streak · best ${vm.longestStreak}',
                        style: Theme.of(context).textTheme.labelMedium
                            ?.copyWith(color: primary),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          const DailyProgressHero(),
          LayoutBuilder(
            builder: (context, bounds) {
              final columns =
                  bounds.maxWidth >=
                      MediaQuery.textScalerOf(context).scale(14) * 24
                  ? 4
                  : 2;
              final cellWidth = (bounds.maxWidth - (columns - 1) * 8) / columns;
              return Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final ml in [100, 250, 500])
                    SizedBox(
                      width: cellWidth,
                      child: QuickAddPill(
                        label: '+${vm.formatVolume(ml)}',
                        onTap: () => vm.addDrink(ml, source: 'quick'),
                      ),
                    ),
                  SizedBox(
                    width: cellWidth,
                    child: QuickAddPill(
                      label: 'Custom',
                      highlighted: true,
                      onTap: () => showAddWaterSheet(context),
                    ),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Icon(
                Icons.local_fire_department_outlined,
                size: 16,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  remainingMl > 0
                      ? 'Streak at risk. Reach today\'s goal to make it ${vm.currentStreak + 1} days.'
                      : 'Streak extended! You\'re on a ${vm.effectiveCurrentStreak}-day roll.',
                  style: TextStyle(
                    fontSize: 13,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          InkWell(
            onTap: () => showPlusModal(context),
            borderRadius: AppLayout.cardRadius,
            child: Container(
              padding: AppLayout.cardPadding,
              decoration: AppLayout.card(context),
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
                          : Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Smart Goal',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          vm.isPlusUnlocked
                              ? 'Active · Target ${vm.formatVolume(goalMl)}'
                              : 'Adjust your target for exercise and heat',
                          style: TextStyle(
                            fontSize: 12,
                            color: Theme.of(context)
                                .colorScheme
                                .onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(Icons.chevron_right_rounded, color: primary),
                ],
              ),
            ),
          ),
          AppLayout.sectionGap,
          Text('Today\'s log', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          if (vm.todayEntries.isEmpty)
            Container(
              padding: AppLayout.cardPadding,
              decoration: AppLayout.card(context),
              child: Text(
                'No drinks logged yet today. Hold the bottle or tap a quick-add button above.',
                style: TextStyle(
                  fontSize: 13,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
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
                                    fontSize: 13,
                                    color: Theme.of(context)
                                        .colorScheme
                                        .onSurfaceVariant,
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
