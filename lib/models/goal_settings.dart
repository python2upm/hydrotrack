import 'hydro_enums.dart';

class GoalSettings {
  static const defaultMl = 2000;
  static const minMl = 500;
  static const maxMl = 10000;
  static const mlPerOz = 29.5735;

  final int userId;
  final int baseGoalMl;

  const GoalSettings({required this.userId, this.baseGoalMl = defaultMl});

  Map<String, dynamic> toMap() => {
    'user_id': userId,
    'base_goal_ml': baseGoalMl,
  };

  factory GoalSettings.fromMap(Map<String, dynamic> map) => GoalSettings(
    userId: map['user_id'] as int,
    baseGoalMl: map['base_goal_ml'] as int,
  );
}

// The editor and Android reply handler both store whole millilitres.
extension GoalUnit on WaterUnit {
  // Two decimal places let any saved ml value round-trip through oz.
  String goalInputText(int ml) => this == WaterUnit.ml
      ? ml.toString()
      : (ml / GoalSettings.mlPerOz).toStringAsFixed(2);

  String formatGoal(int ml) => '${goalInputText(ml)} $name';

  String get goalRange => this == WaterUnit.ml
      ? '500 to 10,000 ml'
      : '${goalInputText(GoalSettings.minMl)} to ${formatGoal(GoalSettings.maxMl)}';

  ({int? ml, String? error}) parseGoalInput(String text) {
    final value = text.trim();
    if (value.isEmpty) return (ml: null, error: 'Enter a daily goal.');
    final inMl = this == WaterUnit.ml;
    final pattern = inMl ? RegExp(r'^\d+$') : RegExp(r'^\d+(\.\d{1,2})?$');
    if (!pattern.hasMatch(value)) {
      return (
        ml: null,
        error: inMl
            ? 'Enter a whole number in ml.'
            : 'Enter ounces with up to 2 decimal places.',
      );
    }
    final amount = double.tryParse(value);
    final ml = amount == null
        ? null
        : amount * (inMl ? 1 : GoalSettings.mlPerOz);
    if (ml == null ||
        !ml.isFinite ||
        ml < GoalSettings.minMl ||
        ml > GoalSettings.maxMl) {
      return (ml: null, error: 'Enter $goalRange.');
    }
    return (ml: ml.round(), error: null);
  }
}
