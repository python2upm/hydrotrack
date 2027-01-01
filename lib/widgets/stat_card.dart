import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

class StatCard extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final bool compact;

  const StatCard({
    super.key,
    required this.label,
    required this.value,
    required this.icon,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final symbol = Icon(icon, size: 20, color: theme.colorScheme.primary);
    final caption = Text(label, style: theme.textTheme.bodySmall);
    final metric = Text(value, style: theme.textTheme.titleMedium);
    return Container(
      decoration: AppLayout.card(context),
      padding: const EdgeInsets.all(12),
      child: compact
          ? Row(
              spacing: 12,
              children: [
                symbol,
                Expanded(child: caption),
                Flexible(child: metric),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                symbol,
                AppLayout.labelGap,
                FittedBox(fit: BoxFit.scaleDown, child: metric),
                const SizedBox(height: 4),
                caption,
              ],
            ),
    );
  }
}
