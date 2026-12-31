import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:hydrotrack/screens/insights_tab.dart';
import 'package:provider/provider.dart';

import '../services/notification_service.dart';
import 'reminders_tab.dart';
import 'today_tab.dart';
import '../viewmodels/hydro_viewmodel.dart';
import '../widgets/add_water_sheet.dart';
import '../widgets/goal_editor_sheet.dart';
import '../widgets/undo_toast.dart';
import 'you_tab.dart';

class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  AppLifecycleListener? _lifecycle;

  @override
  void initState() {
    super.initState();
    final state = context.read<HydroViewModel>();
    final userId = state.userId;
    if (userId != null &&
        !kIsWeb &&
        defaultTargetPlatform == TargetPlatform.android) {
      NotificationService.instance.listenForGoalReplies(
        userId,
        state.refreshGoal,
      );
      _lifecycle = AppLifecycleListener(onResume: state.refreshGoal);
    }
    NotificationService.instance.onNotificationAction = (actionId) {
      if (!mounted || !state.isAuthenticated || state.userId != userId) return;
      if (actionId == 'add_250') {
        state.addDrink(250);
      } else if (actionId == 'add_500') {
        state.addDrink(500);
      } else if (actionId == 'custom_drink') {
        showAddWaterSheet(context);
      } else if (actionId == 'set_goal') {
        showGoalEditorSheet(context);
      }
    };
  }

  @override
  void dispose() {
    _lifecycle?.dispose();
    NotificationService.instance.onNotificationAction = null;
    unawaited(NotificationService.instance.stopGoalReplies());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<HydroViewModel>();
    final primary = Theme.of(context).colorScheme.primary;

    final pages = [
      const TodayTab(),
      const InsightsTab(),
      const RemindersTab(),
      const YouTab(),
    ];

    return Stack(
      children: [
        Scaffold(
          body: IndexedStack(index: state.currentTabIndex, children: pages),
          bottomNavigationBar: Container(
            decoration: BoxDecoration(
              color: Theme.of(context).cardColor,
              border: Border(
                top: BorderSide(color: Theme.of(context).dividerColor),
              ),
            ),
            child: SafeArea(
              child: SizedBox(
                height: 68,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _NavItem(
                      icon: Icons.water_drop_rounded,
                      label: 'Today',
                      selected: state.currentTabIndex == 0,
                      onTap: () => state.setTab(0),
                    ),
                    _NavItem(
                      icon: Icons.bar_chart_rounded,
                      label: 'Insights',
                      selected: state.currentTabIndex == 1,
                      onTap: () => state.setTab(1),
                    ),
                    GestureDetector(
                      onTap: () => showAddWaterSheet(context),
                      child: Container(
                        width: 52,
                        height: 52,
                        decoration: BoxDecoration(
                          color: primary,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: primary.withValues(alpha: 0.35),
                              blurRadius: 12,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: const Icon(
                          Icons.add_rounded,
                          color: Colors.white,
                          size: 28,
                        ),
                      ),
                    ),
                    _NavItem(
                      icon: Icons.notifications_rounded,
                      label: 'Reminders',
                      selected: state.currentTabIndex == 2,
                      onTap: () => state.setTab(2),
                    ),
                    _NavItem(
                      icon: Icons.person_rounded,
                      label: 'You',
                      selected: state.currentTabIndex == 3,
                      onTap: () => state.setTab(3),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        const UndoToastOverlay(),
      ],
    );
  }
}

class _NavItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _NavItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = selected
        ? Theme.of(context).colorScheme.primary
        : Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.55);

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: color, size: 24),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
