import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../widgets/badge_ring_item.dart';
import '../widgets/safety_notice.dart';
import '../models/hydro_enums.dart';
import '../viewmodels/hydro_viewmodel.dart';
import '../widgets/plus_modal.dart';

class YouTab extends StatelessWidget {
  const YouTab({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<HydroViewModel>();
    final primary = Theme.of(context).colorScheme.primary;
    final onSurface = Theme.of(context).colorScheme.onSurface;

    final initials = state.displayName
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .take(2)
        .map((p) => p[0].toUpperCase())
        .join();

    final streakProgress = (state.effectiveCurrentStreak / 7).clamp(0.0, 1.0);
    final goalDaysProgress = (state.totalLifetimeDaysMet / 30).clamp(0.0, 1.0);
    final earlyBirdCount = state.full30DaySeries
        .where((d) => d.goalReachedAt != null && d.goalReachedAt!.hour < 18)
        .length;
    final earlyBirdProgress = (earlyBirdCount / 10).clamp(0.0, 1.0);

    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
        children: [
          // Header
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'You',
                style: Theme.of(context).textTheme.headlineSmall
                    ?.copyWith(fontWeight: FontWeight.w800),
              ),
              IconButton(
                onPressed: () => _showEditProfileSheet(context, state),
                icon: const Icon(Icons.edit_outlined),
                tooltip: 'Edit profile',
              ),
            ],
          ),
          const SizedBox(height: 10),

