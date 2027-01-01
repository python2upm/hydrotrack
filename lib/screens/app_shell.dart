import 'package:flutter/material.dart';
import 'package:hydrotrack/screens/insights_tab.dart';
import 'package:provider/provider.dart';

import '../services/notification_service.dart';
import 'reminders_tab.dart';
import 'today_tab.dart';
import '../viewmodels/hydro_viewmodel.dart';
import '../widgets/add_water_sheet.dart';
import '../widgets/undo_toast.dart';
import 'you_tab.dart';

class AppShell extends StatelessWidget {
  const AppShell({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<HydroViewModel>();

    final pages = [
      const TodayTab(),
      const InsightsTab(),
      const RemindersTab(),
      const YouTab(),
    ];

    NotificationService.instance.onNotificationAction = (actionId) {
      if (actionId == 'add_250') {
        state.addDrink(250, source: 'notification');
      } else if (actionId == 'add_500') {
        state.addDrink(500, source: 'notification');
      } else if (actionId == 'custom_drink') {
        showAddWaterSheet(context, source: 'notification');
      } else if (actionId == 'set_goal') {
        state.setTab(3);
      }
    };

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
                      flex: 14,
                      selected: state.currentTabIndex == 1,
                      onTap: () => state.setTab(1),
                    ),
                    IconButton.filled(
                      tooltip: 'Add water',
                      onPressed: () => showAddWaterSheet(context),
                      icon: const Icon(Icons.add_rounded, size: 28),
                    ),
                    _NavItem(
                      icon: Icons.notifications_rounded,
                      label: 'Reminders',
                      flex: 14,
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
  final int flex;
  final bool selected;
  final VoidCallback onTap;

  const _NavItem({
    required this.icon,
    required this.label,
    this.flex = 10,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = selected
        ? Theme.of(context).colorScheme.primary
        : Theme.of(context).colorScheme.onSurfaceVariant;

    return Expanded(
      flex: flex,
      child: Semantics(
        button: true,
        selected: selected,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 6),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, color: color, size: 24),
                const SizedBox(height: 2),
                SizedBox(
                  height: 20,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      label,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: selected
                            ? FontWeight.w700
                            : FontWeight.w500,
                        color: color,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
