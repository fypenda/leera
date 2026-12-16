import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_theme.dart';
import '../../../app/theme/illustrations.dart';
import '../../../core/motion/lee.dart';
import '../../../core/motion/motion.dart';

/// Today's challenge, as the redesign draws it: a dusk scene with a die
/// and Lee, and a white button to roll a topic to research, then present.
///
/// Rolling a new topic rolls the die first, a second, with a tap of the
/// phone at each end; continuing a session goes straight on.
class DailyChallengeCard extends StatefulWidget {
  const DailyChallengeCard({
    super.key,
    required this.onStart,
    this.continuing = false,
    this.autoStart = false,
    this.onAutoStarted,
  });

  final VoidCallback onStart;

  /// Roll as soon as the card is shown, once: the welcome has just ended.
  final bool autoStart;

  /// Called when the automatic roll begins, so it is not asked again.
  final Future<void> Function()? onAutoStarted;

  /// A session is already in progress: the card offers to continue it.
  final bool continuing;

  @override
  State<DailyChallengeCard> createState() => _DailyChallengeCardState();
}

class _DailyChallengeCardState extends State<DailyChallengeCard> {
  var _rolling = false;
  var _autoStarted = false;

  @override
  void initState() {
    super.initState();
    _maybeAutoStart();
  }

  @override
  void didUpdateWidget(DailyChallengeCard old) {
    super.didUpdateWidget(old);
    _maybeAutoStart();
  }

  /// The setting is read after the first frame: the roll starts when it
  /// arrives, once.
  void _maybeAutoStart() {
    if (!widget.autoStart || _autoStarted) return;
    _autoStarted = true;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      try {
        await widget.onAutoStarted?.call();
      } on Object catch (e) {
        debugPrint('Clearing the first roll failed: $e');
      }
      if (mounted) unawaited(_start());
    });
  }

  Future<void> _start() async {
    if (_rolling) return;
    if (widget.continuing || !motionOn(context)) {
      widget.onStart();
      return;
    }
    Haptics.light();
    setState(() => _rolling = true);
    await Future<void>.delayed(RollingDie.rollDuration);
    if (!mounted) return;
    Haptics.success();
    setState(() => _rolling = false);
    widget.onStart();
  }

  @override
  Widget build(BuildContext context) {
    final continuing = widget.continuing;

    return Container(
      key: const ValueKey('daily-challenge'),
      // At least the scene's height; taller when the text needs it (larger
      // text sizes), rather than overflowing.
      constraints: const BoxConstraints(minHeight: 236),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: const Color(0xFF17505A),
        borderRadius: BorderRadius.circular(28),
        boxShadow: AppShadows.lifted,
      ),
      child: Stack(
        children: [
          // Dusk, a peach sun, two hills.
          const Positioned.fill(
            child: FittedBox(
              fit: BoxFit.cover,
              alignment: Alignment.bottomRight,
              child: Illustration(challengeScene, width: 350, height: 236),
            ),
          ),
          Positioned(right: 70, top: 56, child: _HeroDie(rolling: _rolling)),
          const Positioned(
            right: 6,
            bottom: 4,
            child: Lee(size: 104, color: Color(0xFFFCF6F1)),
          ),
          Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  "TODAY'S CHALLENGE",
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.5,
                    color: AppColors.accentSoft,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                const SizedBox(
                  width: 190,
                  child: Text(
                    'Roll a topic. Learn it. Explain it.',
                    style: TextStyle(
                      fontFamily: displayFontFamily,
                      fontSize: 25,
                      fontWeight: FontWeight.w800,
                      height: 1.08,
                      color: AppColors.surface,
                    ),
                  ),
                ),
                const SizedBox(height: 34),
                _RollButton(
                  label: continuing
                      ? 'Continue my session'
                      : _rolling
                      ? 'Rolling…'
                      : 'Roll my topic',
                  onTap: _start,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A white pill on a dark step, as if it could be pressed in.
class _RollButton extends StatefulWidget {
  const _RollButton({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  State<_RollButton> createState() => _RollButtonState();
}

class _RollButtonState extends State<_RollButton> {
  var _down = false;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: widget.label,
    excludeSemantics: true,
    child: GestureDetector(
      onTapDown: (_) => setState(() => _down = true),
      onTapCancel: () => setState(() => _down = false),
      onTapUp: (_) => setState(() => _down = false),
      onTap: widget.onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 90),
        height: 48,
        padding: const EdgeInsets.fromLTRB(16, 0, 20, 0),
        transform: Matrix4.translationValues(0, _down ? 4 : 0, 0),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(24),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF0E3A41),
              offset: Offset(0, _down ? 2 : 6),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.casino_outlined, size: 20, color: AppColors.ink),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                widget.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                  color: AppColors.ink,
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// The white die of the scene: rocking gently, or tumbling while it rolls.
class _HeroDie extends StatefulWidget {
  const _HeroDie({required this.rolling});

  final bool rolling;

  @override
  State<_HeroDie> createState() => _HeroDieState();
}

class _HeroDieState extends State<_HeroDie>
    with SingleTickerProviderStateMixin {
  late final _rock = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2600),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (motionOn(context)) {
      if (!_rock.isAnimating) _rock.repeat();
    } else {
      _rock.stop();
    }
  }

  @override
  void dispose() {
    _rock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _rock,
    builder: (context, child) {
      final t = _rock.value * 2 * math.pi;
      final angle = widget.rolling
          ? _rock.value * 8 * math.pi
          : (-2 + 24 * (1 + math.sin(t)) / 2 - 12) * math.pi / 180;
      final lift = widget.rolling ? -14.0 : -8 * (1 + math.sin(t)) / 2;
      return Transform.translate(
        offset: Offset(0, lift),
        child: Transform.rotate(angle: angle, child: child),
      );
    },
    child: const Illustration(challengeDie, width: 54, height: 54),
  );
}
