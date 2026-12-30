import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

Future<TimeOfDay?> showWheelTimePicker(
  BuildContext context, {
  required TimeOfDay initialTime,
  String title = 'Select time',
}) {
  int hour12 = initialTime.hourOfPeriod == 0 ? 12 : initialTime.hourOfPeriod;
  int minute = initialTime.minute;
  bool isPm = initialTime.period == DayPeriod.pm;

  return showModalBottomSheet<TimeOfDay>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Theme.of(context).cardColor,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) {
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: const Text('Cancel'),
                  ),
                  Flexible(
                    child: Text(
                      title,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () {
                      int h24 = hour12 % 12;
                      if (isPm) h24 += 12;
                      Navigator.pop(ctx, TimeOfDay(hour: h24, minute: minute));
                    },
                    child: const Text(
                      'Done',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
              SizedBox(
                height: 180,
                child: Row(
                  children: [
                    Expanded(
                      child: CupertinoPicker(
                        itemExtent: 38,
                        scrollController: FixedExtentScrollController(
                          initialItem: hour12 - 1,
                        ),
                        onSelectedItemChanged: (idx) => hour12 = idx + 1,
                        children: List.generate(
                          12,
                          (i) => Center(child: Text('${i + 1}')),
                        ),
                      ),
                    ),
                    Expanded(
                      child: CupertinoPicker(
                        itemExtent: 38,
                        scrollController: FixedExtentScrollController(
                          initialItem: minute,
                        ),
                        onSelectedItemChanged: (idx) => minute = idx,
                        children: List.generate(
                          60,
                          (i) =>
                              Center(child: Text(i.toString().padLeft(2, '0'))),
                        ),
                      ),
                    ),
                    Expanded(
                      child: CupertinoPicker(
                        itemExtent: 38,
                        scrollController: FixedExtentScrollController(
                          initialItem: isPm ? 1 : 0,
                        ),
                        onSelectedItemChanged: (idx) => isPm = idx == 1,
                        children: const [
                          Center(child: Text('AM')),
                          Center(child: Text('PM')),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}
