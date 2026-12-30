import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../viewmodels/hydro_viewmodel.dart';

/// Wireframe colours used only by the daily progress section.
class _Tokens {
  final Color accent, accent2, muted, surface, background;

  _Tokens.of(BuildContext context)
    : this._(context, Theme.of(context).brightness == Brightness.dark);

  _Tokens._(BuildContext context, bool dark)
    : accent = Theme.of(context).colorScheme.primary,
      accent2 = dark ? const Color(0xFF6E9BFF) : const Color(0xFF4C86FF),
      muted = dark ? const Color(0xFF8B93A1) : const Color(0xFF6B7380),
      surface = dark ? const Color(0xFF161B25) : const Color(0xFFF4F6FA),
      background = dark ? const Color(0xFF0C0F16) : Colors.white;
}

const _moodNames = ['Thirsty', 'Okay', 'Almost there', 'Happy'];

int _moodIndex(double p) => p >= 1
    ? 3
    : p >= .75
    ? 2
    : p >= .25
    ? 1
    : 0;

/// Daily hydration progress: hold-to-fill bottle, consumed amount, goal,
/// mascot mood and remaining amount.
class DailyProgressHero extends StatefulWidget {
  const DailyProgressHero({super.key});

  @override
  State<DailyProgressHero> createState() => _DailyProgressHeroState();
}

class _DailyProgressHeroState extends State<DailyProgressHero> {
  static const _tick = Duration(milliseconds: 50);
  static const _mlPerTick = 10;
  static const _maxHoldMl = 1500;

  Timer? _holdTimer;
  Timer? _celebrationTimer;
  OverlayEntry? _celebration;
  int _heldMl = 0;

  void _startHold() {
    _holdTimer?.cancel();
    _heldMl = 0;
    HapticFeedback.lightImpact();
    _holdTimer = Timer.periodic(_tick, (_) {
      setState(() => _heldMl = math.min(_heldMl + _mlPerTick, _maxHoldMl));
    });
  }

  void _endHold() {
    if (_holdTimer == null) return;
    _holdTimer!.cancel();
    _holdTimer = null;
    final amount = _heldMl;
    setState(() => _heldMl = 0);
    if (amount >= _mlPerTick) {
      HapticFeedback.mediumImpact();
      context.read<HydroViewModel>().addDrink(amount, source: 'hold');
    }
  }

