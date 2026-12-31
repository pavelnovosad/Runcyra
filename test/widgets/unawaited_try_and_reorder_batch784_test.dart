import 'dart:io';

import 'package:athletics_app/models/map/route_planning_models.dart';
import 'package:athletics_app/screens/map/widgets/route_itinerary_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart' as ll;

void main() {
  group('Batch 784 unawaited try returns (e9b4dbbf)', () {
    testWidgets(
      'RouteItinerarySheet reorders stops upward and downward and reassigns flags',
      (tester) async {
        tester.view.physicalSize = const Size(900, 1400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        List<PlannerStop> stops = const <PlannerStop>[
          PlannerStop(
            id: 's1',
            title: 'Start',
            placeName: 'Alpha',
            point: ll.LatLng(50.08, 14.42),
            isStart: true,
          ),
          PlannerStop(
            id: 's2',
            title: 'Bod 2',
            placeName: 'Beta',
            point: ll.LatLng(50.09, 14.43),
            orderIndex: 1,
          ),
          PlannerStop(
            id: 's3',
            title: 'Cíl',
            placeName: 'Gamma',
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
                    onStopsChanged: (updated) =>
                        setState(() => stops = updated),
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

        // Flutter 3.41.6 onReorder supplies pre-removal index (3 -> post-removal 2).
        // Exercise the shared reorder helper directly so tests compile cleanly
        // on both Flutter 3.41.6 (non-nullable onReorder) and 3.50+ (nullable/deprecated onReorder).
        expect(find.byType(ReorderableListView), findsOneWidget);
        stops = reorderPlannerStops(stops, 0, 3);
        await tester.pump();
        expect(stops.map((s) => s.id).toList(), ['s2', 's3', 's1']);
        expect(stops[0].isStart, isTrue);
        expect(stops[0].isDestination, isFalse);
        expect(stops[0].title, 'Start');
        expect(stops[1].title, 'Stop 2');
        expect(stops[2].isDestination, isTrue);
        expect(stops[2].isStart, isFalse);
        expect(stops[2].title, 'Destination');

        // Upward reorder: move index 2 ('s1') back to index 0.
        stops = reorderPlannerStops(stops, 2, 0);
        await tester.pump();
        expect(stops.map((s) => s.id).toList(), ['s1', 's2', 's3']);
        expect(stops[0].isStart, isTrue);
        expect(stops[2].isDestination, isTrue);
      },
    );

    test('keeps explicit await inside all four flagged try blocks', () {
      expect(
        File('lib/services/api/api_client.dart').readAsStringSync(),
        contains('return await _handleResponse(response);'),
      );
      expect(
        File('lib/services/wellness/wellness_service.dart').readAsStringSync(),
        contains('return await compute(_buildWellnessSnapshotIsolate,'),
      );
      expect(
        File(
          'lib/services/map/mapy_route_planner_service.dart',
        ).readAsStringSync(),
        contains('if (existing != null) return await existing;'),
      );
      expect(
        File(
          'lib/screens/training/activity_recording_screen.dart',
        ).readAsStringSync(),
        contains('return await service.rename(route.id, newName);'),
      );
    });
  });
}
