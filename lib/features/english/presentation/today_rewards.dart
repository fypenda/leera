import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_theme.dart';
import '../../../app/theme/illustrations.dart';
import '../../../core/motion/motion.dart';
import '../../../core/settings/settings.dart';
import '../../../core/time/clock.dart';
import '../../../core/time/today.dart';
import '../application/english_rewards.dart';
import '../application/english_sessions.dart';
import '../application/english_themes.dart';
import '../domain/rewards.dart';
import '../english_routes.dart';

// The redesign's rewards on Today: the streak and gems at the top, the
// daily quests and their chests, the topic worlds, and the gems' shop.

/// A white pill with a drawing and a number: the streak, the gems.
class _Counter extends StatelessWidget {
  const _Counter({
    super.key,
    required this.svg,
    required this.value,
    required this.color,
    required this.label,
    this.onTap,
  });

  final String svg;
  final String value;
  final Color color;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: onTap != null,
    label: label,
    excludeSemantics: true,
    child: Material(
      color: AppColors.surface,
      elevation: 3,
      shadowColor: AppShadows.materialColor,
      surfaceTintColor: Colors.transparent,
      shape: const StadiumBorder(),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Container(
          height: 38,
          padding: const EdgeInsets.fromLTRB(8, 0, 12, 0),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Illustration(svg, width: 22, height: 22),
              const SizedBox(width: 4),
              Text(
                value,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// The streak and the gems, side by side; the gems open their shop.
class StreakAndGems extends ConsumerWidget {
  const StreakAndGems({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final streak = ref.watch(streakProvider) ?? 0;
    final gems = ref.watch(gemsProvider);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _Counter(
          key: const ValueKey('home-streak'),
          svg: Rewards.flame,
          value: '$streak',
          color: AppColors.coralStrong,
          label: streak == 1 ? '1-day streak' : '$streak-day streak',
        ),
        const SizedBox(width: AppSpacing.sm),
        _Counter(
          key: const ValueKey('home-gems'),
          svg: Rewards.gem,
          value: formatGems(gems),
          color: AppColors.primary,
          label: '$gems gems. Open the shop',
          onTap: () => showGemShop(context),
        ),
      ],
    );
  }
}

/// 1240 as "1,240".
String formatGems(int gems) {
  final digits = '$gems';
  final out = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) out.write(',');
    out.write(digits[i]);
  }
  return out.toString();
}

/// Today's three quests, each with a chest that opens once it is done.
class DailyQuestsCard extends ConsumerWidget {
  const DailyQuestsCard({super.key});

  static const _looks = {
    Quest.explainTopic: (
      Icons.lightbulb_outline_rounded,
      Color(0xFFFFF1CC),
      Color(0xFF7A5300),
      Color(0xFFFFC857),
    ),
    Quest.keepWords: (
      Icons.bookmark_outline_rounded,
      AppColors.primarySoft,
      AppColors.primary,
      Color(0xFF2A9DAD),
    ),
    Quest.openExpression: (
      Icons.card_giftcard_rounded,
      AppColors.accentSoft,
      AppColors.accentStrong,
      Color(0xFFF07A4A),
    ),
  };

  Future<void> _open(
    BuildContext context,
    WidgetRef ref,
    QuestProgress progress,
  ) async {
    if (!progress.complete || progress.claimed) return;
    final gems = await ref
        .read(rewardActionsProvider)
        .claim(progress.quest, ref.read(todayProvider));
    if (gems <= 0 || !context.mounted) return;
    Haptics.success();
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text('+$gems gems from the chest')));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final quests = ref.watch(questsProvider);
    if (quests == null) return const SizedBox.shrink();
    final left = 24 - ref.watch(clockProvider)().toLocal().hour;

    return Container(
      key: const ValueKey('daily-quests'),
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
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
                  'Daily quests',
                  style: TextStyle(
                    fontFamily: displayFontFamily,
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: AppColors.ink,
                  ),
                ),
              ),
              Text(
                'Resets in ${left}h',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textMuted,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm + 2),
          for (final progress in quests)
            if (_looks[progress.quest]
                case (final icon, final tint, final ink, final bar)?)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: tint,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(icon, size: 20, color: ink),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  progress.quest.label,
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.ink,
                                  ),
                                ),
                              ),
                              Text(
                                progress.count,
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textMuted,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 5),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(4),
                            child: GrowTo(
                              value: progress.fraction,
                              builder: (value) => LinearProgressIndicator(
                                value: value,
                                minHeight: 8,
                                color: bar,
                                backgroundColor: AppColors.surfaceMuted,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    _Chest(
                      key: ValueKey('chest-${progress.quest.name}'),
                      progress: progress,
                      onOpen: () => _open(context, ref, progress),
                    ),
                  ],
                ),
              ),
        ],
      ),
    );
  }
}

