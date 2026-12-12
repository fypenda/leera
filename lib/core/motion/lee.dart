import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';
import 'motion.dart';

/// What Lee is doing, and the face that goes with it.
enum LeeMood {
  /// At home: it floats and blinks.
  happy,

  /// Recording: headphones on, eyes closed, talking along.
  listening,

  /// Claude is correcting: it looks up and bobs, its sprout swaying.
  thinking,

  /// A reward: arms up, stars in its eyes.
  celebrating,

  /// Nothing done today yet: eyes shut, its sprout drooping.
  sleepy,
}

/// Lee, Leera's mascot: a white speech bubble with a peach sprout on top.
/// It blinks now and then and nods each time [nods] changes. Still when
/// the system asks for less motion.
class Lee extends StatefulWidget {
  const Lee({
    super.key,
    this.size = 120,
    this.mood = LeeMood.happy,
    this.nods = 0,
    this.level,
    this.color = AppColors.surface,
    this.entrance = false,
    this.semanticLabel = 'Lee, the Leera mascot',
  });

  /// Its width; it is as tall.
  final double size;
  final LeeMood mood;

  /// Change it to make Lee nod.
  final int nods;

  /// While listening, the voice's level from 0 to 1: its mouth and sprout
  /// follow it.
  final double? level;

  /// The bubble: white on cream, a warm white on turquoise or dark.
  final Color color;

  /// Swims in when it first appears, from the bottom left, in waves and
  /// leaving little bubbles; then hops.
  final bool entrance;

  final String? semanticLabel;

  @override
  State<Lee> createState() => _LeeState();
}

