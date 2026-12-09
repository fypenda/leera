import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';
import 'motion.dart';

/// What Leera's drop is doing.
enum DropMood {
  /// It floats and blinks.
  rest,

  /// It talks, and its sparks follow the voice.
  speak,

  /// It bobs, and its sparks pulse: Claude is correcting.
  think,
}

/// Leera's mascot: the peach drop of the icon, with a face, and the icon's
/// two sparks as its voice. It blinks now and then and nods each time
/// [nods] changes. Still when the system asks for less motion.
class LeeraDrop extends StatefulWidget {
  const LeeraDrop({
    super.key,
    this.size = 120,
    this.mood = DropMood.rest,
    this.nods = 0,
    this.level,
    this.sparks = false,
    this.sparkColor = AppColors.highlight,
    this.entrance = false,
    this.semanticLabel = "Leera's drop, smiling",
  });

  /// Its width; the height follows ([ratio]).
  final double size;
  final DropMood mood;

  /// Change it to make the drop nod.
  final int nods;

  /// While speaking, the voice's level from 0 to 1: the sparks follow it.
  final double? level;

  /// Shows the sparks at rest too.
  final bool sparks;

  /// Teal on cream, cream on a dark or teal ground.
  final Color sparkColor;

  /// Pops in when it first appears, flashes its sparks, then hops.
  final bool entrance;

  final String? semanticLabel;

  /// Height over width of the drawing.
  static const ratio = 110 / 120;

  @override
  State<LeeraDrop> createState() => _LeeraDropState();
}

