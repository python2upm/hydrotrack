import 'package:flutter/material.dart';

class CustomReminderTime {
  final int id;
  final TimeOfDay time;
  final bool enabled;

  const CustomReminderTime({
    required this.id,
    required this.time,
    this.enabled = true,
  });
}
