import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_theme.dart';
import '../../../app/theme/illustrations.dart';
import '../../../core/motion/lee.dart';
import '../../../core/motion/motion.dart';
import '../../../core/settings/settings.dart';
import '../../../core/time/today.dart';
import '../application/english_rewards.dart';
import '../application/english_sessions.dart';
import '../domain/badges.dart';
import '../domain/rewards.dart';
import 'session_navigation.dart';

/// The redesign's journey: a path through a meadow, the last topics done,
/// today's step, a chest every five topics, and C1 at the top.
class JourneyMap extends ConsumerWidget {
  const JourneyMap({super.key});

  // The drawing is laid out on 390 by 560, and scaled to the width.
  static const double _width = 390;
  static const double _height = 560;

  static const _meadow =
      '<svg viewBox="0 0 390 560"><g transform="translate(0 -190)">'
      '<ellipse cx="320" cy="230" rx="34" ry="13" fill="#FFFFFF" opacity=".8"/>'
      '<ellipse cx="60" cy="320" rx="26" ry="10" fill="#FFFFFF" opacity=".8"/>'
      '<path d="M0 600c80-30 140-10 200 10s130 10 190-20v274H0z" fill="#BFE6CD"/>'
      '<g fill="#5DB87F"><circle cx="40" cy="600" r="16"/><circle cx="58" cy="590" r="12"/>'
      '<circle cx="350" cy="520" r="18"/><circle cx="330" cy="700" r="14"/>'
      '<circle cx="40" cy="420" r="13"/><circle cx="340" cy="380" r="12"/></g>'
      '<g fill="#3E8E5E"><rect x="38" y="612" width="4" height="12"/><rect x="348" y="534" width="4" height="12"/>'
      '<rect x="38" y="431" width="4" height="10"/><rect x="338" y="390" width="4" height="10"/></g>'
      '<path d="M110 700C180 700 260 680 260 630C260 590 130 600 130 560C130 520 250 530 250 480C250 440 120 450 120 405C120 365 260 375 260 335C260 295 190 290 190 250" fill="none" stroke="#FFFFFF" stroke-width="22" stroke-linecap="round"/>'
      '<path d="M110 700C180 700 260 680 260 630C260 590 130 600 130 560C130 520 250 530 250 480" fill="none" stroke="#5FC4D2" stroke-width="8" stroke-linecap="round"/>'
      '<path d="M250 480C250 440 120 450 120 405C120 365 260 375 260 335C260 295 190 290 190 250" fill="none" stroke="#B9D3CB" stroke-width="6" stroke-linecap="round" stroke-dasharray="2 12"/>'
      '</g></svg>';

  static const _flag =
      '<svg viewBox="0 0 84 84"><circle cx="42" cy="42" r="40" fill="#FFC857"/>'
      '<circle cx="42" cy="42" r="31" fill="#FFE29A"/><path d="M32 62V20" stroke="#24323A" stroke-width="4" stroke-linecap="round"/>'
      '<path d="M34 22h22l-5 8 5 8H34z" fill="#F07A4A"/></svg>';

  Future<void> _openChest(
    BuildContext context,
    WidgetRef ref,
    int milestone,
  ) async {
    final gems = await ref
        .read(rewardActionsProvider)
        .openJourneyChest(milestone);
    if (gems <= 0 || !context.mounted) return;
    Haptics.success();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('+$gems gems from the journey chest')),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stats = ref.watch(practiceStatsProvider).value;
    if (stats == null) return const SizedBox.shrink();
    final explained = stats.completed.length;
    final today = ref.watch(todayProvider);
    final doneToday = stats.practisedOn(today);
    final inProgress = ref.watch(sessionInProgressProvider).value;
    final opened = JourneyChests.parse(
      ref.watch(journeyChestsSettingProvider).value,
    );
    final chest = JourneyChests.ready(explained, opened);
    final toNext = JourneyChests.toNext(explained);

    // The three steps below today's: the last topics done, or still empty.
    const doneSpots = [Offset(78, 478), Offset(228, 408), Offset(98, 338)];