          // Profile Identity Card
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Theme.of(context).cardColor,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: Theme.of(context).dividerColor),
            ),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 28,
                  backgroundColor: primary.withValues(alpha: 0.15),
                  child: Text(
                    initials.isEmpty ? 'H' : initials,
                    style: TextStyle(
                      color: primary,
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              state.displayName,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          if (state.isPlusUnlocked) ...[
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: primary.withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                'PLUS',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                  color: primary,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '@${state.username}',
                        style: TextStyle(
                          fontSize: 13,
                          color: onSurface.withValues(alpha: 0.6),
                        ),
                      ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '${state.effectiveCurrentStreak}d',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: primary,
                      ),
                    ),
                    Text(
                      'Streak',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: onSurface.withValues(alpha: 0.6),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 18),

          // Daily Hydration Goal Card
          const Text(
            'Daily hydration goal',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 10),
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
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: primary.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(Icons.flag_rounded, color: primary, size: 22),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            state.formatVolume(state.effectiveGoalMl),
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            state.effectiveGoalMl != state.baseGoalMl
                                ? 'Base ${state.formatVolume(state.baseGoalMl)} + Smart Goal boost'
                                : 'Standard daily target',
                            style: TextStyle(
                              fontSize: 12,
                              color: onSurface.withValues(alpha: 0.6),
                            ),
                          ),
                        ],
                      ),
                    ),
                    FilledButton.tonal(
                      onPressed: () => _showGoalEditorSheet(context, state),
                      style: FilledButton.styleFrom(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: const Text('Change'),
                    ),
                  ],
                ),
                if (state.baseGoalMl < 1000 || state.baseGoalMl > 4500) ...[
                  const SizedBox(height: 12),
                  SafetyNotice(isLow: state.baseGoalMl < 1000),
                ],
              ],
            ),
          ),

          const SizedBox(height: 18),

          // Achievements (3 Badge Rings)
          const Text(
            'Achievements',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
            decoration: BoxDecoration(
              color: Theme.of(context).cardColor,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Theme.of(context).dividerColor),
            ),
            child: Row(
              children: [
                Expanded(
                  child: BadgeRingItem(
                    icon: Icons.local_fire_department_rounded,
                    title: '7-Day Flow',
                    subtitle: '${state.effectiveCurrentStreak}/7 days',
                    progress: streakProgress,
                    accent: const Color(0xFFF97316),
                  ),
                ),
                Expanded(
                  child: BadgeRingItem(
                    icon: Icons.wb_sunny_rounded,
                    title: 'Early Sipper',
                    subtitle: '$earlyBirdCount/10 before 6p',
                    progress: earlyBirdProgress,
                    accent: const Color(0xFFEAB308),
                  ),
                ),
                Expanded(
                  child: BadgeRingItem(
                    icon: Icons.workspace_premium_rounded,
                    title: '30-Day Club',
                    subtitle: '${state.totalLifetimeDaysMet}/30 goals',
                    progress: goalDaysProgress,
                    accent: primary,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 18),

          // HydroTrack+ Smart Goal Card
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  primary.withValues(alpha: 0.16),
                  primary.withValues(alpha: 0.05),
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: primary.withValues(alpha: 0.35)),
            ),
            child: Row(
              children: [
                Icon(Icons.auto_awesome_rounded, color: primary, size: 28),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        state.isPlusUnlocked
                            ? 'HydroTrack+ Active'
                            : 'Unlock HydroTrack+',
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        state.isPlusUnlocked
                            ? 'Adjust workout & hot-weather hydration boosts anytime.'
                            : 'Dynamic Smart Goals for workouts & hot weather.',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: onSurface.withValues(alpha: 0.72),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: () => showPlusModal(context),
                  style: FilledButton.styleFrom(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: Text(state.isPlusUnlocked ? 'Configure' : 'Upgrade'),
                ),
              ],
            ),
          ),

          const SizedBox(height: 18),

          // Preferences
          const Text(
            'Preferences',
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
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Volume unit',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    SegmentedButton<WaterUnit>(
                      segments: const [
                        ButtonSegment(value: WaterUnit.ml, label: Text('ml')),
                        ButtonSegment(value: WaterUnit.oz, label: Text('oz')),
                      ],
                      selected: {state.unit},
                      onSelectionChanged: (s) => state.setUnit(s.first),
                    ),
                  ],
                ),
                const Divider(height: 24),
                const Text(
                  'Appearance',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: SegmentedButton<AppThemeSetting>(
                    segments: const [
                      ButtonSegment(
                        value: AppThemeSetting.auto,
                        label: Text('System'),
                      ),
                      ButtonSegment(
                        value: AppThemeSetting.light,
                        label: Text('Light'),
                      ),
                      ButtonSegment(
                        value: AppThemeSetting.dark,
                        label: Text('Dark'),
                      ),
                    ],
                    selected: {state.themeSetting},
                    onSelectionChanged: (s) => state.setTheme(s.first),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),

          // Sign Out Button
          OutlinedButton.icon(
            onPressed: () => state.signOut(),
            icon: const Icon(Icons.logout_rounded, size: 18),
            label: const Text('Sign Out'),
            style: OutlinedButton.styleFrom(
              foregroundColor: const Color(0xFFEF4444),
              side: BorderSide(
                color: const Color(0xFFEF4444).withValues(alpha: 0.45),
              ),
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showGoalEditorSheet(BuildContext context, HydroViewModel state) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _GoalEditorSheet(viewModel: state),
    );
  }

  void _showEditProfileSheet(BuildContext context, HydroViewModel state) {
    final nameCtrl = TextEditingController(text: state.displayName);
    final userCtrl = TextEditingController(text: state.username);

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            20,
            20,
            MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Edit profile',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: nameCtrl,
                decoration: InputDecoration(
                  labelText: 'Display name',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: userCtrl,
                decoration: InputDecoration(
                  labelText: 'Username',
                  prefixText: '@',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () {
                  state.updateProfile(
                    newDisplayName: nameCtrl.text,
                    newUsername: userCtrl.text,
                  );
                  Navigator.pop(ctx);
                },
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: const Text(
                  'Save Profile',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _GoalEditorSheet extends StatefulWidget {
  const _GoalEditorSheet({required this.viewModel});

  final HydroViewModel viewModel;

  @override
  State<_GoalEditorSheet> createState() => _GoalEditorSheetState();
}

class _GoalEditorSheetState extends State<_GoalEditorSheet> {
  static const _presetsMl = [1800, 2000, 2500, 3000, 3500];
  late final _controller = TextEditingController(
    text: widget.viewModel.goalInputText(widget.viewModel.baseGoalMl),
  );
  bool _showErrors = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _setDraft(int ml) {
    final value = ml.clamp(HydroViewModel.minGoalMl, HydroViewModel.maxGoalMl);
    final text = widget.viewModel.goalInputText(value);
    setState(() {
      _controller.value = TextEditingValue(
        text: text,
        selection: TextSelection.collapsed(offset: text.length),
      );
    });
  }

  void _save() {
    final state = widget.viewModel;
    final ml = state.parseGoalInput(_controller.text).ml;
    if (ml == null) {
      setState(() => _showErrors = true);
      return;
    }
    state.setBaseGoalMl(ml);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.viewModel;
    final draft = state.parseGoalInput(_controller.text);
    final ml = draft.ml;
    final step = state.unit == WaterUnit.ml ? 100 : 148; // ~5 oz

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Set daily base goal',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                IconButton.filledTonal(
                  tooltip: 'Decrease goal',
                  onPressed: ml == null || ml <= HydroViewModel.minGoalMl
                      ? null
                      : () => _setDraft(ml - step),
                  icon: const Icon(Icons.remove_rounded),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: _controller,
                    keyboardType: TextInputType.numberWithOptions(
                      decimal: state.unit == WaterUnit.oz,
                    ),
                    textInputAction: TextInputAction.done,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                    ),
                    decoration: InputDecoration(
                      labelText: 'Daily target',
                      suffixText: state.unit.name,
                      errorText: _showErrors ? draft.error : null,
                      errorMaxLines: 3,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onChanged: (_) => setState(() {}),
                    onSubmitted: (_) => _save(),
                  ),
                ),
                const SizedBox(width: 12),
                IconButton.filledTonal(
                  tooltip: 'Increase goal',
                  onPressed: ml == null || ml >= HydroViewModel.maxGoalMl
                      ? null
                      : () => _setDraft(ml + step),
                  icon: const Icon(Icons.add_rounded),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: [
                for (final preset in _presetsMl)
                  ChoiceChip(
                    label: Text(
                      '${state.goalInputText(preset)} ${state.unit.name}',
                    ),
                    selected: ml == preset,
                    onSelected: (_) => _setDraft(preset),
                  ),
              ],
            ),
            if (ml != null && (ml < 1000 || ml > 4500)) ...[
              const SizedBox(height: 14),
              SafetyNotice(isLow: ml < 1000),
            ],
            const SizedBox(height: 18),
            FilledButton(
              onPressed: _save,
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: const Text(
                'Save Goal',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
