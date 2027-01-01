import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../theme/app_theme.dart';
import '../viewmodels/hydro_viewmodel.dart';

void showPlusModal(BuildContext context) {
  final state = context.read<HydroViewModel>();
  bool draftExercise = state.exerciseEnabled;
  int draftMinutes = state.exerciseMinutes;
  bool draftHotWeather = state.hotWeatherEnabled;

  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) {
      return StatefulBuilder(
        builder: (ctx, setModalState) {
          final primary = Theme.of(ctx).colorScheme.primary;
          final muted = Theme.of(ctx).colorScheme.onSurfaceVariant;

          int previewBonusMl = 0;
          if (draftExercise) {
            previewBonusMl += ((draftMinutes / 30) * 350).round();
          }
          if (draftHotWeather) {
            previewBonusMl += 500;
          }
          final previewTotalMl = (state.baseGoalMl + previewBonusMl).clamp(
            HydroViewModel.minGoalMl,
            HydroViewModel.maxGoalMl,
          );

          return SingleChildScrollView(
            padding: AppLayout.sheetPadding(ctx),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: primary.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(
                        Icons.auto_awesome_rounded,
                        color: primary,
                        size: 24,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'HydroTrack+ Smart Goal',
                            style: Theme.of(ctx).textTheme.titleLarge,
                          ),
                          Text(
                            'Adapts your daily target to workouts and heat',
                            style: TextStyle(fontSize: 13, color: muted),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // Live Preview Banner
                Container(
                  padding: AppLayout.cardPadding,
                  decoration: BoxDecoration(
                    color: primary.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: primary.withValues(alpha: 0.3)),
                  ),
                  child: Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    spacing: 8,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Adjusted daily target',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: muted,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            state.formatVolume(previewTotalMl),
                            style: TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w900,
                              color: primary,
                            ),
                          ),
                        ],
                      ),
                      if (previewTotalMl > state.baseGoalMl)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: primary,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            '+${state.formatVolume(previewTotalMl - state.baseGoalMl)} boost',
                            style: TextStyle(
                              color: Theme.of(ctx).colorScheme.onPrimary,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // Workout Toggle & Duration
                Material(
                  color: Theme.of(ctx).colorScheme.surface,
                  clipBehavior: Clip.antiAlias,
                  shape: RoundedRectangleBorder(
                    borderRadius: AppLayout.cardRadius,
                    side: BorderSide(
                      color: Theme.of(ctx).colorScheme.outlineVariant,
                    ),
                  ),
                  child: Column(
                    children: [
                      SwitchListTile(
                        title: const Text(
                          'Workout activity',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: Text(
                          'Adds ${state.formatVolume(350)} per 30 min',
                        ),
                        value: draftExercise,
                        onChanged: (v) =>
                            setModalState(() => draftExercise = v),
                      ),
                      if (draftExercise) ...[
                        const Divider(height: 1),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Duration: $draftMinutes min',
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Slider(
                                value: draftMinutes.toDouble(),
                                min: 15,
                                max: 180,
                                divisions: 11,
                                label: '$draftMinutes min',
                                onChanged: (val) => setModalState(
                                  () => draftMinutes = val.round(),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      const Divider(height: 1),
                      SwitchListTile(
                        title: const Text(
                          'Hot or humid weather',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: Text(
                          'Adds +${state.formatVolume(500)} for heat loss',
                        ),
                        value: draftHotWeather,
                        onChanged: (v) =>
                            setModalState(() => draftHotWeather = v),
                      ),
                    ],
                  ),
                ),
                AppLayout.sectionGap,

                FilledButton(
                  onPressed: () {
                    if (!state.isPlusUnlocked) {
                      state.unlockPlus();
                    }
                    state.setSmartGoal(
                      exercise: draftExercise,
                      minutes: draftMinutes,
                      hotWeather: draftHotWeather,
                    );
                    Navigator.pop(ctx);
                  },
                  child: Text(
                    state.isPlusUnlocked
                        ? 'Apply Smart Goal'
                        : 'Unlock HydroTrack+ & Apply',
                    textAlign: TextAlign.center,
                  ),
                ),
              ],
            ),
          );
        },
      );
    },
  );
}
