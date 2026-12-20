import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/drink_entry.dart';
import '../models/hydro_enums.dart';
import '../viewmodels/hydro_viewmodel.dart';
import 'wheel_time_picker.dart';

Future<void> showEditDrinkSheet(BuildContext context, DrinkEntry entry) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Theme.of(context).cardColor,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => _EditDrinkSheet(entry: entry),
  );
}

class _EditDrinkSheet extends StatefulWidget {
  final DrinkEntry entry;
  const _EditDrinkSheet({required this.entry});

  @override
  State<_EditDrinkSheet> createState() => _EditDrinkSheetState();
}

class _EditDrinkSheetState extends State<_EditDrinkSheet> {
  late TextEditingController _amountCtrl;
  late TimeOfDay _selectedTime;
  String? _error;

  @override
  void initState() {
    super.initState();
    final state = context.read<HydroViewModel>();
    _amountCtrl = TextEditingController(
      text: state.fromMlForInput(widget.entry.ml).toString(),
    );
    _selectedTime = TimeOfDay.fromDateTime(widget.entry.timestamp);
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<HydroViewModel>();

    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        20,
        20,
        MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Edit drink',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _amountCtrl,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
              labelText: state.unit == WaterUnit.ml
                  ? 'Amount (ml)'
                  : 'Amount (oz)',
              errorText: _error,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
          const SizedBox(height: 12),
          ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 12),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: BorderSide(color: Theme.of(context).dividerColor),
            ),
            leading: const Icon(Icons.access_time_rounded),
            title: const Text('Time logged'),
            trailing: Text(
              _selectedTime.format(context),
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
            ),
            onTap: () async {
              final picked = await showWheelTimePicker(
                context,
                initialTime: _selectedTime,
                title: 'Drink time',
              );
              if (picked != null) {
                setState(() => _selectedTime = picked);
              }
            },
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              OutlinedButton.icon(
                onPressed: () {
                  Navigator.pop(context);
                  state.deleteDrinkWithUndo(widget.entry);
                },
                icon: const Icon(
                  Icons.delete_outline_rounded,
                  color: Colors.red,
                ),
                label: const Text(
                  'Delete',
                  style: TextStyle(color: Colors.red),
                ),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 14,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton(
                  onPressed: () {
                    final result = state.parseIntakeInput(_amountCtrl.text);
                    if (result.error != null) {
                      setState(() => _error = result.error);
                      return;
                    }
                    final base = widget.entry.timestamp;
                    final updatedDt = DateTime(
                      base.year,
                      base.month,
                      base.day,
                      _selectedTime.hour,
                      _selectedTime.minute,
                    );
                    if (updatedDt.isAfter(DateTime.now())) {
                      setState(() => _error = 'Time cannot be in the future');
                      return;
                    }
                    state.updateDrink(widget.entry, result.ml!, updatedDt);
                    Navigator.pop(context);
                  },
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: const Text('Save changes'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

Future<void> showPlusUpsellSheet(BuildContext context) {
  return showModalBottomSheet(
    context: context,
    backgroundColor: Theme.of(context).cardColor,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) {
      bool simulatedFirstError = false;
      return StatefulBuilder(
        builder: (context, setState) {
          final state = context.watch<HydroViewModel>();
          return Padding(
            padding: const EdgeInsets.fromLTRB(20, 22, 20, 28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.auto_awesome_rounded,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                    const SizedBox(width: 8),
                    const Text(
                      'HydroTrack+ Smart Goal',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                const Text(
                  'Automatically boost your daily hydration target when you work out (+350 ml per 30 min) or during hot weather (+500 ml).',
                  style: TextStyle(fontSize: 14, height: 1.4),
                ),
                if (simulatedFirstError) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.red.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Text(
                      'Connection hiccup during trial activation. Tap again to retry.',
                      style: TextStyle(color: Colors.red, fontSize: 13),
                    ),
                  ),
                ],
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () {
                      if (!simulatedFirstError) {
                        setState(() => simulatedFirstError = true);
                        return;
                      }
                      state.unlockPlus();
                      Navigator.pop(ctx);
                      showSmartGoalSheet(context);
                    },
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 15),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: Text(
                      simulatedFirstError
                          ? 'Retry unlock (Free preview)'
                          : 'Unlock HydroTrack+',
                    ),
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

Future<void> showSmartGoalSheet(BuildContext context) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Theme.of(context).cardColor,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => const _SmartGoalSheet(),
  );
}

class _SmartGoalSheet extends StatefulWidget {
  const _SmartGoalSheet();

  @override
  State<_SmartGoalSheet> createState() => _SmartGoalSheetState();
}

class _SmartGoalSheetState extends State<_SmartGoalSheet> {
  late bool _exercise;
  late int _minutes;
  late bool _hotWeather;

  @override
  void initState() {
    super.initState();
    final state = context.read<HydroViewModel>();
    _exercise = state.exerciseEnabled;
    _minutes = state.exerciseMinutes;
    _hotWeather = state.hotWeatherEnabled;
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<HydroViewModel>();
    int previewBonus = 0;
    if (_exercise) previewBonus += ((_minutes / 30) * 350).round();
    if (_hotWeather) previewBonus += 500;
    final previewGoal = (state.baseGoalMl + previewBonus).clamp(500, 10000);

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Smart Goal adjustments',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          Text(
            'Today\'s adjusted target: ${state.formatVolume(previewGoal)}',
            style: TextStyle(
              fontWeight: FontWeight.w600,
              color: Theme.of(context).colorScheme.primary,
            ),
          ),
          const SizedBox(height: 14),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text(
              'Exercise today',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
            subtitle: Text('+${state.formatVolume(350)} per 30 min'),
            value: _exercise,
            onChanged: (v) => setState(() => _exercise = v),
          ),
          if (_exercise)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                children: [30, 45, 60, 90].map((m) {
                  final selected = _minutes == m;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text('$m min'),
                      selected: selected,
                      onSelected: (_) => setState(() => _minutes = m),
                    ),
                  );
                }).toList(),
              ),
            ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text(
              'Hot weather',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
            subtitle: Text('+${state.formatVolume(500)} for heat & humidity'),
            value: _hotWeather,
            onChanged: (v) => setState(() => _hotWeather = v),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: () {
                state.setSmartGoal(
                  exercise: _exercise,
                  minutes: _minutes,
                  hotWeather: _hotWeather,
                );
                Navigator.pop(context);
              },
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: const Text('Apply Smart Goal'),
            ),
          ),
        ],
      ),
    );
  }
}