class _LeeState extends State<Lee> with TickerProviderStateMixin {
  late final _blink = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 4),
  );

  /// One slow cycle: the float, three bobs, eleven words.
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
  void didUpdateWidget(Lee old) {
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
    final drawing = SizedBox.square(
      dimension: widget.size,
      child: AnimatedBuilder(
        animation: Listenable.merge([_blink, _loop, _nod, _enter]),
        builder: (context, _) {
          final loop = _loop.value * 2 * math.pi;
          final mood = widget.mood;

          final b = _blink.value;
          final eyes = b < 0.92
              ? 1.0
              : b < 0.95
              ? 1 - 0.9 * (b - 0.92) / 0.03
              : 0.1 + 0.9 * (b - 0.95) / 0.05;

          final e = _enter.value;
          final swimming = _part(e, 0, 0.7);
          final (swimX, swimY, swimTurn) = _swimAt(
            Curves.easeOutCubic.transform(swimming),
          );
          final paddle = swimming < 1
              ? 0.08 * math.sin(swimming * math.pi * 8)
              : 0.0;
          final hop = math.sin(_part(e, 0.85, 1) * math.pi);

          final dy = switch (mood) {
            LeeMood.happy || LeeMood.sleepy =>
              -0.04 * (1 - math.cos(loop)) / 2,
            LeeMood.listening => -0.02 * (1 - math.cos(loop * 2)) / 2,
            LeeMood.thinking => -0.06 * (1 - math.cos(loop * 3)) / 2,
            LeeMood.celebrating => -0.1 * (1 - math.cos(loop * 4)).abs() / 2,
          };
          final sway = switch (mood) {
            LeeMood.happy => 0.035 * math.sin(loop),
            LeeMood.thinking => -0.08 * math.sin(loop * 3),
            _ => 0.0,
          };
          final talk = mood == LeeMood.listening
              ? switch (widget.level) {
                  final level? => 0.35 + 0.65 * level.clamp(0.0, 1.0),
                  null => 0.55 + 0.45 * math.sin(loop * 11).abs(),
                }
              : null;
          // The sprout sways with the mood, and bounces with the voice.
          final sprout = switch (mood) {
            LeeMood.thinking => 0.25 * math.sin(loop * 3),
            LeeMood.listening => 0.18 * ((talk ?? 0.5) - 0.5),
            LeeMood.celebrating => 0.2 * math.sin(loop * 4),
            _ => 0.08 * math.sin(loop),
          };

          final (angle, scale) = _tilt(_nod.value);
          final w = widget.size;
          final body = Transform.translate(
            offset: Offset(swimX * w, (dy - 0.3 * hop + swimY) * w),
            child: Transform.rotate(
              angle: angle + sway - 0.12 * hop + swimTurn,
              alignment: const Alignment(0, 0.6),
              child: Transform(
                alignment: const Alignment(0, 0.6),
                transform: Matrix4.diagonal3Values(
                  scale * (1 + paddle),
                  scale * (1 - paddle),
                  1,
                ),
                child: CustomPaint(
                  painter: _LeePainter(
                    mood: mood,
                    eyes: eyes,
                    talk: talk,
                    sprout: sprout,
                    color: widget.color,
                  ),
                ),
              ),
            ),
          );
          if (e >= 1) return body;
          return Stack(
            clipBehavior: Clip.none,
            fit: StackFit.expand,
            children: [
              CustomPaint(painter: _BubblesPainter(progress: e)),
              body,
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
/// where Lee ends.
class _BubblesPainter extends CustomPainter {
  const _BubblesPainter({required this.progress});

  final double progress;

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
    final centre0 = Offset(w * 0.5, size.height * 0.55);
    for (final (x, y, r, start, drift) in _bubbles) {
      final t = ((progress - start) / 0.45).clamp(0.0, 1.0);
      if (t <= 0 || t >= 1) continue;
      final opacity = t < 0.2 ? t / 0.2 : 1 - (t - 0.2) / 0.8;
      canvas.drawCircle(
        centre0 + Offset((x + drift * t) * w, (y - 0.9 * t) * w),
        r * w * (0.5 + 0.5 * t),
        Paint()
          ..color = AppColors.background.withValues(alpha: 0.9 * opacity)
          ..style = PaintingStyle.stroke
          ..strokeWidth = w * 0.015,
      );
    }
  }

  @override
  bool shouldRepaint(_BubblesPainter old) => old.progress != progress;
}

class _LeePainter extends CustomPainter {
  const _LeePainter({
    required this.mood,
    required this.eyes,
    required this.talk,
    required this.sprout,
    required this.color,
  });

  final LeeMood mood;

  /// How open the eyes are, from 0.1 to 1.
  final double eyes;

  /// How open the mouth is while listening.
  final double? talk;

  /// The sprout's sway, in radians.
  final double sprout;
  final Color color;

  static const _peach = Color(0xFFF09669);
  static const _orange = Color(0xFFF07A4A);
  static const _ink = AppColors.ink;

  /// The bubble, its tail down to the left.
  static final Path _body = Path()
    ..moveTo(60, 28)
    ..cubicTo(86, 28, 104, 45, 104, 68)
    ..cubicTo(104, 91, 86, 106, 60, 106)
    ..cubicTo(54, 106, 48, 105, 43, 103)
    ..lineTo(25, 112)
    ..lineTo(31, 95)
    ..cubicTo(22, 88, 16, 78, 16, 68)
    ..cubicTo(16, 45, 34, 28, 60, 28)
    ..close();

  static final Path _leaf = Path()
    ..moveTo(60, 26)
    ..cubicTo(64, 14, 73, 9, 84, 11)
    ..cubicTo(83, 22, 74, 28, 60, 26)
    ..close();

  static final Path _stem = Path()
    ..moveTo(60, 30)
    ..cubicTo(60, 24, 61, 20, 64, 16);

  static final Path _sleepyLeaf = Path()
    ..moveTo(60, 30)
    ..cubicTo(54, 22, 54, 15, 60, 10)
    ..cubicTo(65, 16, 64, 23, 60, 30)
    ..close();

  Paint _stroke(Color color, double width) => Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  void _star(Canvas canvas, Offset centre, double radius) {
    final path = Path();
    for (var i = 0; i < 10; i++) {
      final r = i.isEven ? radius : radius * 0.45;
      final a = -math.pi / 2 + i * math.pi / 5;
      final p = centre + Offset(math.cos(a) * r, math.sin(a) * r);
      i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
    }
    canvas.drawPath(path..close(), Paint()..color = _orange);
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    canvas.save();
    canvas.scale(size.width / 120, size.height / 120);

    // The sprout, swaying from where it grows.
    canvas.save();
    canvas.translate(60, 30);
    canvas.rotate(sprout);
    canvas.translate(-60, -30);
    if (mood == LeeMood.sleepy) {
      canvas.drawPath(_sleepyLeaf, Paint()..color = const Color(0xFFE9B79C));
    } else {
      canvas.drawPath(_leaf, Paint()..color = _peach);
      canvas.drawPath(_stem, _stroke(_peach, 4));
    }
    canvas.restore();

    // Arms up, behind the bubble.
    if (mood == LeeMood.celebrating) {
      final arms = _stroke(color, 8);
      canvas.drawPath(
        Path()
          ..moveTo(18, 58)
          ..cubicTo(10, 52, 8, 42, 12, 36),
        arms,
      );
      canvas.drawPath(
        Path()
          ..moveTo(102, 58)
          ..cubicTo(110, 52, 112, 42, 108, 36),
        arms,
      );
    }

    canvas.drawShadow(_body, _ink.withValues(alpha: 0.45), 5, false);
    canvas.drawPath(_body, Paint()..color = color);

    // Headphones over it while listening.
    if (mood == LeeMood.listening) {
      canvas.drawArc(
        Rect.fromCircle(center: const Offset(60, 64), radius: 42),
        math.pi,
        math.pi,
        false,
        _stroke(const Color(0xFF5E737D), 5),
      );
      final cup = Paint()..color = AppColors.highlight;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(10, 58, 14, 22),
          const Radius.circular(6),
        ),
        cup,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(96, 58, 14, 22),
          const Radius.circular(6),
        ),
        cup,
      );
    }

    final ink = Paint()..color = _ink;
    final cheek = Paint()..color = _peach.withValues(alpha: 0.55);
    switch (mood) {
      case LeeMood.happy || LeeMood.thinking:
        // Thinking, it looks up and to the right.
        final look = mood == LeeMood.thinking
            ? const Offset(3, -4)
            : Offset.zero;
        for (final x in [47.0, 73.0]) {
          canvas.drawOval(
            Rect.fromCenter(
              center: Offset(x, 64) + look,
              width: 11,
              height: 14 * eyes,
            ),
            ink,
          );
          if (eyes > 0.5) {
            canvas.drawCircle(
              Offset(x + 2, 61) + look,
              2,
              Paint()..color = AppColors.surface,
            );
          }
        }
        canvas.drawCircle(const Offset(37, 76), 6, cheek);
        canvas.drawCircle(const Offset(83, 76), 6, cheek);
        canvas.drawPath(
          mood == LeeMood.thinking
              ? (Path()
                  ..moveTo(54, 80)
                  ..lineTo(66, 78))
              : (Path()
                  ..moveTo(52, 78)
                  ..quadraticBezierTo(60, 86, 68, 78)),
          _stroke(_ink, 3.2),
        );
      case LeeMood.listening:
        for (final x in [41.0, 67.0]) {
          canvas.drawPath(
            Path()
              ..moveTo(x, 66)
              ..quadraticBezierTo(x + 6, 60, x + 12, 66),
            _stroke(_ink, 3.4),
          );
        }
        canvas.drawOval(
          Rect.fromCenter(
            center: const Offset(60, 82),
            width: 12,
            height: 10 * (talk ?? 1),
          ),
          ink,
        );
      case LeeMood.celebrating:
        _star(canvas, const Offset(47, 63), 7);
        _star(canvas, const Offset(73, 63), 7);
        canvas.drawPath(
          Path()
            ..moveTo(49, 76)
            ..quadraticBezierTo(60, 92, 71, 76)
            ..close(),
          ink,
        );
      case LeeMood.sleepy:
        for (final x in [41.0, 67.0]) {
          canvas.drawPath(
            Path()
              ..moveTo(x, 66)
              ..quadraticBezierTo(x + 6, 71, x + 12, 66),
            _stroke(_ink, 3.4),
          );
        }
        canvas.drawLine(
          const Offset(55, 82),
          const Offset(65, 82),
          _stroke(_ink, 3.2),
        );
        final z = _stroke(AppColors.accentStrong, 2.6);
        canvas.drawPath(
          Path()
            ..moveTo(92, 22)
            ..relativeLineTo(10, 0)
            ..relativeLineTo(-10, 10)
            ..relativeLineTo(10, 0),
          z,
        );
        canvas.drawPath(
          Path()
            ..moveTo(104, 6)
            ..relativeLineTo(7, 0)
            ..relativeLineTo(-7, 7)
            ..relativeLineTo(7, 0),
          z,
        );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_LeePainter old) =>
      old.mood != mood ||
      old.eyes != eyes ||
      old.talk != talk ||
      old.sprout != sprout ||
      old.color != color;
}
