import '../../../app/theme/illustrations.dart';

// The badges: milestones of the work done, unlocked once and kept.

/// A badge: its id, as stored, and its name.
class LeeraBadge {
  const LeeraBadge(this.id, this.name, this.detail);

  final String id;
  final String name;

  /// What it took.
  final String detail;

  static const firstSteps = LeeraBadge(
    'first-steps',
    'First steps',
    'Your first correction',
  );
  static const onFire = LeeraBadge(
    'on-fire',
    'On fire',
    'A 7-day streak',
  );
  static const wordKeeper = LeeraBadge(
    'word-keeper',
    'Word keeper',
    '25 words kept',
  );
  static const tenTopics = LeeraBadge(
    'ten-topics',
    'Ten topics',
    'Ten topics explained',
  );

  /// The badge for three topics explained in [world].
  static LeeraBadge explorer(TopicWorld world) => LeeraBadge(
    'explorer-${world.name}',
    '${world.label} Explorer',
    'Three topics in ${world.label}',
  );

  /// Every badge there is, in the order they are shown.
  static List<LeeraBadge> get all => [
    firstSteps,
    onFire,
    wordKeeper,
    tenTopics,
    for (final world in TopicWorld.values) explorer(world),
  ];

  static LeeraBadge? byId(String id) {
    for (final badge in all) {
      if (badge.id == id) return badge;
    }
    return null;
  }
}

/// The badges earned by what was done, in [LeeraBadge.all]'s order.
List<LeeraBadge> badgesEarned({
  required int corrections,
  required int topicsExplained,
  required int streak,
  required int wordsKept,
  required Map<TopicWorld, int> topicsByWorld,
}) => [
  for (final badge in LeeraBadge.all)
    if (switch (badge.id) {
      'first-steps' => corrections >= 1,
      'on-fire' => streak >= 7,
      'word-keeper' => wordsKept >= 25,
      'ten-topics' => topicsExplained >= 10,
      _ => TopicWorld.values.any(
        (world) =>
            badge.id == 'explorer-${world.name}' &&
            (topicsByWorld[world] ?? 0) >= 3,
      ),
    })
      badge,
];

/// The gems a correction gives: 50, and 10 for each point of the average.
int gemsForCorrection(double average) =>
    50 + (average.clamp(0, 10) * 10).round();
