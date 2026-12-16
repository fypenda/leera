import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:leera/core/settings/settings.dart';
import 'package:leera/features/english/presentation/today_rewards.dart';

import '../../support/pump_app.dart';

Finder _key(String key) => find.byKey(ValueKey(key));

Future<void> _tap(WidgetTester tester, Finder target) async {
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await settle(tester);
}

void main() {
  test('gems read with thousands', () {
    expect(formatGems(0), '0');
    expect(formatGems(980), '980');
    expect(formatGems(1240), '1,240');
    expect(formatGems(1234567), '1,234,567');
  });

  appTest('Today shows the quests, the worlds and the gems', (tester) async {
    await pumpEnglishApp(tester, iPhonePortrait);

    expect(_key('home-streak'), findsOneWidget);
    expect(_key('home-gems'), findsOneWidget);
    await tester.ensureVisible(_key('daily-quests'));
    expect(find.text('Explain one topic'), findsOneWidget);
    expect(find.text('Keep 3 new words'), findsOneWidget);
    await tester.ensureVisible(_key('home-worlds'));
    expect(find.text('Explore worlds'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  appTest('gems buy a streak freeze', (tester) async {
    final container = await pumpEnglishApp(tester, iPhonePortrait);
    final settings = container.read(settingsRepositoryProvider);
    await runInApp(tester, () => settings.write(SettingKeys.gems, '150'));
    await settle(tester);

    await _tap(tester, _key('home-gems'));
    expect(find.text('150 gems'), findsOneWidget);
    await tester.tap(_key('buy-freeze'));
    // Buying reads and writes the settings a few times: wait for the new
    // balance rather than a single turn.
    await pumpUntil(tester, find.text('50 gems'));
    expect(
      await runInApp(
        tester,
        () => settings.watch(SettingKeys.streakFreezes).first,
      ),
      '1',
    );
    // Too few gems left for another.
    expect(tester.widget<FilledButton>(_key('buy-freeze')).onPressed, isNull);
  });
}