  void _celebrate(String total) {
    if (!mounted) return;
    _celebrationTimer?.cancel();
    _removeCelebration();
    final tokens = _Tokens.of(context);
    final textColor = Theme.of(context).colorScheme.onSurface;
    _celebration = OverlayEntry(
      builder: (_) => IgnorePointer(
        child: Center(
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: const Duration(milliseconds: 300),
            builder: (_, t, child) => Opacity(
              opacity: t,
              child: Transform.scale(scale: .8 + .2 * t, child: child),
            ),
            child: Material(
              color: tokens.background,
              elevation: 8,
              shadowColor: tokens.accent.withValues(alpha: .45),
              borderRadius: BorderRadius.circular(20),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 32,
                  vertical: 24,
                ),
                child: Semantics(
                  liveRegion: true,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _Mascot(mood: 3, size: 72, color: tokens.accent),
                      const SizedBox(height: 8),
                      Text(
                        'Goal reached!',
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                          color: textColor,
                        ),
                      ),
                      Text(
                        '$total today',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          color: tokens.muted,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    Overlay.of(context).insert(_celebration!);
    _celebrationTimer = Timer(
      const Duration(milliseconds: 2400),
      _removeCelebration,
    );
  }

  void _removeCelebration() {
    _celebration?.remove();
    _celebration = null;
  }

  @override
  void dispose() {
    _holdTimer?.cancel();
    _celebrationTimer?.cancel();
    _removeCelebration();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<HydroViewModel>();
    final tokens = _Tokens.of(context);

    final totalDisplayUnits = vm.todayTotalDisplayUnits;
    final goalDisplayUnits = vm.effectiveGoalDisplayUnits;
    final shownDisplayUnits = totalDisplayUnits + vm.fromMlForInput(_heldMl);
    final loggedRatio = vm.displayCompletionRatio;
    final shownRatio = goalDisplayUnits == 0
        ? 0.0
        : (shownDisplayUnits / goalDisplayUnits).clamp(0.0, 2.0);
    final mood = _moodIndex(loggedRatio);
    final holding = _heldMl > 0;

    // Show the "Goal reached!" card once, the first time today.
    if (totalDisplayUnits > 0 &&
        totalDisplayUnits >= goalDisplayUnits &&
        !vm.celebrationShownToday) {
      vm.markCelebrationShown();
      final total = vm.formatDisplayUnits(totalDisplayUnits);
      WidgetsBinding.instance.addPostFrameCallback((_) => _celebrate(total));
    }

    String amount(int units) => vm.formatDisplayUnits(units);

    final mutedStyle = TextStyle(
      fontSize: 13,
      fontWeight: FontWeight.w500,
      color: tokens.muted,
      fontFeatures: const [FontFeature.tabularFigures()],
    );

    return Padding(
      padding: const EdgeInsets.only(top: 12, bottom: 20),
      child: Row(
        children: [
          _HoldBottle(
            ratio: shownRatio,
            percent: (loggedRatio.clamp(0.0, 1.0) * 100).round(),
            tokens: tokens,
            onStart: _startHold,
            onEnd: _endHold,
          ),
          const SizedBox(width: 18),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Text(
                        vm.formatDisplayNumber(shownDisplayUnits),
                        style: const TextStyle(
                          fontSize: 44,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -1.32,
                          height: 1,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        vm.unit.name,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: tokens.muted,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Text('of ', style: mutedStyle),
                    // The goal editor lives on the You tab.
                    GestureDetector(
                      onTap: () => vm.setTab(3),
                      child: Text(
                        amount(goalDisplayUnits),
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: tokens.accent,
                        ),
                      ),
                    ),
                    Text(' goal', style: mutedStyle),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    _Mascot(mood: mood, size: 30, color: tokens.accent),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        _moodNames[mood],
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  holding
                      ? '+${amount(vm.fromMlForInput(_heldMl))} while holding'
                      : totalDisplayUnits >= goalDisplayUnits
                      ? 'Goal reached · ${amount(0)} left'
                      : '${amount(vm.remainingTodayDisplayUnits)} to go',
                  style: mutedStyle,
                ),
                const SizedBox(height: 12),
                Text(
                  holding
                      ? 'Release to log'
                      : 'Press and hold the bottle to fill',
                  style: mutedStyle,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 108 x 202.5 bottle that fills while pressed.
class _HoldBottle extends StatefulWidget {
  final double ratio;
  final int percent;
  final _Tokens tokens;
  final VoidCallback onStart;
  final VoidCallback onEnd;

  const _HoldBottle({
    required this.ratio,
    required this.percent,
    required this.tokens,
    required this.onStart,
    required this.onEnd,
  });

  @override
  State<_HoldBottle> createState() => _HoldBottleState();
}

class _HoldBottleState extends State<_HoldBottle>
    with SingleTickerProviderStateMixin {
  late final AnimationController _wave = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 4),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.of(context).disableAnimations) {
      _wave.stop();
    } else if (!_wave.isAnimating) {
      _wave.repeat();
    }
  }

  @override
  void dispose() {
    _wave.dispose();
    super.dispose();
  }

  /// Top of the water in the wireframe's 160 x 300 drawing.
  static double _level(double p) => p <= 0 ? 312 : 292 - 240 * math.min(p, 1);

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Water bottle ${widget.percent} percent full',
      // The eager recognizer stops the list scrolling while the bottle is held.
      child: RawGestureDetector(
        gestures: {
          EagerGestureRecognizer:
              GestureRecognizerFactoryWithHandlers<EagerGestureRecognizer>(
                EagerGestureRecognizer.new,
                (_) {},
              ),
        },
        child: Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: (_) => widget.onStart(),
          onPointerUp: (_) => widget.onEnd(),
          onPointerCancel: (_) => widget.onEnd(),
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 312, end: _level(widget.ratio)),
            duration: const Duration(milliseconds: 700),
            curve: const Cubic(.3, .8, .3, 1),
            builder: (_, level, _) => CustomPaint(
              size: const Size(108, 202.5),
              painter: _BottlePainter(level, _wave, widget.tokens),
            ),
          ),
        ),
      ),
    );
  }
}

class _BottlePainter extends CustomPainter {
  final double level;
  final Animation<double> wave;
  final _Tokens tokens;

  _BottlePainter(this.level, this.wave, this.tokens) : super(repaint: wave);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 160, size.height / 300);

    const r = Radius.circular(22);
    final body = Path()
      ..moveTo(58, 26)
      ..lineTo(102, 26)
      ..lineTo(102, 48)
      ..cubicTo(102, 62, 136, 70, 136, 100)
      ..lineTo(136, 270)
      ..arcToPoint(const Offset(114, 292), radius: r)
      ..lineTo(46, 292)
      ..arcToPoint(const Offset(24, 270), radius: r)
      ..lineTo(24, 100)
      ..cubicTo(24, 70, 58, 62, 58, 48)
      ..close();

    canvas.drawPath(body, Paint()..color = tokens.surface);

    canvas.save();
    canvas.clipPath(body);

    final water = Path()..moveTo(0, 8);
    for (var i = 0; i < 8; i++) {
      water.quadraticBezierTo(i * 40 + 20, i.isEven ? 0 : 16, i * 40 + 40, 8);
    }
    water
      ..lineTo(320, 330)
      ..lineTo(0, 330)
      ..close();

    canvas.save();
    canvas.translate(-160 * wave.value, level);
    canvas.drawPath(
      water,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [tokens.accent2, tokens.accent],
        ).createShader(const Rect.fromLTWH(0, 0, 320, 330)),
    );
    canvas.restore();

