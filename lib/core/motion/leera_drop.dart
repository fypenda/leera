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

  /// Swims in when it first appears, from the bottom left, in waves and
  /// leaving little bubbles; then flashes its sparks and hops.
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
    duration: const Duration(milliseconds: 2400),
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

  /// Where the swim is at [t], from 0 to 1: an offset in widths from where
  /// it ends, and a turn. It comes in waves from the bottom left.
  static (double, double, double) _swimAt(double t) {
    const stops = [0.0, 0.22, 0.46, 0.7, 0.88, 1.0];
    const xs = [-2.4, -1.7, -0.95, -0.36, -0.06, 0.0];
    const ys = [1.4, 0.55, 0.9, 0.18, 0.07, 0.0];
    const turns = [25.0, -12.0, 16.0, -9.0, 4.0, 0.0];
    if (t >= 1) return (0, 0, 0);
    var i = 0;
    while (i < stops.length - 2 && t > stops[i + 1]) {
      i++;
    }
    final k = Curves.easeInOut.transform(
      ((t - stops[i]) / (stops[i + 1] - stops[i])).clamp(0.0, 1.0),
    );
    double lerp(List<double> v) => v[i] + (v[i + 1] - v[i]) * k;
    return (lerp(xs), lerp(ys), lerp(turns) * math.pi / 180);
  }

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

          // The entrance: a swim, the sparks, a hop.
          final e = _enter.value;
          final swimming = _part(e, 0, 0.7);
          final (swimX, swimY, swimTurn) = _swimAt(
            Curves.easeOutCubic.transform(swimming),
          );
          // A stroke: squashed and stretched, four times on the way.
          final paddle = swimming < 1
              ? 0.08 * math.sin(swimming * math.pi * 8)
              : 0.0;
          final flash = Curves.easeOutBack.transform(_part(e, 0.72, 0.84));
          final hop = math.sin(_part(e, 0.85, 1) * math.pi);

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
          final w = widget.size;
          final drop = Transform.translate(
            offset: Offset(swimX * w, (dy - 0.3 * hop) * h + swimY * w),
            child: Transform.rotate(
              angle: angle + sway - 0.12 * hop + swimTurn,
              alignment: const Alignment(-0.45, 0.7),
              child: Transform(
                alignment: const Alignment(-0.45, 0.7),
                transform: Matrix4.diagonal3Values(
                  scale * (1 + paddle),
                  scale * (1 - paddle),
                  1,
                ),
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
          if (e >= 1) return drop;
          // The bubbles it leaves behind stay where they were left.
          return Stack(
            clipBehavior: Clip.none,
            fit: StackFit.expand,
            children: [
              CustomPaint(
                painter: _BubblesPainter(progress: e, color: widget.sparkColor),
              ),
              drop,
            ],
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

/// Little bubbles left along the swim, rising and fading, in widths from
/// where the drop ends.
class _BubblesPainter extends CustomPainter {
  const _BubblesPainter({required this.progress, required this.color});

  /// The entrance, from 0 to 1.
  final double progress;
  final Color color;

  /// Where each is left, its size, when, and which way it drifts.
  static const _bubbles = [
    (-1.9, 1.25, 0.06, 0.06, -0.2),
    (-1.45, 0.75, 0.045, 0.14, 0.15),
    (-1.0, 0.95, 0.055, 0.24, -0.12),
    (-0.6, 0.55, 0.04, 0.34, 0.2),
    (-0.3, 0.35, 0.05, 0.44, -0.15),
    (-0.05, 0.2, 0.03, 0.52, 0.12),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    // The drop's head, where it ends.
    final head = Offset(w * 52 / 120, size.height * 46 / 110);
    for (final (x, y, r, start, drift) in _bubbles) {
      final t = ((progress - start) / 0.45).clamp(0.0, 1.0);
      if (t <= 0 || t >= 1) continue;
      final opacity = t < 0.2 ? t / 0.2 : 1 - (t - 0.2) / 0.8;
      final centre = head + Offset((x + drift * t) * w, (y - 0.9 * t) * w);
      canvas.drawCircle(
        centre,
        r * w * (0.5 + 0.5 * t),
        Paint()
          ..color = color.withValues(alpha: 0.9 * opacity)
          ..style = PaintingStyle.stroke
          ..strokeWidth = w * 0.015,
      );
    }
  }

  @override
  bool shouldRepaint(_BubblesPainter old) =>
      old.progress != progress || old.color != color;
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
