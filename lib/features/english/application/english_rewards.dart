import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/settings/settings.dart';
import '../../../core/time/calendar_date.dart';
import '../../../core/time/today.dart';
import '../../../app/theme/illustrations.dart';
import '../data/topic_catalog.dart';
import '../domain/badges.dart';
import '../domain/rewards.dart';
import 'english_idioms.dart';
import 'english_reviews.dart';
import 'english_feedback.dart';
import 'english_sessions.dart';

/// Whether a correction shows its reward screen. Off in tests, which look
/// at the correction itself.
final showRewardsProvider = Provider<bool>((ref) => true);

/// The gems earned and not yet spent.
final gemsProvider = Provider<int>(
  (ref) => parseCount(ref.watch(gemsSettingProvider).value),
);

/// The streak freezes in reserve.
final streakFreezesProvider = Provider<int>(
  (ref) => parseCount(ref.watch(streakFreezesSettingProvider).value),
);

/// The days kept by a freeze.
final frozenDaysProvider = Provider<Set<CalendarDate>>(
  (ref) => parseDays(ref.watch(frozenDaysSettingProvider).value),
);

/// The streak, freezes counted. Null until the sessions are read.
final streakProvider = Provider.autoDispose<int?>((ref) {
  final stats = ref.watch(practiceStatsProvider).value;
  if (stats == null) return null;
  return streakOf(
    practisedOn: stats.practisedOn,
    frozen: ref.watch(frozenDaysProvider),
    today: ref.watch(todayProvider),
  );
});

/// Today's quests, or null until what they count is read.
final questsProvider = Provider.autoDispose<List<QuestProgress>?>((ref) {
  final stats = ref.watch(practiceStatsProvider).value;
  final words = ref.watch(keptWordsProvider).value;
  final gifts = ref.watch(idiomGiftsProvider);
  if (stats == null || words == null || gifts == null) return null;
  final today = ref.watch(todayProvider);
  return questsToday(
    explained: stats.practisedOn(today),
    wordsKept: words
        .where((word) => CalendarDate.ofLocal(word.keptAt) == today)
        .length,
    expressionOpened: gifts.containsKey(today),
    claimed: parseClaimed(ref.watch(questsClaimedSettingProvider).value, today),
  );
});

/// The badges unlocked, in the order they are shown.
final badgesProvider = Provider<List<LeeraBadge>>((ref) {
  final ids = (ref.watch(badgesSettingProvider).value ?? '').split(',').toSet();
  return [
    for (final badge in LeeraBadge.all)
      if (ids.contains(badge.id)) badge,
  ];
});

/// The badges earned by the work done so far, unlocked or not yet.
final badgesEarnedProvider = Provider.autoDispose<List<LeeraBadge>?>((ref) {
  final stats = ref.watch(practiceStatsProvider).value;
  final feedbacks = ref.watch(feedbacksProvider).value;
  final words = ref.watch(keptWordsProvider).value;
  final streak = ref.watch(streakProvider);
  if (stats == null || feedbacks == null || words == null || streak == null) {
    return null;
  }
  final byWorld = <TopicWorld, int>{};
  for (final session in stats.completed) {
    final themes = topicById(session.topicId).themes;
    if (themes.isEmpty) continue;
    final world = TopicWorld.of(themes.first);
    byWorld[world] = (byWorld[world] ?? 0) + 1;
  }
  return badgesEarned(
    corrections: feedbacks.length,
    topicsExplained: stats.completed.length,
    streak: streak,
    wordsKept: words.length,
    topicsByWorld: byWorld,
  );
});

/// What a correction gave: its gems, and the badges it unlocked.
typedef CorrectionReward = ({int gems, List<LeeraBadge> badges});

final rewardActionsProvider = Provider<RewardActions>(
  (ref) => RewardActions(ref.watch(settingsRepositoryProvider)),
);

/// Earning and spending gems, opening chests, buying and using freezes.
class RewardActions {
  RewardActions(this._settings);

  final SettingsRepository _settings;