    return ClipRRect(
      key: const ValueKey('journey-map'),
      borderRadius: BorderRadius.circular(28),
      child: ColoredBox(
        color: const Color(0xFFD6F0E0),
        child: FittedBox(
          fit: BoxFit.fitWidth,
          child: SizedBox(
            width: _width,
            height: _height,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                const Positioned.fill(
                  child: Illustration(_meadow, width: _width, height: _height),
                ),
                // C1, the goal, at the top.
                Positioned(
                  left: 150,
                  top: 16,
                  child: _Float(
                    child: Column(
                      children: [
                        const Illustration(
                          _flag,
                          width: 84,
                          height: 84,
                          semanticLabel: 'C1, the goal',
                        ),
                        const SizedBox(height: 4),
                        _Label(
                          'C1 · Fluent',
                          background: AppColors.ink,
                          color: AppColors.surface,
                        ),
                      ],
                    ),
                  ),
                ),
                // The step after the chest, still locked.
                const Positioned(
                  left: 228,
                  top: 113,
                  child: _Node(
                    color: Color(0xFFC9DDE0),
                    edge: Color(0xFFA9C2C6),
                    icon: Icons.lock_outline_rounded,
                    iconColor: Color(0xFF3F5560),
                    label: 'Locked step',
                  ),
                ),
                // A chest every five topics.
                Positioned(
                  left: 86,
                  top: 168,
                  child: Column(
                    children: [
                      Semantics(
                        button: chest != null,
                        label: chest != null
                            ? 'Open the journey chest: ${JourneyChests.gems} gems'
                            : 'Journey chest, in $toNext topics',
                        excludeSemantics: true,
                        child: GestureDetector(
                          key: const ValueKey('journey-chest'),
                          onTap: chest == null
                              ? null
                              : () => _openChest(context, ref, chest),
                          child: Illustration(
                            Rewards.chest(ready: chest != null),
                            width: 68,
                            height: 68,
                          ),
                        ),
                      ),
                      _Label(
                        chest != null
                            ? 'Open me!'
                            : toNext == 1
                            ? '1 more topic'
                            : '$toNext more topics',
                        background: AppColors.surface,
                        color: AppColors.accentStrong,
                      ),
                    ],
                  ),
                ),
                // Today's step: Lee waits beside it.
                Positioned(
                  left: 192,
                  top: 220,
                  child: _Label(
                    doneToday ? 'Today · done' : 'Today',
                    background: AppColors.surface,
                    color: AppColors.coralStrong,
                  ),
                ),
                // Below the chest's label and left of the first step,
                // so Lee covers neither.
                const Positioned(
                  left: 12,
                  top: 262,
                  child: Lee(size: 80, color: Color(0xFFFCF6F1)),
                ),
                Positioned(
                  left: 212,
                  top: 252,
                  child: Semantics(
                    button: true,
                    label: doneToday
                        ? "Today's topic is done. Roll another"
                        : inProgress != null
                        ? 'Continue your session'
                        : "Roll today's topic",
                    excludeSemantics: true,
                    child: GestureDetector(
                      key: const ValueKey('journey-today'),
                      onTap: () => startOrContinueSession(context, ref),
                      child: _TodayNode(done: doneToday),
                    ),
                  ),
                ),
                for (final (index, spot) in doneSpots.indexed)
                  Positioned(
                    left: spot.dx,
                    top: spot.dy,
                    child: index < explained
                        ? const _Node(
                            color: Color(0xFF2A9DAD),
                            edge: AppColors.primary,
                            icon: Icons.check_rounded,
                            iconColor: AppColors.surface,
                            label: 'Topic done',
                          )
                        : const _Node(
                            color: Color(0xFFEAF5EE),
                            edge: Color(0xFFBFE6CD),
                            icon: Icons.circle_outlined,
                            iconColor: Color(0xFFBFE6CD),
                            label: 'Step to come',
                          ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text, {required this.background, required this.color});

  final String text;
  final Color background;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    height: 26,
    padding: const EdgeInsets.symmetric(horizontal: 10),
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: background,
      borderRadius: BorderRadius.circular(13),
    ),
    child: Text(
      text,
      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: color),
    ),
  );
}

/// A round step of the path, on its darker edge.
class _Node extends StatelessWidget {
  const _Node({
    required this.color,
    required this.edge,
    required this.icon,
    required this.iconColor,
    required this.label,
  });

  final Color color;
  final Color edge;
  final IconData icon;
  final Color iconColor;
  final String label;

  @override
  Widget build(BuildContext context) => Semantics(
    label: label,
    excludeSemantics: true,
    child: Container(
      width: 64,
      height: 64,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        boxShadow: [BoxShadow(color: edge, offset: const Offset(0, 6))],
      ),
      child: Icon(icon, size: 26, color: iconColor),
    ),
  );
}

/// Today's step: peach and pulsing until it is done, then a check.
class _TodayNode extends StatefulWidget {
  const _TodayNode({required this.done});

