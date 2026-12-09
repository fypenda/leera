import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:leera/core/motion/leera_drop.dart';

Widget _still(Widget child) => MaterialApp(
  home: MediaQuery(
    data: const MediaQueryData(disableAnimations: true),
    child: Center(child: child),
  ),
);

void main() {
  testWidgets('the drop draws in every mood, still without motion', (
    tester,
  ) async {
    for (final mood in DropMood.values) {
      await tester.pumpWidget(
        _still(LeeraDrop(mood: mood, level: 0.6, entrance: true)),
      );
      await tester.pumpAndSettle();
      expect(find.byType(LeeraDrop), findsOneWidget);
    }
    expect(tester.getSize(find.byType(LeeraDrop)).width, 120);
    expect(find.bySemanticsLabel("Leera's drop, smiling"), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a nod changes nothing but the drawing', (tester) async {
    await tester.pumpWidget(_still(const LeeraDrop(size: 60)));
    await tester.pumpWidget(_still(const LeeraDrop(size: 60, nods: 1)));
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byType(LeeraDrop)), const Size(60, 55));
    expect(tester.takeException(), isNull);
  });
}