  Future<String?> _read(String key) => _settings.watch(key).first;

  Future<int> _gems() async => parseCount(await _read(SettingKeys.gems));

  /// Adds [amount] gems.
  Future<void> earn(int amount) async {
    if (amount <= 0) return;
    await _settings.write(SettingKeys.gems, '${await _gems() + amount}');
  }

  /// Spends [amount] gems, if there are enough; false otherwise.
  Future<bool> spend(int amount) async {
    final gems = await _gems();
    if (gems < amount) return false;
    await _settings.write(SettingKeys.gems, '${gems - amount}');
    return true;
  }

  /// The reward for the correction of [sessionId], once: its gems, and the
  /// badges in [earned] not unlocked before. Null when it was given already.
  Future<CorrectionReward?> rewardCorrection({
    required String sessionId,
    required double average,
    required List<LeeraBadge> earned,
  }) async {
    final rewarded = (await _read(SettingKeys.rewardedSessions) ?? '')
        .split(',')
        .where((id) => id.isNotEmpty)
        .toSet();
    if (rewarded.contains(sessionId)) return null;
    await _settings.write(
      SettingKeys.rewardedSessions,
      [...rewarded, sessionId].join(','),
    );
    final gems = gemsForCorrection(average);
    await earn(gems);
    final unlocked = (await _read(SettingKeys.badges) ?? '')
        .split(',')
        .where((id) => id.isNotEmpty)
        .toSet();
    final fresh = [
      for (final badge in earned)
        if (!unlocked.contains(badge.id)) badge,
    ];
    if (fresh.isNotEmpty) {
      await _settings.write(
        SettingKeys.badges,
        [...unlocked, for (final badge in fresh) badge.id].join(','),
      );
    }
    return (gems: gems, badges: fresh);
  }

  /// Opens the journey's chest reached at [milestone] topics: its gems,
  /// once. Returns them, or 0 when it was opened already.
  Future<int> openJourneyChest(int milestone) async {
    final opened = JourneyChests.parse(await _read(SettingKeys.journeyChests));
    if (opened.contains(milestone)) return 0;
    await _settings.write(
      SettingKeys.journeyChests,
      [...opened, milestone].join(','),
    );
    await earn(JourneyChests.gems);
    return JourneyChests.gems;
  }

  /// Opens [quest]'s chest today: its gems, once. Returns them, or 0 when
  /// it was already opened.
  Future<int> claim(Quest quest, CalendarDate today) async {
    final claimed = parseClaimed(await _read(SettingKeys.questsClaimed), today);
    if (claimed.contains(quest)) return 0;
    await _settings.write(
      SettingKeys.questsClaimed,
      encodeClaimed({...claimed, quest}, today),
    );
    await earn(quest.gems);
    return quest.gems;
  }

  /// Buys a freeze with gems; false when there are too few gems or the
  /// reserve is full.
  Future<bool> buyFreeze() async {
    final freezes = parseCount(await _read(SettingKeys.streakFreezes));
    if (freezes >= GemPrices.maxFreezes) return false;
    if (!await spend(GemPrices.freeze)) return false;
    await _settings.write(SettingKeys.streakFreezes, '${freezes + 1}');
    return true;
  }

  /// Uses freezes on the days just missed, if that keeps the streak.
  /// Returns the days kept.
  Future<List<CalendarDate>> applyFreezes({
    required bool Function(CalendarDate) practisedOn,
    required CalendarDate today,
  }) async {
    final freezes = parseCount(await _read(SettingKeys.streakFreezes));
    final frozen = parseDays(await _read(SettingKeys.frozenDays));
    final days = daysToFreeze(
      practisedOn: practisedOn,
      frozen: frozen,
      freezes: freezes,
      today: today,
    );
    if (days.isEmpty) return days;
    await _settings.write(
      SettingKeys.frozenDays,
      encodeDays({...frozen, ...days}),
    );
    await _settings.write(
      SettingKeys.streakFreezes,
      '${freezes - days.length}',
    );
    return days;
  }
}