/// A quest's chest: grey until the quest is done, then gold and wiggling,
/// then open and empty once its gems are taken.
class _Chest extends StatelessWidget {
  const _Chest({super.key, required this.progress, required this.onOpen});

  final QuestProgress progress;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final ready = progress.complete && !progress.claimed;
    final svg = progress.claimed
        ? Rewards.chestOpen
        : Rewards.chest(ready: progress.complete);
    return Semantics(
      button: ready,
      label: progress.claimed
          ? 'Chest opened'
          : ready
          ? 'Open the chest: ${progress.quest.gems} gems'
          : 'Chest, locked until the quest is done',
      excludeSemantics: true,
      child: GestureDetector(
        onTap: ready ? onOpen : null,
        child: ready
            ? _Wiggle(child: Illustration(svg, width: 34, height: 34))
            : Illustration(svg, width: 30, height: 30),
      ),
    );
  }
}

/// [child] gives a little shake every couple of seconds.
class _Wiggle extends StatefulWidget {
  const _Wiggle({required this.child});

  final Widget child;

  @override
  State<_Wiggle> createState() => _WiggleState();
}

class _WiggleState extends State<_Wiggle> with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2200),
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

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _controller,
    child: widget.child,
    builder: (context, child) {
      final t = _controller.value;
      // A quick shake in the first quarter, then still.
      final angle = t < 0.25
          ? 0.18 * (1 - t / 0.25) * math.sin(t / 0.25 * 4 * math.pi)
          : 0.0;
      return Transform.rotate(angle: angle, child: child);
    },
  );
}

