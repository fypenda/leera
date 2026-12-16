import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_theme.dart';
import '../../../app/theme/illustrations.dart';
import '../../../core/motion/lee.dart';
import '../../../core/motion/motion.dart';
import '../domain/badges.dart';
import 'today_rewards.dart';

/// The redesign's reward, over the correction just received: Lee
/// celebrating in a burst of rays, the score, the gems earned, the streak,
/// the new words, and a badge if one was unlocked.
Future<void> showRewardScreen(
  BuildContext context, {
  required double score,
  required String topic,
  required int gems,
  required int streak,
  required int newWords,
  LeeraBadge? badge,
}) => showGeneralDialog<void>(
  context: context,
  useRootNavigator: true,
  barrierDismissible: false,
  barrierColor: AppColors.background,
  transitionDuration: motionOn(context)
      ? const Duration(milliseconds: 280)
      : Duration.zero,
  transitionBuilder: (context, animation, _, child) =>
      FadeTransition(opacity: animation, child: child),
  pageBuilder: (dialog, _, _) => _RewardScreen(
    score: score,
    topic: topic,
    gems: gems,
    streak: streak,
    newWords: newWords,
    badge: badge,
    onClose: () => Navigator.of(dialog).pop(),
  ),
);

class _RewardScreen extends StatelessWidget {
  const _RewardScreen({
    required this.score,
    required this.topic,
    required this.gems,
    required this.streak,
    required this.newWords,
    required this.badge,
    required this.onClose,
  });

  final double score;
  final String topic;
  final int gems;
  final int streak;
  final int newWords;
  final LeeraBadge? badge;
  final VoidCallback onClose;

  String get _title => switch (score) {
    >= 8 => 'Brilliant explanation!',
    >= 6 => 'Great work!',
    >= 4 => 'Good effort!',
    _ => 'Well done for trying!',
  };

  @override
  Widget build(BuildContext context) {
    final shown = score.toStringAsFixed(
      score.truncateToDouble() == score ? 0 : 1,
    );
    return Material(
      key: const ValueKey('reward-screen'),
      color: AppColors.background,
      child: Stack(
        children: [
          const Positioned.fill(
            child: IgnorePointer(
              child: ConfettiBurst(key: ValueKey('reward-confetti')),
            ),
          ),
          SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
                  child: Column(
                    children: [
                      const SizedBox(
                        height: 230,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            _Rays(),
                            Lee(size: 170, mood: LeeMood.celebrating),
                          ],
                        ),
                      ),
                      RiseIn(
                        child: Text(
                          _title,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontFamily: displayFontFamily,
                            fontSize: 31,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.5,
                            height: 1.05,
                            color: AppColors.ink,
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      RiseIn(
                        delay: const Duration(milliseconds: 100),
                        child: Text.rich(
                          TextSpan(
                            text: 'You scored ',
                            children: [
                              TextSpan(
                                text: '$shown / 10',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.primary,
                                ),
                              ),
                              TextSpan(text: ' on $topic'),
                            ],
                          ),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textMuted,
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      Row(
                        children: [
                          _Count(
                            index: 0,
                            svg: Rewards.gem,
                            value: '+${formatGems(gems)}',
                            label: 'gems',
                            background: AppColors.primarySoft,
                            color: const Color(0xFF14525B),
                          ),
                          const SizedBox(width: 10),
                          _Count(
                            index: 1,
                            svg: Rewards.flame,
                            value: streak == 1 ? '1 day' : '$streak days',
                            label: 'streak',
                            background: AppColors.accentSoft,
                            color: AppColors.accentStrong,
                          ),
                          const SizedBox(width: 10),
                          _Count(
                            index: 2,
                            svg: Rewards.chest(ready: true),
                            value: '+$newWords',
                            label: newWords == 1 ? 'new word' : 'new words',
                            background: const Color(0xFFFFF1CC),
                            color: const Color(0xFF6B4700),
                          ),
                        ],
                      ),
                      if (badge case final badge?) ...[
                        const SizedBox(height: AppSpacing.md),
                        RiseIn(
                          delay: const Duration(milliseconds: 500),
                          child: Container(
                            key: const ValueKey('reward-badge'),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 14,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.surface,
                              borderRadius: BorderRadius.circular(22),
                              boxShadow: AppShadows.card,
                            ),
                            child: Row(
                              children: [
                                const Illustration(
                                  Rewards.badge,
                                  width: 46,
                                  height: 50,
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        'BADGE UNLOCKED',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w800,
                                          letterSpacing: 1.2,
                                          color: AppColors.coralStrong,
                                        ),
                                      ),
                                      Text(
                                        badge.name,
                                        style: const TextStyle(
                                          fontFamily: displayFontFamily,
                                          fontSize: 18,
                                          fontWeight: FontWeight.w800,
                                          color: AppColors.ink,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: AppSpacing.lg),
                      SizedBox(
                        width: double.infinity,
                        height: 56,
                        child: FilledButton(
                          key: const ValueKey('reward-continue'),
                          onPressed: onClose,
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.ink,
                            foregroundColor: AppColors.surface,
                            shape: const StadiumBorder(),
                            textStyle: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          child: const Text('See my feedback'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A reward counted, in a coloured tile that pops in after the one before.
class _Count extends StatelessWidget {
  const _Count({
    required this.index,
    required this.svg,
    required this.value,
    required this.label,
    required this.background,
    required this.color,
  });

  final int index;
  final String svg;
  final String value;
  final String label;
  final Color background;
  final Color color;

  @override
  Widget build(BuildContext context) => Expanded(
    child: RiseIn(
      delay: Duration(milliseconds: 200 + index * 150),
      child: Container(
        height: 96,
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(22),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Illustration(svg, width: 26, height: 26),
            const SizedBox(height: 4),
            FittedBox(
              child: Text(
                value,
                style: TextStyle(
                  fontFamily: displayFontFamily,
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: color,
                ),
              ),
            ),
            Text(
              label,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: Color(0xFF3F4E55),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Golden rays turning slowly behind Lee, on a pale sun.
class _Rays extends StatefulWidget {
  const _Rays();

  @override
  State<_Rays> createState() => _RaysState();
}

class _RaysState extends State<_Rays> with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 18),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (motionOn(context)) {
      if (!_controller.isAnimating) _controller.repeat();
    } else {
      _controller.stop();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  static final _svg = StringBuffer()
    ..write('<svg viewBox="0 0 300 300"><g fill="#FFC857" opacity=".4">')
    ..writeAll([
      for (var i = 0; i < 12; i++)
        '<path d="M150 150L140 0h20z" transform="rotate(${i * 30} 150 150)"/>',
    ])
    ..write('</g></svg>');

  @override
  Widget build(BuildContext context) => Stack(
    alignment: Alignment.center,
    children: [
      AnimatedBuilder(
        animation: _controller,
        builder: (context, child) => Transform.rotate(
          angle: _controller.value * 2 * math.pi,
          child: child,
        ),
        child: Illustration('$_svg', width: 300, height: 300),
      ),
      Container(
        width: 156,
        height: 156,
        decoration: const BoxDecoration(
          color: Color(0xFFFFF1CC),
          shape: BoxShape.circle,
        ),
      ),
    ],
  );
}
