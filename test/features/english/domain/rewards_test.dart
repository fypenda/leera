import 'package:flutter_test/flutter_test.dart';
import 'package:leera/core/time/calendar_date.dart';
import 'package:leera/features/english/domain/rewards.dart';

void main() {
  final today = CalendarDate(2026, 12, 12);

  test('the quests count what was done today', () {
    final quests = questsToday(
      explained: true,
      wordsKept: 7,
      expressionOpened: false,
      claimed: {Quest.explainTopic},
    );
    expect([for (final q in quests) q.count], ['Done', 'Done', '0/1']);
    expect(quests.first.claimed, isTrue);
    expect(quests[1].fraction, 1);
    expect(quests[2].complete, isFalse);
  });

  test('chests opened count only today', () {
    final stored = encodeClaimed({Quest.keepWords}, today);
    expect(parseClaimed(stored, today), {Quest.keepWords});
    expect(parseClaimed(stored, today.addDays(1)), isEmpty);
    expect(parseClaimed('garbage', today), isEmpty);
  });

  test('a freeze counts in the streak', () {
    final practised = {today.addDays(-3), today.addDays(-2), today};
    bool on(CalendarDate day) => practised.contains(day);
    expect(streakOf(practisedOn: on, frozen: const {}, today: today), 1);
    expect(
      streakOf(practisedOn: on, frozen: {today.addDays(-1)}, today: today),
      4,
    );
  });

  test('freezes keep a short gap, never a long one', () {
    final practised = {today.addDays(-4), today.addDays(-3)};
    bool on(CalendarDate day) => practised.contains(day);
    // Two days missed, two freezes: both kept.
    expect(
      daysToFreeze(practisedOn: on, frozen: const {}, freezes: 2, today: today),
      [today.addDays(-1), today.addDays(-2)],
    );
    // One freeze is not enough for two days.
    expect(
      daysToFreeze(practisedOn: on, frozen: const {}, freezes: 1, today: today),
      isEmpty,
    );
    // Nothing missed yesterday: nothing to keep.
    expect(
      daysToFreeze(
        practisedOn: (day) => day == today.addDays(-1),
        frozen: const {},
        freezes: 2,
        today: today,
      ),
      isEmpty,
    );
    // No streak to keep at all.
    expect(
      daysToFreeze(
        practisedOn: (_) => false,
        frozen: const {},
        freezes: 2,
        today: today,
      ),
      isEmpty,
    );
  });

  test('days and counts are stored as text', () {
    final days = {today, today.addDays(-2)};
    expect(encodeDays(days), '2026-12-10,2026-12-12');
    expect(parseDays(encodeDays(days)), days);
    expect(parseCount('120'), 120);
    expect(parseCount(null), 0);
    expect(parseCount('x'), 0);
  });

  test('a journey chest waits every five topics, opened once', () {
    expect(JourneyChests.ready(4, const {}), isNull);
    expect(JourneyChests.ready(5, const {}), 5);
    expect(JourneyChests.ready(7, const {}), 5);
    expect(JourneyChests.ready(7, const {5}), isNull);
    expect(JourneyChests.ready(10, const {5}), 10);
    expect(JourneyChests.toNext(7), 3);
    expect(JourneyChests.toNext(10), 5);
    expect(JourneyChests.parse('5,10,x'), {5, 10});
  });
}
