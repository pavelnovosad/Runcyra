import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:athletics_app/widgets/training/pace_and_split_calculator_modal.dart';

void main() {
  group('PaceAndSplitCalculatorModal Tests', () {
    testWidgets('Renders distance presets and calculated pace correctly', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: PaceAndSplitCalculatorModal(
              initialDistanceKm: 10.0,
              initialTime: Duration(minutes: 50),
            ),
          ),
        ),
      );

      expect(find.text('Kalkulačka tempa & mezičasů'), findsOneWidget);
      expect(find.text('10 km'), findsOneWidget);
      expect(find.text('POŽADOVANÉ PRŮMĚRNÉ TEMPO'), findsOneWidget);
      expect(find.text('5:00'), findsAtLeast(1));
      expect(find.text('/km'), findsOneWidget);
      expect(find.text('12.0 km/h'), findsOneWidget);
      expect(find.text('Běžet s tímto tempem'), findsOneWidget);
    });

    testWidgets('Tapping 5 km preset updates pace display', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: PaceAndSplitCalculatorModal(
              initialDistanceKm: 10.0,
              initialTime: Duration(minutes: 50),
            ),
          ),
        ),
      );

      await tester.tap(find.text('5 km'));
      await tester.pumpAndSettle();

      // 5km default is 24:30 -> 4:54 /km
      expect(find.text('4:54'), findsAtLeast(1));
      expect(find.text('Km 5'), findsOneWidget);
    });

    testWidgets('Tapping strategy chips switches split strategy', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: PaceAndSplitCalculatorModal(
              initialDistanceKm: 5.0,
              initialTime: Duration(minutes: 25),
            ),
          ),
        ),
      );

      expect(find.text('Rovnoměrné'), findsOneWidget);
      expect(find.text('Negativní (-1.5%)'), findsOneWidget);
      expect(find.text('Konzervativní'), findsOneWidget);

      await tester.tap(find.text('Rovnoměrné'));
      await tester.pumpAndSettle();

      expect(find.text('Km 1'), findsOneWidget);
    });
  });
}
