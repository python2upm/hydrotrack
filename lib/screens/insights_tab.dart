import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../theme/app_theme.dart';
import '../viewmodels/hydro_viewmodel.dart';
import '../widgets/range_pill.dart';
import '../widgets/stat_card.dart';

enum InsightsRange { week, month }

class InsightsTab extends StatefulWidget {
  const InsightsTab({super.key});

  @override
  State<InsightsTab> createState() => _InsightsTabState();
}

class _InsightsTabState extends State<InsightsTab> {
  InsightsRange _range = InsightsRange.week;
  int? _selectedIndex;

  String _shortDay(DateTime dt) {
    const names = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    return names[dt.weekday - 1];
  }

  String _fullDay(DateTime dt) {
    const names = [
      'Monday',
      'Tuesday',
      'Wednesday',
      'Thursday',
      'Friday',
      'Saturday',
      'Sunday',
    ];
    return names[dt.weekday - 1];
  }

  String _shortDate(DateTime dt) {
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
    return '${dt.day} ${months[dt.month - 1]}';
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<HydroViewModel>();
    final primary = Theme.of(context).colorScheme.primary;
    final scheme = Theme.of(context).colorScheme;
    final isWeek = _range == InsightsRange.week;

    final dailySeries = isWeek ? vm.last7DaysSeries : vm.last28DaysSeries;

    final List<InsightBucket> buckets = isWeek
        ? List.generate(dailySeries.length, (i) {
            final d = dailySeries[i];
            final isToday = i == dailySeries.length - 1;
            final met = d.totalMl >= d.goalMl;
            final pct = d.goalMl == 0
                ? 0
                : ((d.totalMl / d.goalMl) * 100).round();
            return InsightBucket(
              label: _shortDay(d.date),
              headerTitle: isToday
                  ? 'Today · ${_shortDate(d.date)}'
                  : '${_shortDay(d.date)} · ${_shortDate(d.date)}',
              totalMl: d.totalMl,
              goalMl: d.goalMl,
              metGoal: met,
              statusBadge: met
                  ? (d.goalReachedAt != null
                        ? 'Met at ${d.goalReachedAt!.format(context)}'
                        : 'Goal met')
                  : '$pct% of goal',
            );
          })
        : vm.monthlyWeeklyBuckets;

    final activeIndex =
        (_selectedIndex != null && _selectedIndex! < buckets.length)
        ? _selectedIndex!
        : buckets.length - 1;
    final selectedBucket = buckets[activeIndex];

    final totalMl = dailySeries.fold<int>(0, (s, d) => s + d.totalMl);
    final avgMl = dailySeries.isEmpty
        ? 0
        : (totalMl / dailySeries.length).round();
    final daysGoalMet = dailySeries.where((d) => d.totalMl >= d.goalMl).length;
    final bestDay = dailySeries.reduce(
      (a, b) => a.totalMl >= b.totalMl ? a : b,
    );
    final bestDayValue = bestDay.totalMl > 0
        ? (isWeek ? _fullDay(bestDay.date) : _shortDate(bestDay.date))
        : '—';

    final maxBarMl = buckets.fold<int>(
      vm.effectiveGoalMl,
      (prev, b) => math.max(prev, math.max(b.totalMl, b.goalMl)),
    );
    final chartMaxMl = (maxBarMl * 1.15).ceil();

    return SafeArea(
      child: ListView(
        padding: AppLayout.screen,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              Text(
                'Insights',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: Theme.of(context).cardColor,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Theme.of(context).dividerColor),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    RangePill(
                      label: 'Week',
                      selected: isWeek,
                      onTap: () => setState(() {
                        _range = InsightsRange.week;
                        _selectedIndex = null;
                      }),
                    ),
                    RangePill(
                      label: 'Month',
                      selected: !isWeek,
                      onTap: () => setState(() {
                        _range = InsightsRange.month;
                        _selectedIndex = null;
                      }),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            padding: AppLayout.cardPadding,
            decoration: AppLayout.card(context),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  selectedBucket.headerTitle,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                AppLayout.labelGap,
                Wrap(
                  spacing: 12,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text.rich(
                      TextSpan(
                        text: vm.formatVolume(selectedBucket.totalMl),
                        style: Theme.of(context).textTheme.titleLarge,
                        children: [
                          TextSpan(
                            text:
                                ' / ${vm.formatVolume(selectedBucket.goalMl)}',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color:
                            (selectedBucket.metGoal
                                    ? scheme.success
                                    : scheme.warning)
                                .withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        selectedBucket.statusBadge,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: selectedBucket.metGoal
                              ? scheme.success
                              : scheme.warning,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Container(
            padding: AppLayout.cardPadding,
            decoration: AppLayout.card(context),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    Text(
                      isWeek ? 'Last 7 days' : 'Last 4 weeks',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(width: 14, height: 2, color: scheme.success),
                        const SizedBox(width: 6),
                        Text(
                          'Goal (${vm.formatVolume(vm.effectiveGoalMl)})',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: Theme.of(context)
                                .colorScheme
                                .onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                SizedBox(
                  height: 195,
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      const chartHeight = 165.0;
                      final goalY =
                          chartHeight *
                          (1 -
                              (vm.effectiveGoalMl / chartMaxMl).clamp(
                                0.0,
                                1.0,
                              ));

                      return Stack(
                        children: [
                          Positioned(
                            top: goalY,
                            left: 0,
                            right: 0,
                            child: CustomPaint(
                              size: Size(constraints.maxWidth, 2),
                              painter: _DashedLinePainter(
                                color: scheme.success.withValues(alpha: 0.75),
                              ),
                            ),
                          ),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: List.generate(buckets.length, (i) {
                              final item = buckets[i];
                              final isSelected = i == activeIndex;
                              final barHeight =
                                  (chartHeight *
                                          (item.totalMl / chartMaxMl).clamp(
                                            0.03,
                                            1.0,
                                          ))
                                      .toDouble();

                              return Expanded(
                                child: GestureDetector(
                                  behavior: HitTestBehavior.opaque,
                                  onTap: () =>
                                      setState(() => _selectedIndex = i),
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.end,
                                    children: [
                                      AnimatedContainer(
                                        duration: const Duration(
                                          milliseconds: 220,
                                        ),
                                        curve: Curves.easeOutCubic,
                                        height: barHeight,
                                        margin: EdgeInsets.symmetric(
                                          horizontal: isWeek ? 6 : 14,
                                        ),
                                        decoration: BoxDecoration(
                                          color: isSelected
                                              ? primary
                                              : (item.metGoal
                                                    ? scheme.success.withValues(
                                                        alpha: 0.75,
                                                      )
                                                    : primary.withValues(
                                                        alpha: 0.28,
                                                      )),
                                          borderRadius: BorderRadius.circular(
                                            8,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 8),
                                      SizedBox(
                                        height: 18,
                                        child: FittedBox(
                                          fit: BoxFit.scaleDown,
                                          child: Text(
                                            item.label,
                                            style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: isSelected
                                                  ? FontWeight.w800
                                                  : FontWeight.w600,
                                              color: isSelected
                                                  ? primary
                                                  : Theme.of(context)
                                                        .colorScheme
                                                        .onSurfaceVariant,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            }),
                          ),
                        ],
                      );
                    },
                  ),
                ),
                const SizedBox(height: 6),
                Center(
                  child: Text(
                    isWeek
                        ? 'Tap a bar to see intake and goal time.'
                        : 'Tap a week to see the daily average.',
                    style: TextStyle(
                      fontSize: 12,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          LayoutBuilder(
            builder: (context, constraints) {
              final compact =
                  constraints.maxWidth < 348 ||
                  MediaQuery.textScalerOf(context).scale(14) > 16;
              final stats = [
                StatCard(
                  label: 'Avg per day',
                  value: vm.formatVolume(avgMl),
                  icon: Icons.water_drop_outlined,
                  compact: compact,
                ),
                StatCard(
                  label: 'Goal met',
                  value: '$daysGoalMet / ${dailySeries.length}',
                  icon: Icons.check_circle_outline_rounded,
                  compact: compact,
                ),
                StatCard(
                  label: 'Best day',
                  value: bestDayValue,
                  icon: Icons.emoji_events_outlined,
                  compact: compact,
                ),
              ];
              if (compact) return Column(spacing: 8, children: stats);
              return IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 8,
                  children: [for (final stat in stats) Expanded(child: stat)],
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _DashedLinePainter extends CustomPainter {
  final Color color;
  _DashedLinePainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.6;
    const dashWidth = 6.0;
    const dashSpace = 4.0;
    double startX = 0;
    while (startX < size.width) {
      canvas.drawLine(
        Offset(startX, 0),
        Offset(math.min(startX + dashWidth, size.width), 0),
        paint,
      );
      startX += dashWidth + dashSpace;
    }
  }

  @override
  bool shouldRepaint(covariant _DashedLinePainter oldDelegate) =>
      oldDelegate.color != color;
}
