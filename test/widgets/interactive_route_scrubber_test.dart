import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart' as ll;
import 'package:athletics_app/models/training_session.dart';
import 'package:athletics_app/widgets/training/interactive_route_scrubber_card.dart';

void main() {
  group('InteractiveRouteScrubberCard Unit & Widget Tests', () {
    testWidgets(
      'Renders scrubber card with distance, elevation, pace and GAP telemetry',
      (tester) async {
        final sampleSession = TrainingSession(
          id: 'test_session_1',
          dateTime: DateTime(2026, 11, 15, 9, 30),
          distance: 10.0,
          duration: const Duration(minutes: 45),
          heartRateZone: 3,
          paceZone: 3,
          perceivedExertion: 6,
          elevationGain: 120.0,
          minElevation: 200.0,
          maxElevation: 320.0,
          averagePace: 270.0,
          averageGapPace: 265.0 / 60.0,
          averageHeartRate: 155.0,
          elevationBySecond: [200.0, 220.0, 260.0, 310.0, 290.0, 240.0],
          paceBySecond: [280.0, 270.0, 265.0, 275.0, 260.0, 255.0],
          heartRateBySecond: [145.0, 152.0, 158.0, 162.0, 159.0, 154.0],
          route: [
            LatLng(latitude: 50.08, longitude: 14.42),
            LatLng(latitude: 50.09, longitude: 14.43),
            LatLng(latitude: 50.10, longitude: 14.44),
          ],
        );

        ll.LatLng? scrubbedCoordinate;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: InteractiveRouteScrubberCard(
                session: sampleSession,
                onScrubPositionChanged: (pos) {
                  scrubbedCoordinate = pos;
                },
              ),
            ),
          ),
        );

        // Verify UI elements are present
        expect(find.text('PROFIL TRASY & OKAMŽITÁ TELEMETRIE'), findsOneWidget);
        expect(find.text('VZDL.'), findsOneWidget);
        expect(find.text('VÝŠKA'), findsOneWidget);
        expect(find.text('TEMPO'), findsOneWidget);
        expect(find.text('GAP'), findsOneWidget);

        // Simulate dragging across the canvas
        final gestureBox = find.byType(GestureDetector);
        expect(gestureBox, findsWidgets);

        await tester.drag(gestureBox.first, const Offset(60, 0));
        await tester.pumpAndSettle();

        // Scrubber position callback should have been fired
        expect(scrubbedCoordinate, isNotNull);
      },
    );
  });
}
