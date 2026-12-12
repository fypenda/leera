import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:leera/core/motion/lee.dart';

Widget _still(Widget child) => MaterialApp(
  home: MediaQuery(
    data: const MediaQueryData(disableAnimations: true),
    child: Center(child: child),
  ),
);

void main() {
  testWidgets('Lee draws in every mood, still without motion', (tester) async {
    for (final mood in LeeMood.values) {
      await tester.pumpWidget(
        _still(Lee(mood: mood, level: 0.6, entrance: true)),
      );
      await tester.pumpAndSettle();
      expect(find.byType(Lee), findsOneWidget);
    }
    expect(tester.getSize(find.byType(Lee)), const Size(120, 120));
    expect(find.bySemanticsLabel('Lee, the Leera mascot'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a nod changes nothing but the drawing', (tester) async {
    await tester.pumpWidget(_still(const Lee(size: 60)));
    await tester.pumpWidget(_still(const Lee(size: 60, nods: 1)));
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byType(Lee)), const Size(60, 60));
    expect(tester.takeException(), isNull);
  });
}
