import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:leera/features/english/domain/badges.dart';
import 'package:leera/features/english/presentation/reward_screen.dart';

void main() {
  testWidgets('the reward shows the score, gems, streak, words and badge', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        // Above the navigator, so the reward's own route has no looping
        // motion either: around `home` only, it would not reach it.
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: true),
          child: child!,
        ),
        home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => showRewardScreen(
                  context,
                  score: 7.5,
                  topic: 'Why bees matter',
                  gems: 125,
                  streak: 13,
                  newWords: 2,
                  badge: LeeraBadge.firstSteps,
                ),
                child: const Text('open'),
              ),
            ),
          ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.text('Great work!'), findsOneWidget);
    expect(find.textContaining('7.5 / 10', findRichText: true), findsOneWidget);
    expect(find.text('+125'), findsOneWidget);
    expect(find.text('13 days'), findsOneWidget);
    expect(find.text('+2'), findsOneWidget);
    expect(find.text('First steps'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('reward-continue')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('reward-screen')), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
