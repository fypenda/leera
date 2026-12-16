import 'package:flutter_test/flutter_test.dart';
import 'package:leera/app/theme/illustrations.dart';
import 'package:leera/features/english/domain/badges.dart';

void main() {
  test('badges are earned by the work done', () {
    expect(
      badgesEarned(
        corrections: 0,
        topicsExplained: 0,
        streak: 0,
        wordsKept: 0,
        topicsByWorld: const {},
      ),
      isEmpty,
    );
    final earned = badgesEarned(
      corrections: 3,
      topicsExplained: 10,
      streak: 7,
      wordsKept: 30,
      topicsByWorld: const {TopicWorld.nature: 3, TopicWorld.history: 2},
    );
    expect(
      [for (final b in earned) b.name],
      [
        'First steps',
        'On fire',
        'Word keeper',
        'Ten topics',
        'Nature Explorer',
      ],
    );
  });

  test('every badge is found by its id', () {
    for (final badge in LeeraBadge.all) {
      expect(LeeraBadge.byId(badge.id)?.name, badge.name);
    }
    expect(LeeraBadge.byId('nope'), isNull);
  });

  test('a correction gives more gems for a better score', () {
    expect(gemsForCorrection(0), 50);
    expect(gemsForCorrection(7.5), 125);
    expect(gemsForCorrection(10), 150);
    expect(gemsForCorrection(12), 150);
  });

  test('every theme belongs to a world', () {
    expect(TopicWorld.of('Environment'), TopicWorld.nature);
    expect(TopicWorld.of('Space'), TopicWorld.science);
    expect(TopicWorld.of('Unknown'), TopicWorld.society);
  });
}
