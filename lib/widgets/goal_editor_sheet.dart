import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/goal_settings.dart';
import '../models/hydro_enums.dart';
import '../viewmodels/hydro_viewmodel.dart';
import 'safety_notice.dart';

void showGoalEditorSheet(BuildContext context) {
  final state = context.read<HydroViewModel>();
  showModalBottomSheet<void>(
    enableDrag: false,
    context: context,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => _GoalEditorSheet(viewModel: state),
  );
}

class _GoalEditorSheet extends StatefulWidget {
  const _GoalEditorSheet({required this.viewModel});

  final HydroViewModel viewModel;

  @override
  State<_GoalEditorSheet> createState() => _GoalEditorSheetState();
}

class _GoalEditorSheetState extends State<_GoalEditorSheet> {
  static const _presetsMl = [1800, 2000, 2500, 3000, 3500];
  late WaterUnit _unit = widget.viewModel.unit;
  late final _controller = TextEditingController(
    text: _unit.goalInputText(widget.viewModel.baseGoalMl),
  );
  bool _showErrors = false;
  bool _saving = false;
  String? _saveError;

  @override
  void initState() {
    super.initState();
    widget.viewModel.addListener(_closeOnSignOut);
  }

  void _closeOnSignOut() {
    if (!widget.viewModel.isAuthenticated &&
        ModalRoute.of(context)?.isCurrent == true) {
      Navigator.of(context).pop();
    }
  }

  @override
  void dispose() {
    widget.viewModel.removeListener(_closeOnSignOut);
    _controller.dispose();
    super.dispose();
  }

  void _setDraft(int? ml, {WaterUnit? unit}) {
    setState(() {
      if (unit != null) _unit = unit;
      _saveError = null;
      // Keep an invalid draft editable when switching units, e.g. 80 ml
      // typed by someone who intended to select oz first.
      if (ml == null) return;
      final text = _unit.goalInputText(
        ml.clamp(GoalSettings.minMl, GoalSettings.maxMl),
      );
      _controller.value = TextEditingValue(
        text: text,
        selection: TextSelection.collapsed(offset: text.length),
      );
    });
  }

  Future<void> _save() async {
    if (_saving) return;
    final state = widget.viewModel;
    final ml = _unit.parseGoalInput(_controller.text).ml;
    if (ml == null) {
      setState(() => _showErrors = true);
      return;
    }
    setState(() {
      _saving = true;
      _saveError = null;
    });
    final error = await state.setBaseGoalMl(ml, selectedUnit: _unit);
    if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
    if (error == null) {
      Navigator.pop(context);
    } else {
      setState(() {
        _saving = false;
        _saveError = error;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final draft = _unit.parseGoalInput(_controller.text);
    final ml = draft.ml;
    final step = _unit == WaterUnit.ml ? 100 : 148; // ~5 oz

    return PopScope(
      canPop: !_saving,
      child: AbsorbPointer(
        absorbing: _saving,
        child: Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Set daily base goal',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Cancel',
                      onPressed: _saving ? null : () => Navigator.pop(context),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                SegmentedButton<WaterUnit>(
                  segments: const [
                    ButtonSegment(value: WaterUnit.ml, label: Text('ml')),
                    ButtonSegment(value: WaterUnit.oz, label: Text('oz')),
                  ],
                  selected: {_unit},
                  onSelectionChanged: (units) => _setDraft(
                    _unit.parseGoalInput(_controller.text).ml,
                    unit: units.single,
                  ),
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
                        readOnly: _saving,
                        keyboardType: TextInputType.numberWithOptions(
                          decimal: _unit == WaterUnit.oz,
                        ),
                        textInputAction: TextInputAction.done,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                        ),
                        decoration: InputDecoration(
                          labelText: 'Daily target',
                          suffixText: _unit.name,
                          errorText: _showErrors ? draft.error : null,
                          errorMaxLines: 3,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        onChanged: (_) => setState(() => _saveError = null),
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
                        label: Text(_unit.formatGoal(preset)),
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
                if (_saveError case final error?) ...[
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      error,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                FilledButton(
                  onPressed: _saving ? null : _save,
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: Text(
                    _saving ? 'Saving…' : 'Save Goal',
                    style: const TextStyle(fontWeight: FontWeight.w700),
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
