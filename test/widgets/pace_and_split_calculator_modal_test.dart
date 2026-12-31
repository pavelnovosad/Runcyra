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

      expect(find.text('Pace & Split Calculator'), findsOneWidget);
      expect(find.text('10 km'), findsOneWidget);
      expect(find.text('REQUIRED AVERAGE PACE'), findsOneWidget);
      expect(find.text('5:00'), findsAtLeast(1));
      expect(find.text('/km'), findsOneWidget);
      expect(find.text('12.0 km/h'), findsOneWidget);
      expect(find.text('Run at this pace'), findsOneWidget);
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

      expect(find.text('Even splits'), findsOneWidget);
      expect(find.text('Negative (-1.5%)'), findsOneWidget);
      expect(find.text('Conservative'), findsOneWidget);

      await tester.tap(find.text('Even splits'));
      await tester.pumpAndSettle();

      expect(find.text('Km 1'), findsOneWidget);
    });
  });
}
