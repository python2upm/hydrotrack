import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../viewmodels/hydro_viewmodel.dart';

class UndoToastOverlay extends StatefulWidget {
  const UndoToastOverlay({super.key});

  @override
  State<UndoToastOverlay> createState() => _UndoToastOverlayState();
}

class _UndoToastOverlayState extends State<UndoToastOverlay> {
  Timer? _timer;
  int _lastRevision = -1;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _scheduleHide(HydroViewModel state) {
    _timer?.cancel();
    final duration = state.toastUndoCallback != null
        ? const Duration(milliseconds: 4500)
        : const Duration(milliseconds: 2200);
    _timer = Timer(duration, () {
      if (mounted) state.clearToast();
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<HydroViewModel>();
    if (state.toastMessage != null && state.toastRevision != _lastRevision) {
      _lastRevision = state.toastRevision;
      _scheduleHide(state);
    }

    return AnimatedPositioned(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      top: state.toastMessage != null
          ? MediaQuery.of(context).padding.top + 12
          : -80,
      left: 20,
      right: 20,
      child: Material(
        color: Colors.transparent,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.inverseSurface,
            borderRadius: BorderRadius.circular(999),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.22),
                blurRadius: 16,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Expanded(
                child: Text(
                  state.toastMessage ?? '',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onInverseSurface,
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              if (state.toastUndoCallback != null)
                GestureDetector(
                  onTap: () {
                    _timer?.cancel();
                    final undo = state.toastUndoCallback;
                    state.clearToast();
                    undo?.call();
                  },
                  child: Padding(
                    padding: const EdgeInsets.only(left: 12),
                    child: Text(
                      'Undo',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.inversePrimary,
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
