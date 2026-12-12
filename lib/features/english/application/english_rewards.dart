import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/settings/settings.dart';
import '../../../core/time/calendar_date.dart';
import '../../../core/time/today.dart';
import '../domain/rewards.dart';
import 'english_idioms.dart';
import 'english_reviews.dart';
import 'english_sessions.dart';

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