class _LeeraDropState extends State<LeeraDrop> with TickerProviderStateMixin {
  late final _blink = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 4),
  );

  /// One slow cycle: the float at rest, three bobs, eleven words.
  late final _loop = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3600),
  );
  late final _nod = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 600),
  );
  late final _enter = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
    value: 1,
  );
  var _entered = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final motion = motionOn(context);
    if (motion) {
      if (!_blink.isAnimating) _blink.repeat();
      if (!_loop.isAnimating) _loop.repeat();
    } else {
      _blink.stop();
      _loop.stop();
    }
    if (!_entered) {
      _entered = true;
      if (widget.entrance && motion) _enter.forward(from: 0);
    }
  }

  @override
  void didUpdateWidget(LeeraDrop old) {
    super.didUpdateWidget(old);
    if (old.nods != widget.nods && motionOn(context)) {
      _nod.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _blink.dispose();
    _loop.dispose();
    _nod.dispose();
    _enter.dispose();
    super.dispose();
  }

  static double _part(double t, double start, double end) =>
      ((t - start) / (end - start)).clamp(0.0, 1.0);

  /// The nod: a tilt left, a smaller one right, back; a little bigger.
  static (double, double) _tilt(double t) {
    if (t <= 0 || t >= 1) return (0, 1);
    const left = -12 * math.pi / 180;
    const right = 8 * math.pi / 180;
    if (t < 0.3) {
      final k = Curves.easeOut.transform(t / 0.3);
      return (left * k, 1 + 0.08 * k);
    }
    if (t < 0.65) {
      final k = Curves.easeInOut.transform((t - 0.3) / 0.35);
      return (left + (right - left) * k, 1.08 - 0.08 * k);
    }
    final k = Curves.easeOut.transform((t - 0.65) / 0.35);
    return (right * (1 - k), 1);
  }

  @override
  Widget build(BuildContext context) {
    final drawing = SizedBox(
      width: widget.size,
      height: widget.size * LeeraDrop.ratio,
      child: AnimatedBuilder(
        animation: Listenable.merge([_blink, _loop, _nod, _enter]),
        builder: (context, _) {
          final loop = _loop.value * 2 * math.pi;
          final mood = widget.mood;

          // Eyes close briefly between 92% and 100% of each 4 seconds.
          final b = _blink.value;
          final eyes = b < 0.92
              ? 1.0
              : b < 0.95
              ? 1 - 0.9 * (b - 0.92) / 0.03
              : 0.1 + 0.9 * (b - 0.95) / 0.05;

          // The entrance: a pop, the sparks, a hop.
          final e = _enter.value;
          final pop = e >= 1
              ? 1.0
              : Curves.easeOutBack.transform(_part(e, 0, 0.3)) * 0.8 + 0.2;
          final flash = Curves.easeOutBack.transform(_part(e, 0.35, 0.55));
          final hop = math.sin(_part(e, 0.65, 1) * math.pi);

          // Floating, bobbing, or neither.
          final dy = switch (mood) {
            DropMood.rest => -0.03 * (1 - math.cos(loop)) / 2,
            DropMood.speak => -0.02 * (1 - math.cos(loop * 2)) / 2,
            DropMood.think => -0.06 * (1 - math.cos(loop * 3)) / 2,
          };
          final sway = mood == DropMood.think ? -0.12 * math.sin(loop * 3) : 0.0;

          final talk = mood == DropMood.speak
              ? 0.55 + 0.45 * math.sin(loop * 11).abs()
              : null;

          // The sparks: the voice's level, a pulse, or still.
          final (double s1, double s2) = switch (mood) {
            DropMood.speak => switch (widget.level) {
              final level? => (level.clamp(0.0, 1.0), (level * 1.2).clamp(0.0, 1.0)),
              null => (talk ?? 1.0, talk ?? 1.0),
            },
            DropMood.think => (
              0.25 + 0.75 * (1 + math.sin(loop * 3)) / 2,
              0.25 + 0.75 * (1 + math.sin(loop * 3 + math.pi)) / 2,
            ),
            DropMood.rest => widget.sparks ? (1.0, 1.0) : (0.0, 0.0),
          };
          final entering = e < 1;
          final sparks = (
            entering ? flash * (widget.sparks ? 1 : (1 - _part(e, 0.8, 1))) : s1,
            entering ? flash * (widget.sparks ? 1 : (1 - _part(e, 0.8, 1))) : s2,
          );

          final (angle, scale) = _tilt(_nod.value);
          final h = widget.size * LeeraDrop.ratio;
          return Transform.translate(
            offset: Offset(0, (dy - 0.3 * hop) * h),
            child: Transform.rotate(
              angle: angle + sway - 0.12 * hop,
              alignment: const Alignment(-0.45, 0.7),
              child: Transform.scale(
                scale: scale * pop,
                alignment: const Alignment(-0.45, 0.7),
                child: CustomPaint(
                  painter: _DropPainter(
                    eyes: eyes,
                    talk: talk,
                    sparks: sparks,
                    sparkColor: widget.sparkColor,
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
    final label = widget.semanticLabel;
    return label == null
        ? ExcludeSemantics(child: drawing)
        : Semantics(image: true, label: label, child: drawing);
  }
}

class _DropPainter extends CustomPainter {
  const _DropPainter({
    required this.eyes,
    required this.talk,
    required this.sparks,
    required this.sparkColor,
  });

  /// How open the eyes are, from 0.1 to 1.
  final double eyes;

  /// How open the mouth is while talking; null for a smile.
  final double? talk;

  /// How much of each spark shows, from 0 to 1.
  final (double, double) sparks;
  final Color sparkColor;

  static const _drop = Color(0xFFEC9A7A);
  static const _cheek = Color(0xFFF9CDB8);

  /// The icon's drop: a round head, a tail down to the left.
  static final Path _shape = () {
    final unit = Path()
      ..moveTo(0, 2.3)
      ..cubicTo(-0.3, 1.7, -1, 1.15, -1, 0)
      ..arcToPoint(const Offset(1, 0), radius: const Radius.circular(1))
      ..cubicTo(1, 1.15, 0.3, 1.7, 0, 2.3)
      ..close();
    // Moved to (52, 46), turned 38°, 26 times bigger.
    const scale = 26.0;
    final turn = 38 * math.pi / 180;
    final c = math.cos(turn) * scale;
    final s = math.sin(turn) * scale;
    return unit.transform(
      Float64List.fromList([c, s, 0, 0, -s, c, 0, 0, 0, 0, 1, 0, 52, 46, 0, 1]),
    );
  }();

  void _spark(Canvas canvas, Offset from, Offset to, double amount) {
    if (amount <= 0.01) return;
    // Grows from its inner end.
    final end = Offset.lerp(from, to, 0.35 + 0.65 * amount)!;
    canvas.drawLine(
      from,
      end,
      Paint()
        ..color = sparkColor.withValues(alpha: amount.clamp(0.0, 1.0))
        ..strokeWidth = 5
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    canvas.save();
    canvas.scale(size.width / 120, size.height / 110);

    _spark(canvas, const Offset(86, 31), const Offset(97, 19), sparks.$1);
    _spark(canvas, const Offset(90, 52), const Offset(105, 46), sparks.$2);

    canvas.drawShadow(_shape, AppColors.ink.withValues(alpha: 0.5), 4, false);
    canvas.drawPath(_shape, Paint()..color = _drop);

    final ink = Paint()..color = AppColors.ink;
    for (final x in [45.0, 59.0]) {
      canvas.drawOval(
        Rect.fromCenter(center: Offset(x, 42), width: 6.4, height: 6.4 * eyes),
        ink,
      );
    }
    final cheek = Paint()..color = _cheek;
    canvas.drawCircle(const Offset(40, 51), 3.6, cheek);
    canvas.drawCircle(const Offset(64, 51), 3.6, cheek);
    if (talk case final open?) {
      canvas.drawOval(
        Rect.fromCenter(
          center: const Offset(52, 53),
          width: 7,
          height: 5.2 * open,
        ),
        ink,
      );
    } else {
      canvas.drawPath(
        Path()
          ..moveTo(47.5, 51.5)
          ..quadraticBezierTo(52, 56.5, 56.5, 51.5),
        Paint()
          ..color = AppColors.ink
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.4
          ..strokeCap = StrokeCap.round,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_DropPainter old) =>
      old.eyes != eyes ||
      old.talk != talk ||
      old.sparks != sparks ||
      old.sparkColor != sparkColor;
}
