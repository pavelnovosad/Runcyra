import 'package:athletics_app/widgets/today/circadian_rhythm_widget.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('CircadianRhythmWidget Tests', () {
    testWidgets('identifies sleep phase correctly', (tester) async {
      // 03:30 AM (Sleep Window)
      final testTime = DateTime(2026, 6, 14, 3, 30);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: CircadianRhythmWidget(testTime: testTime)),
        ),
      );

      expect(find.text('Sleep & Recharging'), findsOneWidget);
      expect(find.text('Optimal melatonin. Focus on rest.'), findsOneWidget);
    });

    testWidgets('identifies peak performance window correctly', (tester) async {
      // 17:15 PM (Peak Performance: 16:00 - 19:00)
      final testTime = DateTime(2026, 6, 14, 17, 15);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: CircadianRhythmWidget(testTime: testTime)),
        ),
      );

      expect(find.text('Peak Performance Window'), findsOneWidget);
    });

    testWidgets('identifies aerobic window correctly', (tester) async {
      // 09:00 AM (Aerobic: 08:00 - 11:00)
      final testTime = DateTime(2026, 6, 14, 9, 0);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: CircadianRhythmWidget(testTime: testTime)),
        ),
      );

      expect(find.text('Aerobic / Base Window'), findsOneWidget);
    });
  });
}
