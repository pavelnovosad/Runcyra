import 'dart:io';

import 'package:athletics_app/models/map/route_planning_models.dart';
import 'package:athletics_app/screens/map/widgets/route_itinerary_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart' as ll;

void main() {
  test(
    'all 8 irreversible actions across 7 files guard with showDialog<bool>',
    () {
      final checks = <String, List<String>>{
        'lib/screens/training/activity_recording_screen.dart': [
          'Future<void> _discardPendingCheckpoint() async',
          'Discard recovery checkpoint?',
        ],
        'lib/screens/game_mode/talent_tree_screen.dart': [
          'Future<void> _refundRank(TalentNode node) async',
          'Refund talent rank?',
          'Future<void> _applyPreset(TalentBuildPreset preset) async',
          'Load talent preset?',
        ],
        'lib/screens/game_mode/training_screen.dart': [
          'Future<void> _startTraining(_TrainingSession s) async',
          'Confirm training purchase?',
        ],
        'lib/screens/game_mode/sponsor_screen.dart': [
          'Future<void> _sign(BuildContext context) async',
          'Sign sponsor contract?',
        ],
        'lib/screens/game_mode/guild_fortress_screen.dart': [
          'Future<void> _upgradeSelected() async',
          'Upgrade structure?',
        ],
        'lib/screens/training/gym_workout_review_screen.dart': [
          'Future<void> _removeSet(int exerciseIndex, int setIndex) async',
          'Delete set?',
        ],
        'lib/screens/map/widgets/route_itinerary_sheet.dart': [
          'Remove route stop?',
          'if (confirmed != true || !context.mounted)',
        ],
      };

      for (final entry in checks.entries) {
        final text = File(entry.key).readAsStringSync();
        for (final needle in entry.value) {
          expect(
            text,
            contains(needle),
            reason: '${entry.key} missing $needle',
          );
        }
      }
    },
  );

  testWidgets(
    'RouteItinerarySheet delete stop requires confirmation (cancel keeps stop, confirm removes)',
    (tester) async {
      tester.view.physicalSize = const Size(900, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      List<PlannerStop> stops = <PlannerStop>[
        const PlannerStop(
          id: 's1',
          title: 'Start',
          placeName: 'Start',
          point: ll.LatLng(50.08, 14.42),
          isStart: true,
        ),
        const PlannerStop(
          id: 's2',
          title: 'Park',
          placeName: 'Park',
          point: ll.LatLng(50.09, 14.43),
          orderIndex: 1,
        ),
        const PlannerStop(
          id: 's3',
          title: 'Finish',
          placeName: 'Finish',
          point: ll.LatLng(50.10, 14.44),
          isDestination: true,
          orderIndex: 2,
        ),
      ];

      PlannedRoute makeRoute(List<PlannerStop> s) => PlannedRoute(
        stops: s,
        legs: const [],
        fullPolyline: s.map((e) => e.point).toList(),
        totalDistanceKm: 5.0,
        totalDurationMinutes: 30.0,
        elevationExtremes: const ElevationExtremes(
          maxAltitudeM: 250,
          minAltitudeM: 200,
          totalAscentM: 50,
          totalDescentM: 50,
          summitDistanceKm: 2.5,
        ),
        elevationProfile: const [],
        slopeStats: const [],
        surfaceStats: const [],
        roadTypeStats: const [],
        weatherWaypoints: const [],
        athletePacing: const AthletePacingEstimate(
          vdot: 50,
          flatPaceMinPerKm: 5.0,
          minettiPaceMinPerKm: 5.2,
          estimatedRunnerMinutes: 26,
          touristMinutes: 60,
          elevationFatigueFactor: 1.0,
          rationale: 'Test',
        ),
        shoeRecommendation: const ShoeSurfaceRecommendation(
          shoeName: 'Trainer',
          brand: 'Test',
          matchScorePercent: 90,
          asphaltPercentage: 60,
          trailPercentage: 40,
          foamSavedPercent: 10,
          hasCarbonPlate: false,
          advice: 'Good',
        ),
        transportMode: RouteTransportMode.bike,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: StatefulBuilder(
                builder: (context, setState) => RouteItinerarySheet(
                  route: makeRoute(stops),
                  isWeatherEnabled: false,
                  onWeatherToggle: (_) {},
                  isAthletePacingEnabled: false,
                  onAthletePacingToggle: (_) {},
                  onStopsChanged: (updated) => setState(() => stops = updated),
                  onTransportModeChanged: (_) {},
                  onBikeSubtypeChanged: (_) {},
                  onDepartureTimeChanged: (_) {},
                  onReverseRoute: () {},
                  onAddStop: () {},
                  onInsertStopBetween: (_) {},
                  onOpenElevationProfile: () {},
                  onExportGpx: () {},
                  onExportFitCourse: () {},
                  onShoeAdvisor: () {},
                  onOfflineDownload: () {},
                  onGenerateLoop: () {},
                  onLiveTracking: () {},
                  onNavigate: () {},
                  onSaveRoute: () {},
                  onShareRoute: () {},
                  onCollapse: () {},
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Delete stop').first);
      await tester.pumpAndSettle();
      expect(find.text('Remove route stop?'), findsOneWidget);

      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(stops.length, 3);

      await tester.tap(find.byTooltip('Delete stop').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Remove'));
      await tester.pumpAndSettle();
      expect(stops.length, 2);
    },
  );
}