/// The topic worlds, a row to scroll sideways: the liked themes first.
class ExploreWorldsRow extends ConsumerWidget {
  const ExploreWorldsRow({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final liked = ref.watch(preferredThemesProvider).value ?? const {};
    final themes =
        [for (final (theme, _) in ref.watch(catalogThemesProvider)) theme]
          ..sort(
            (a, b) => (liked.contains(b) ? 1 : 0) - (liked.contains(a) ? 1 : 0),
          );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            const Expanded(
              child: Text(
                'Explore worlds',
                style: TextStyle(
                  fontFamily: displayFontFamily,
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                  color: AppColors.ink,
                ),
              ),
            ),
            TextButton(
              key: const ValueKey('home-see-all'),
              onPressed: () => context.goNamed(exploreRouteName),
              child: const Text('See all'),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.xs),
        SizedBox(
          height: 112,
          child: ListView.separated(
            key: const ValueKey('home-worlds'),
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.none,
            itemCount: themes.length,
            separatorBuilder: (_, _) => const SizedBox(width: 10),
            itemBuilder: (context, index) {
              final theme = themes[index];
              return Material(
                color: ThemeArt.background(theme),
                borderRadius: BorderRadius.circular(20),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  key: ValueKey('home-world-$theme'),
                  onTap: () => context.goNamed(
                    exploreThemeRouteName,
                    pathParameters: {exploreThemeParameter: theme},
                  ),
                  child: SizedBox(
                    width: 120,
                    child: Stack(
                      children: [
                        Positioned(
                          right: 10,
                          top: 10,
                          child: Illustration(
                            ThemeArt.svg(theme),
                            width: 52,
                            height: 52,
                          ),
                        ),
                        Positioned(
                          left: 12,
                          right: 8,
                          bottom: 10,
                          child: Text(
                            theme,
                            maxLines: 2,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                              height: 1.15,
                              color: AppColors.ink,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

/// The gems' shop: what they are, how to earn them, what they buy.
Future<void> showGemShop(BuildContext context) => showModalBottomSheet<void>(
  context: context,
  useRootNavigator: true,
  isScrollControlled: true,
  backgroundColor: AppColors.background,
  shape: const RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
  ),
  builder: (_) => const _GemShop(),
);

class _GemShop extends ConsumerStatefulWidget {
  const _GemShop();

  @override
  ConsumerState<_GemShop> createState() => _GemShopState();
}

class _GemShopState extends ConsumerState<_GemShop> {
  var _buying = false;

  Future<void> _buyFreeze() async {
    setState(() => _buying = true);
    final bought = await ref.read(rewardActionsProvider).buyFreeze();
    if (!mounted) return;
    setState(() => _buying = false);
    if (bought) Haptics.success();
  }

  @override
  Widget build(BuildContext context) {
    final gems = ref.watch(gemsProvider);
    final freezes = ref.watch(streakFreezesProvider);
    final full = freezes >= GemPrices.maxFreezes;
    final canBuy = !full && gems >= GemPrices.freeze && !_buying;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 12, 24, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 5,
                decoration: BoxDecoration(
                  color: AppColors.surfaceMuted,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            Row(
              children: [
                const Illustration(Rewards.gem, width: 40, height: 40),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Text(
                    '${formatGems(gems)} gems',
                    key: const ValueKey('shop-gems'),
                    style: const TextStyle(
                      fontFamily: displayFontFamily,
                      fontSize: 28,
                      fontWeight: FontWeight.w800,
                      color: AppColors.ink,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            const Text(
              'Earn them by opening the chests of your daily quests, and '
              'with each correction. Spend them to keep going.',
              style: TextStyle(
                fontSize: 14,
                height: 1.45,
                color: AppColors.textMuted,
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            _ShopItem(
              svg: Rewards.freeze,
              title: 'Streak freeze',
              detail: full
                  ? 'You have $freezes, the most you can keep. One keeps '
                        'your streak on a day you miss.'
                  : 'Keeps your streak on a day you miss. You have '
                        '$freezes of ${GemPrices.maxFreezes}.',
              price: GemPrices.freeze,
              buttonKey: const ValueKey('buy-freeze'),
              onBuy: canBuy ? _buyFreeze : null,
            ),
            const SizedBox(height: AppSpacing.md),
            const _ShopItem(
              svg: Rewards.gem,
              title: 'Another roll',
              detail:
                  'One roll of the topic is free each session. Another one '
                  'costs gems, on the topic page.',
              price: GemPrices.reroll,
            ),
          ],
        ),
      ),
    );
  }
}

class _ShopItem extends StatelessWidget {
  const _ShopItem({
    required this.svg,
    required this.title,
    required this.detail,
    required this.price,
    this.buttonKey,
    this.onBuy,
  });

  final String svg;
  final String title;
  final String detail;
  final int price;
  final Key? buttonKey;

  /// Null when it cannot be bought here, or not now.
  final VoidCallback? onBuy;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(20),
      boxShadow: AppShadows.card,
    ),
    child: Row(
      children: [
        Illustration(svg, width: 40, height: 40),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: AppColors.ink,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                detail,
                style: const TextStyle(
                  fontSize: 13,
                  height: 1.35,
                  color: AppColors.textMuted,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        if (buttonKey != null)
          FilledButton(
            key: buttonKey,
            onPressed: onBuy,
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.ink,
              foregroundColor: AppColors.surface,
              shape: const StadiumBorder(),
              padding: const EdgeInsets.symmetric(horizontal: 14),
            ),
            child: Text('$price'),
          )
        else
          Text(
            '$price',
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: AppColors.primary,
            ),
          ),
      ],
    ),
  );
}

/// Uses freezes, once the sessions are read, on the days just missed that
/// they can keep; says so. Draws nothing.
class FreezeKeeper extends ConsumerStatefulWidget {
  const FreezeKeeper({super.key});

  @override
  ConsumerState<FreezeKeeper> createState() => _FreezeKeeperState();
}

class _FreezeKeeperState extends ConsumerState<FreezeKeeper> {
  var _done = false;

  @override
  Widget build(BuildContext context) {
    final stats = ref.watch(practiceStatsProvider).value;
    final freezes = ref.watch(streakFreezesSettingProvider);
    if (!_done && stats != null && freezes.hasValue) {
      _done = true;
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        try {
          final kept = await ref
              .read(rewardActionsProvider)
              .applyFreezes(
                practisedOn: stats.practisedOn,
                today: ref.read(todayProvider),
              );
          if (kept.isNotEmpty && context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  kept.length == 1
                      ? 'A freeze kept your streak yesterday.'
                      : '${kept.length} freezes kept your streak.',
                ),
              ),
            );
          }
        } on Object catch (e) {
          debugPrint('Using a freeze failed: $e');
        }
      });
    }
    return const SizedBox.shrink();
  }
}
