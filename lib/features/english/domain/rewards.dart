import '../../../core/time/calendar_date.dart';

// Gems, the daily quests and the streak freezes. Gems are earned by doing
// the work (a quest's chest, a correction) and spent on what helps keep
// going: another roll of the topic, or a freeze that keeps the streak over
// a day missed. Everything here is worked out from what is stored; nothing
// is sent anywhere.

/// What gems buy.
abstract final class GemPrices {
  /// Another roll of the topic, once the free one is used.
  static const reroll = 30;

  /// A freeze, that keeps the streak over a day without practice.
  static const freeze = 100;

  /// The most freezes kept in reserve.
  static const maxFreezes = 2;
}

/// The three quests of each day, and the gems in their chests.
enum Quest {
  explainTopic('Explain one topic', 1, 20),
  keepWords('Keep 3 new words', 3, 15),
  openExpression("Open today's expression", 1, 10);

  const Quest(this.label, this.target, this.gems);

  final String label;

  /// How much it takes: 1 topic, 3 words, 1 expression.
  final int target;

  /// The gems in its chest.
  final int gems;
}

/// How far a quest is today.
class QuestProgress {
  const QuestProgress({
    required this.quest,
    required this.done,
    required this.claimed,
  });

  final Quest quest;

  /// How much is done, up to the target.
  final int done;

  /// Whether its chest was opened today.
  final bool claimed;

  bool get complete => done >= quest.target;
  double get fraction => (done / quest.target).clamp(0.0, 1.0);

  /// "2/3", or "Done".
  String get count => complete ? 'Done' : '$done/${quest.target}';
}

/// The quests' progress today, from what was done today.
List<QuestProgress> questsToday({
  required bool explained,
  required int wordsKept,
  required bool expressionOpened,
  required Set<Quest> claimed,
}) => [
  for (final quest in Quest.values)
    QuestProgress(
      quest: quest,
      done: switch (quest) {
        Quest.explainTopic => explained ? 1 : 0,
        Quest.keepWords => wordsKept.clamp(0, quest.target),
        Quest.openExpression => expressionOpened ? 1 : 0,
      },
      claimed: claimed.contains(quest),
    ),
];

/// The chests opened, as stored: `2026-12-12:explainTopic,keepWords`. Only
/// today's count: the quests start again each day.
Set<Quest> parseClaimed(String? stored, CalendarDate today) {
  final parts = (stored ?? '').split(':');
  if (parts.length != 2 || parts[0] != today.toIso8601()) return {};
  return {
    for (final name in parts[1].split(','))
      for (final quest in Quest.values)
        if (quest.name == name) quest,
  };
}

String encodeClaimed(Set<Quest> claimed, CalendarDate today) =>
    '${today.toIso8601()}:${[for (final q in claimed) q.name].join(',')}';

/// A count stored as text: gems, freezes. Zero when there is none.
int parseCount(String? stored) => int.tryParse(stored ?? '') ?? 0;

/// Days stored as `YYYY-MM-DD`, comma separated.
Set<CalendarDate> parseDays(String? stored) {
  final days = <CalendarDate>{};
  for (final part in (stored ?? '').split(',')) {
    if (part.isEmpty) continue;
    try {
      days.add(CalendarDate.parse(part));
    } on FormatException {
      continue;
    } on ArgumentError {
      continue;
    }
  }
  return days;
}

String encodeDays(Iterable<CalendarDate> days) =>
    ([...days]..sort((a, b) => a.compareTo(b)))
        .map((day) => day.toIso8601())
        .join(',');

/// Consecutive days practised or kept by a freeze, up to today. A streak
/// that reached yesterday still counts until today is over.
int streakOf({
  required bool Function(CalendarDate) practisedOn,
  required Set<CalendarDate> frozen,
  required CalendarDate today,
}) {
  bool kept(CalendarDate day) => practisedOn(day) || frozen.contains(day);
  var day = kept(today) ? today : today.addDays(-1);
  var days = 0;
  while (kept(day)) {
    days++;
    day = day.addDays(-1);
  }
  return days;
}

/// The days missed just before today that freezes should keep, if there
/// are enough freezes to bridge the gap back to a streak. Empty when there
/// is nothing to keep, or too few freezes.
List<CalendarDate> daysToFreeze({
  required bool Function(CalendarDate) practisedOn,
  required Set<CalendarDate> frozen,
  required int freezes,
  required CalendarDate today,
}) {
  if (freezes <= 0) return const [];
  bool kept(CalendarDate day) => practisedOn(day) || frozen.contains(day);
  final missed = <CalendarDate>[];
  var day = today.addDays(-1);
  while (!kept(day) && missed.length <= freezes) {
    missed.add(day);
    day = day.addDays(-1);
  }
  // Too long a gap, or nothing before it to keep.
  if (missed.isEmpty || missed.length > freezes || !kept(day)) {
    return const [];
  }
  return missed;
}

/// The journey's chests: one every [every] topics explained.
abstract final class JourneyChests {
  static const every = 5;
  static const gems = 50;

  /// The chest that can be opened now, as the topics counted at it, or
  /// null when none is waiting.
  static int? ready(int explained, Set<int> opened) {
    final milestone = explained ~/ every * every;
    if (milestone < every || opened.contains(milestone)) return null;
    return milestone;
  }

  /// Topics still to explain before the next chest.
  static int toNext(int explained) => every - explained % every;

  static Set<int> parse(String? stored) => {
    for (final part in (stored ?? '').split(','))
      if (int.tryParse(part) case final count?) count,
  };
}
