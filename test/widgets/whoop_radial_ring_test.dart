import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:athletics_app/widgets/whoop/whoop_radial_ring.dart';
import 'package:athletics_app/widgets/whoop/whoop_colors.dart';
import 'package:athletics_app/widgets/whoop/shoe_cushioning_whoop_ring.dart';
import 'package:athletics_app/widgets/whoop/weekly_mileage_whoop_ring.dart';

void main() {
  group('WhoopRadialRing Widget Tests', () {
    testWidgets('renders recovery ring with label and percentage', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Center(
              child: WhoopRadialRing(
                value: 84.0,
                maxValue: 100.0,
                label: 'RECOVERY',
                statusDotColor: WhoopColors.recoveryGreen,
              ),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('84'), findsOneWidget);
      expect(find.text('%'), findsOneWidget);
      expect(find.text('RECOVERY'), findsOneWidget);
    });

    testWidgets(
      'renders day strain ring with 1 decimal formatting and target bracket',
      (tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: Center(
                child: WhoopRadialRing(
                  value: 14.2,
                  maxValue: 21.0,
                  label: 'DAY STRAIN',
                  targetRange: RangeValues(14.0, 16.5),
                ),
              ),
            ),
          ),
        );

        await tester.pumpAndSettle();

        expect(find.text('14.2'), findsOneWidget);
        expect(find.text('DAY STRAIN'), findsOneWidget);
      },
    );

    testWidgets(
      'ShoeCushioningWhoopRing renders correct status and cushioning integrity',
      (tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: Center(
                child: ShoeCushioningWhoopRing(
                  cushioningIntegrity: 0.82,
                  effectiveDistanceKm: 210.0,
                  size: 80,
                  showBadge: true,
                ),
              ),
            ),
          ),
        );

        await tester.pumpAndSettle();

        expect(find.text('82'), findsOneWidget);
        expect(find.text('TLUMENÍ'), findsOneWidget);
        expect(find.text('Vynikající stav'), findsOneWidget);
      },
    );

    testWidgets('WeeklyMileageWhoopRing renders mileage volume target', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Center(
              child: WeeklyMileageWhoopRing(
                currentKm: 38.0,
                targetKm: 50.0,
                size: 90,
              ),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('38'), findsOneWidget);
      expect(find.text('km'), findsOneWidget);
      expect(find.text('TÝDEN'), findsOneWidget);
    });
  });
}
