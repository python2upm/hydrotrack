import 'goal_settings.dart';
import 'hydro_enums.dart';

extension IntakeInput on WaterUnit {
  int displayAmount(int ml) =>
      this == WaterUnit.ml ? ml : (ml / GoalSettings.mlPerOz).round();

  String? intakeError(int ml) {
    if (ml >= 10 && ml <= 5000) return null;
    return this == WaterUnit.ml
        ? 'Enter between 10 and 5,000 ml'
        : 'Enter between 1 and 169 oz';
  }

  ({int? ml, String? error}) parseIntake(String text) {
    final t = text.trim();
    if (t.isEmpty) return (ml: null, error: 'Enter an amount');
    if (!RegExp(r'^\d+(\.\d+)?$').hasMatch(t)) {
      return (ml: null, error: 'Enter a valid number');
    }
    final value =
        double.parse(t) * (this == WaterUnit.ml ? 1 : GoalSettings.mlPerOz);
    if (!value.isFinite) return (ml: null, error: 'Enter a valid number');
    final ml = value.round();
    final error = intakeError(ml);
    return (ml: error == null ? ml : null, error: error);
  }
}