    final tick = Paint()
      ..color = tokens.muted.withValues(alpha: .4)
      ..strokeWidth = 1.5;
    for (final q in const [.25, .5, .75]) {
      final y = 292 - 240 * q;
      canvas.drawLine(Offset(122, y), Offset(136, y), tick);
    }
    canvas.restore();

    canvas.drawLine(
      const Offset(38, 112),
      const Offset(38, 252),
      Paint()
        ..color = Colors.white.withValues(alpha: .4)
        ..strokeWidth = 4
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawPath(
      body,
      Paint()
        ..color = tokens.accent.withValues(alpha: .3)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
    canvas.drawRRect(
      RRect.fromLTRBR(60, 4, 100, 26, const Radius.circular(5)),
      Paint()..color = tokens.accent,
    );
  }

  @override
  bool shouldRepaint(_BottlePainter old) =>
      old.level != level ||
      old.tokens.accent != tokens.accent ||
      old.tokens.surface != tokens.surface;
}

/// Water-drop mascot with one face per mood.
class _Mascot extends StatelessWidget {
  final int mood;
  final double size;
  final Color color;

  const _Mascot({required this.mood, required this.size, required this.color});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Mascot: ${_moodNames[mood]}',
      child: CustomPaint(
        size: Size.square(size),
        painter: _MascotPainter(mood, color),
      ),
    );
  }
}

class _MascotPainter extends CustomPainter {
  final int mood;
  final Color color;

  _MascotPainter(this.mood, this.color);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24);

    final drop = Path()
      ..moveTo(12, 1.5)
      ..cubicTo(12, 1.5, 20.5, 10, 20.5, 15)
      ..arcToPoint(const Offset(3.5, 15), radius: const Radius.circular(8.5))
      ..cubicTo(3.5, 10, 12, 1.5, 12, 1.5)
      ..close();
    canvas.drawPath(
      drop,
      Paint()..color = color.withValues(alpha: mood == 0 ? .55 : 1),
    );

    final white = Paint()..color = Colors.white;
    canvas.drawCircle(const Offset(9.3, 13), 1.1, white);
    canvas.drawCircle(const Offset(14.7, 13), 1.1, white);

    final mouth = Path();
    switch (mood) {
      case 0:
        mouth
          ..moveTo(9, 17.5)
          ..quadraticBezierTo(12, 15.5, 15, 17.5);
      case 1:
        mouth
          ..moveTo(9.5, 16.5)
          ..lineTo(14.5, 16.5);
      case 2:
        mouth
          ..moveTo(9, 15.5)
          ..quadraticBezierTo(12, 17.5, 15, 15.5);
      default:
        mouth
          ..moveTo(8.5, 15)
          ..lineTo(15.5, 15)
          ..quadraticBezierTo(14.5, 18.5, 12, 18.5)
          ..quadraticBezierTo(9.5, 18.5, 8.5, 15)
          ..close();
        canvas.drawPath(mouth, white);
    }
    canvas.drawPath(
      mouth,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.3
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_MascotPainter old) =>
      old.mood != mood || old.color != color;
}
