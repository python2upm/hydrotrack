import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/hydro_enums.dart';
import '../viewmodels/hydro_viewmodel.dart';

/// [source] overrides how entries from this sheet are recorded.
Future<void> showAddWaterSheet(BuildContext context, {String? source}) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Theme.of(context).cardColor,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => _AddWaterSheetContent(source: source),
  );
}

class _AddWaterSheetContent extends StatefulWidget {
  const _AddWaterSheetContent({this.source});

  final String? source;

  @override
  State<_AddWaterSheetContent> createState() => _AddWaterSheetContentState();
}

class _AddWaterSheetContentState extends State<_AddWaterSheetContent> {
  final _controller = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submitCustom(HydroViewModel state) {
    final result = state.parseIntakeInput(_controller.text);
    if (result.error != null) {
      setState(() => _error = result.error);
      return;
    }
    state.addDrink(result.ml!, source: widget.source ?? 'custom');
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<HydroViewModel>();
    final presetsMl = [100, 250, 350, 500, 750];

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
            'Add water',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: presetsMl.map((ml) {
              return ActionChip(
                label: Text('+${state.formatVolume(ml)}'),
                onPressed: () {
                  state.addDrink(ml, source: widget.source ?? 'quick');
                  Navigator.pop(context);
                },
              );
            }).toList(),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _controller,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    hintText: state.unit == WaterUnit.ml
                        ? 'Custom amount (ml)'
                        : 'Custom amount (oz)',
                    errorText: _error,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              FilledButton(
                onPressed: () => _submitCustom(state),
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 16,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: const Text('Add'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