  final bool done;

  @override
  State<_TodayNode> createState() => _TodayNodeState();
}

class _TodayNodeState extends State<_TodayNode>
    with SingleTickerProviderStateMixin {
  late final _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (motionOn(context) && !widget.done) {
      if (!_pulse.isAnimating) _pulse.repeat();
    } else {
      _pulse.stop();
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const peach = Color(0xFFF07A4A);
    return SizedBox.square(
      dimension: 76,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          if (!widget.done)
            AnimatedBuilder(
              animation: _pulse,
              builder: (context, _) => Transform.scale(
                scale: 0.9 + 0.7 * _pulse.value,
                child: Container(
                  decoration: BoxDecoration(
                    color: peach.withValues(alpha: 0.6 * (1 - _pulse.value)),
                    shape: BoxShape.circle,
                  ),
                ),
              ),
            ),
          Container(
            decoration: BoxDecoration(
              color: widget.done ? const Color(0xFF2A9DAD) : peach,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: widget.done
                      ? AppColors.primary
                      : const Color(0xFFB5603A),
                  offset: const Offset(0, 7),
                ),
              ],
            ),
            child: Center(
              child: Icon(
                widget.done ? Icons.check_rounded : Icons.mic_none_rounded,
                size: 30,
                color: widget.done ? AppColors.surface : AppColors.ink,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// [child] floats gently up and down.
class _Float extends StatefulWidget {
  const _Float({required this.child});

  final Widget child;

  @override
  State<_Float> createState() => _FloatState();
}

class _FloatState extends State<_Float> with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 3),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (motionOn(context)) {
      if (!_controller.isAnimating) _controller.repeat(reverse: true);
    } else {
      _controller.stop();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _controller,
    child: widget.child,
    builder: (context, child) => Transform.translate(
      offset: Offset(0, -7 * Curves.easeInOut.transform(_controller.value)),
      child: child,
    ),
  );
}

/// Every badge: the ones unlocked in colour, the others faded, with what
/// they take.
class BadgesCard extends ConsumerWidget {
  const BadgesCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unlocked = {for (final badge in ref.watch(badgesProvider)) badge.id};
    return Container(
      key: const ValueKey('badges-card'),
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(24),
        boxShadow: AppShadows.card,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Badges',
                  style: TextStyle(
                    fontFamily: displayFontFamily,
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: AppColors.ink,
                  ),
                ),
              ),
              Text(
                '${unlocked.length} / ${LeeraBadge.all.length}',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: AppColors.primary,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          LayoutBuilder(
            builder: (context, box) {
              const gap = 10.0;
              final width = (box.maxWidth - gap * 3) / 4;
              return Wrap(
                spacing: gap,
                runSpacing: 14,
                children: [
                  for (final badge in LeeraBadge.all)
                    SizedBox(
                      width: width,
                      child: Semantics(
                        label: unlocked.contains(badge.id)
                            ? '${badge.name}, unlocked'
                            : '${badge.name}: ${badge.detail}',
                        excludeSemantics: true,
                        child: Column(
                          children: [
                            Opacity(
                              opacity: unlocked.contains(badge.id) ? 1 : 0.3,
                              child: const Illustration(
                                Rewards.badge,
                                width: 44,
                                height: 48,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              badge.name,
                              textAlign: TextAlign.center,
                              maxLines: 2,
                              style: TextStyle(
                                fontSize: 11,
                                height: 1.2,
                                fontWeight: FontWeight.w800,
                                color: unlocked.contains(badge.id)
                                    ? AppColors.ink
                                    : AppColors.textMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}
