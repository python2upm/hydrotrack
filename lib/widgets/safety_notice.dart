import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

class SafetyNotice extends StatelessWidget {
  final bool isLow;

  const SafetyNotice({super.key, required this.isLow});

  @override
  Widget build(BuildContext context) {
    final warningColor = Theme.of(context).colorScheme.warning;
    final message = isLow
        ? 'Goals below 1,000 ml may be too low for most adults unless advised by a doctor.'
        : 'Goals above 4,500 ml are unusually high and may risk overhydration.';

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: warningColor.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: warningColor.withValues(alpha: 0.35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.warning_amber_rounded, size: 18, color: warningColor),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                fontSize: 12,
                height: 1.35,
                fontWeight: FontWeight.w600,
                color: warningColor,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
