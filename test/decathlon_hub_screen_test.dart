import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:athletics_app/screens/game_mode/decathlon_hub_screen.dart';

void main() {
  testWidgets(
    'DecathlonHubScreen renders interactive scorecard and switches events',
    (WidgetTester tester) async {
      await tester.pumpWidget(const MaterialApp(home: DecathlonHubScreen()));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      // Verify initial decathlon title and elements
      expect(find.text('CHAMPIONSHIP DECATHLON'), findsOneWidget);
      expect(find.text('TOTAL SCORE (WORLD ATHLETICS)'), findsOneWidget);
      expect(find.textContaining('DAY 1'), findsWidgets);
      expect(find.textContaining('DAY 2'), findsWidgets);
      expect(find.text('COMBINED EVENTS BALANCE DIAGNOSTICS'), findsOneWidget);

      // Check presence of initial decathlon events (100m, LJ, 1500m)
      expect(find.text('100m'), findsWidgets);
      expect(find.text('LJ'), findsWidgets);
      expect(find.text('1500m'), findsWidgets);

      // Switch to Women's Heptathlon
      final heptathlonToggle = find.textContaining('Heptathlon (Women');
      expect(heptathlonToggle, findsOneWidget);
      await tester.tap(heptathlonToggle);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      // Verify title updated
      expect(find.text('CHAMPIONSHIP HEPTATHLON'), findsOneWidget);
      // Check heptathlon events (100H, 800m)
      expect(find.text('100H'), findsWidgets);
      expect(find.text('800m'), findsWidgets);
    },
  );
}
