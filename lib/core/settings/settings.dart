import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../database/app_database.dart';
import '../database/database_provider.dart';

/// Small settings kept on this device, by key.
abstract interface class SettingsRepository {
  Stream<String?> watch(String key);

  /// Stores [value] under [key], replacing what was there.
  Future<void> write(String key, String value);
}

class DriftSettingsRepository implements SettingsRepository {
  DriftSettingsRepository(this._db);

  final AppDatabase _db;

  @override
  Stream<String?> watch(String key) =>
      (_db.select(_db.appSettings)..where((row) => row.key.equals(key)))
          .watchSingleOrNull()
          .map((row) => row?.value);

  @override
  Future<void> write(String key, String value) => _db
      .into(_db.appSettings)
      .insertOnConflictUpdate(
        AppSettingsCompanion.insert(key: key, value: value),
      );
}

final settingsRepositoryProvider = Provider<SettingsRepository>(
  (ref) => DriftSettingsRepository(ref.watch(appDatabaseProvider)),
);

/// The keys of the settings, in one place.
abstract final class SettingKeys {
  /// "done" once the welcome has been gone through.
  static const welcome = 'welcome';

  /// The level the person gave in the welcome, one of the CEFR levels.
  static const selfAssessedLevel = 'self_assessed_level';

  /// Why they learn: the name of a `LearnerGoal`.
  static const goal = 'goal';

  /// Their first language, in English ("French").
  static const firstLanguage = 'first_language';

  /// How much time they gave, before practice days: the name of a
  /// `StudyPace`. Read, never written any more.
  static const studyPace = 'study_pace';

  /// Their week: minutes a day and practice days, as `WeeklyPlan.encode`.
  static const weeklyPlan = 'weekly_plan';

  /// "yes" when Today should roll the first topic as it opens: the welcome
  /// ended on "Roll my first topic".
  static const rollOnArrival = 'roll_on_arrival';

  /// The expressions of the day opened, as `encodeGifts` writes them.
  static const idiomGifts = 'idiom_gifts';

  /// The talks whose expressions were kept: `id@YYYY-MM-DD`, comma
  /// separated.
  static const videoWords = 'video_words';

  /// The gems earned and not yet spent, as a number.
  static const gems = 'gems';

  /// Today's quest chests opened, as `encodeClaimed` writes them.
  static const questsClaimed = 'quests_claimed';

  /// The streak freezes in reserve, as a number.
  static const streakFreezes = 'streak_freezes';

  /// The days kept by a freeze, `YYYY-MM-DD`, comma separated.
  static const frozenDays = 'frozen_days';

  /// The journey's chests opened: the sessions counted at each, comma
  /// separated (5,10…).
  static const journeyChests = 'journey_chests';

  /// The badges unlocked: their ids, comma separated.
  static const badges = 'badges';

  /// The sessions whose correction gave its gems: ids, comma separated.
  static const rewardedSessions = 'rewarded_sessions';

  /// The days a review round was finished, `YYYY-MM-DD`, comma separated.
  static const reviewDays = 'review_days';
}

/// Whether the welcome has been gone through on this device.
final welcomeDoneProvider = StreamProvider<bool>(
  (ref) => ref
      .watch(settingsRepositoryProvider)
      .watch(SettingKeys.welcome)
      .map((value) => value == 'done'),
);

/// The level the person gave in the welcome, or null.
final selfAssessedLevelProvider = StreamProvider<String?>(
  (ref) => ref
      .watch(settingsRepositoryProvider)
      .watch(SettingKeys.selfAssessedLevel),
);

/// Why the person learns, as stored (the name of a `LearnerGoal`), or null.
final goalSettingProvider = StreamProvider<String?>(
  (ref) => ref.watch(settingsRepositoryProvider).watch(SettingKeys.goal),
);

/// The person's first language, or null.
final firstLanguageProvider = StreamProvider<String?>(
  (ref) =>
      ref.watch(settingsRepositoryProvider).watch(SettingKeys.firstLanguage),
);

/// How much time the person gives, as stored (the name of a `StudyPace`).
final studyPaceSettingProvider = StreamProvider<String?>(
  (ref) => ref.watch(settingsRepositoryProvider).watch(SettingKeys.studyPace),
);

/// The days a review round was finished, as stored.
final reviewDaysSettingProvider = StreamProvider<String?>(
  (ref) => ref.watch(settingsRepositoryProvider).watch(SettingKeys.reviewDays),
);

/// The week the person set, as stored.
final weeklyPlanSettingProvider = StreamProvider<String?>(
  (ref) => ref.watch(settingsRepositoryProvider).watch(SettingKeys.weeklyPlan),
);

/// Whether Today should roll the first topic as it opens.
final rollOnArrivalProvider = StreamProvider<bool>(
  (ref) => ref
      .watch(settingsRepositoryProvider)
      .watch(SettingKeys.rollOnArrival)
      .map((value) => value == 'yes'),
);

/// The expressions of the day opened, as stored.
final idiomGiftsSettingProvider = StreamProvider<String?>(
  (ref) => ref.watch(settingsRepositoryProvider).watch(SettingKeys.idiomGifts),
);

/// The talks whose expressions were kept, as stored.
final videoWordsSettingProvider = StreamProvider<String?>(
  (ref) => ref.watch(settingsRepositoryProvider).watch(SettingKeys.videoWords),
);

/// The gems, as stored.
final gemsSettingProvider = StreamProvider<String?>(
  (ref) => ref.watch(settingsRepositoryProvider).watch(SettingKeys.gems),
);

/// Today's quest chests opened, as stored.
final questsClaimedSettingProvider = StreamProvider<String?>(
  (ref) =>
      ref.watch(settingsRepositoryProvider).watch(SettingKeys.questsClaimed),
);

/// The streak freezes in reserve, as stored.
final streakFreezesSettingProvider = StreamProvider<String?>(
  (ref) =>
      ref.watch(settingsRepositoryProvider).watch(SettingKeys.streakFreezes),
);

/// The days kept by a freeze, as stored.
final frozenDaysSettingProvider = StreamProvider<String?>(
  (ref) => ref.watch(settingsRepositoryProvider).watch(SettingKeys.frozenDays),
);

/// The badges unlocked, as stored.
final badgesSettingProvider = StreamProvider<String?>(
  (ref) => ref.watch(settingsRepositoryProvider).watch(SettingKeys.badges),
);

/// The journey's chests opened, as stored.
final journeyChestsSettingProvider = StreamProvider<String?>(
  (ref) =>
      ref.watch(settingsRepositoryProvider).watch(SettingKeys.journeyChests),
);
