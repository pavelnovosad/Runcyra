import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:latlong2/latlong.dart' hide Path;
import 'package:shared_preferences/shared_preferences.dart';

import 'package:athletics_app/localization/app_locale_controller.dart';
import 'package:athletics_app/models/map/route_planning_models.dart';
import 'package:athletics_app/models/privacy_zone.dart';
import 'package:athletics_app/models/training_plan.dart';
import 'package:athletics_app/services/map/mapy_route_planner_service.dart';
import 'package:athletics_app/services/privacy/privacy_geofence_service.dart';
import 'package:athletics_app/services/security/secure_storage_service.dart';
import 'package:athletics_app/services/training/adaptive_plan_companion_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    SecureStorageService.instance.setMockInitialized();
    PrivacyGeofenceService.instance.resetInMemoryState();
  });

  group('Batch 140 plan adaptations & pace insight state', () {
    WeeklyPlan buildSampleWeek() {
      return WeeklyPlan(
        id: 'w_batch140',
        name: 'Týden 10',
        weekStartDate: DateTime(2026, 12, 14),
        totalPlannedDistance: 30.0,
        totalPlannedDuration: const Duration(minutes: 170),
        workouts: [
          PlannedWorkout(
            id: 'done_mon',
            day: WeekDay.monday,
            type: TrainingType.easyRun,
            title: 'Pondělní běh',
            plannedDistance: 8.0,
            plannedDuration: const Duration(minutes: 45),
            targetPaceSeconds: 330.0,
            isCompleted: true,
          ),
          PlannedWorkout(
            id: 'tue_intervals',
            day: WeekDay.tuesday,
            type: TrainingType.intervals,
            title: '6x800m',
            plannedDistance: 10.0,
            plannedDuration: const Duration(minutes: 50),
            targetPaceSeconds: 290.0,
            description: 'Rychlé úseky na dráze',
          ),
          PlannedWorkout(
            id: 'wed_strength',
            day: WeekDay.wednesday,
            type: TrainingType.strength,
            title: 'Síla',
            plannedDuration: const Duration(minutes: 40),
          ),
          PlannedWorkout(
            id: 'sun_long',
            day: WeekDay.sunday,
            type: TrainingType.longRun,
            title: 'Dlouhý běh',
            plannedDistance: 12.0,
            plannedDuration: const Duration(minutes: 75),
            targetPaceSeconds: 345.0,
          ),
        ],
      );
    }

    test(
      'applyLifeModeToWeekPlan adapts injury and taperBoost while preserving completed workouts',
      () {
        final week = buildSampleWeek();

        final injuryPlan = AdaptivePlanCompanionService.instance
            .applyLifeModeToWeekPlan(
              week,
              PlanLifeModeState(
                mode: PlanLifeMode.injury,
                startedAt: DateTime(2026, 12, 18),
              ),
            );
        expect(injuryPlan.workouts.first.isCompleted, isTrue);
        expect(injuryPlan.workouts.first.type, TrainingType.easyRun);
        expect(injuryPlan.workouts[1].type, TrainingType.recovery);
        expect(injuryPlan.workouts[1].plannedDistance, closeTo(4.0, 0.01));

        final taperPlan = AdaptivePlanCompanionService.instance
            .applyLifeModeToWeekPlan(
              week,
              PlanLifeModeState(
                mode: PlanLifeMode.taperBoost,
                startedAt: DateTime(2026, 12, 18),
              ),
            );
        expect(taperPlan.workouts[1].plannedDistance, closeTo(7.5, 0.01));
        expect(taperPlan.workouts[3].plannedDistance, closeTo(9.0, 0.01));
      },
    );

    test(
      'applyPaceInsightDelta & dismissPaceInsightDelta persist and applyPaceDeltaToWeekPlan updates runs idempotently',
      () async {
        final companion = AdaptivePlanCompanionService.instance;
        expect(await companion.getAppliedPaceDeltaSecPerKm(), 0);
        expect(await companion.getDismissedPaceDeltaSecPerKm(), isNull);

        await companion.dismissPaceInsightDelta(-6);
        expect(await companion.getDismissedPaceDeltaSecPerKm(), -6);

        await companion.applyPaceInsightDelta(-6);
        expect(await companion.getAppliedPaceDeltaSecPerKm(), -6);
        expect(await companion.getDismissedPaceDeltaSecPerKm(), isNull);

        final week = buildSampleWeek();
        final once = companion.applyPaceDeltaToWeekPlan(week, -6);
        final twice = companion.applyPaceDeltaToWeekPlan(once, -6);

        // Completed & strength workouts remain unchanged
        expect(once.workouts[0].targetPaceSeconds, 330.0);
        expect(once.workouts[2].plannedDuration, const Duration(minutes: 40));

        // Pending running workouts adjust duration (-6 s/km * 10 km = -60s), pace, and tag
        expect(once.workouts[1].plannedDuration, const Duration(minutes: 49));
        expect(once.workouts[1].targetPaceSeconds, 284.0);
        expect(
          once.workouts[1].description,
          contains('[Pace calibration: -6 s/km]'),
        );

        // Idempotent tag replacement if applied again cleanly from original vs tagged
        expect(
          RegExp(
            r'\[Pace calibration:',
          ).allMatches(twice.workouts[1].description ?? '').length,
          1,
        );

        // Czech locale emits Czech calibration tag and replaces English tag idempotently
        addTearDown(() => AppLocaleController.instance.setLocaleCode('en'));
        await AppLocaleController.instance.setLocaleCode('cs');
        final czechPlan = companion.applyPaceDeltaToWeekPlan(once, -6);
        expect(
          czechPlan.workouts[1].description,
          contains('[Kalibrace tempa: -6 s/km]'),
        );
        expect(
          czechPlan.workouts[1].description,
          isNot(contains('[Pace calibration:')),
        );
      },
    );
  });

  group('Batch 140 Privacy Zone route planning & fallback detection', () {
    test(
      'calculateRoute keeps Mapy routing API active when start and viaPoint lie inside a PrivacyZone and quantizes to 3 decimals',
      () async {
        await PrivacyGeofenceService.instance.saveZone(
          PrivacyZone.createDefault(
            id: 'home-zone',
            latitude: 50.0800,
            longitude: 14.4200,
            radiusMeters: 300.0,
          ),
        );

        int routingCalls = 0;
        Uri? requestedUri;
        final client = MockClient((request) async {
          routingCalls++;
          requestedUri = request.url;
          return http.Response(
            jsonEncode(<String, dynamic>{
              'length': 4200,
              'duration': 1500,
              'parts': <Map<String, dynamic>>[
                <String, dynamic>{'length': 2000, 'duration': 700},
                <String, dynamic>{'length': 2200, 'duration': 800},
              ],
              'geometry': <String, dynamic>{
                'geometry': <String, dynamic>{
                  'coordinates': <List<double>>[
                    <double>[14.420, 50.080],
                    <double>[14.421, 50.081],
                    <double>[14.435, 50.095],
                  ],
                },
              },
            }),
            200,
            headers: const <String, String>{
              'content-type': 'application/json; charset=utf-8',
            },
          );
        });

        final planner = MapyRoutePlannerService(client: client);
        final route = await planner.calculateRoute(
          stops: const <PlannerStop>[
            PlannerStop(
              id: 's0',
              title: 'Start',
              placeName: 'Domov',
              point: LatLng(50.08005, 14.42005),
              isStart: true,
              orderIndex: 0,
            ),
            PlannerStop(
              id: 's1',
              title: 'Průjezd',
              placeName: 'Park',
              point: LatLng(50.08012, 14.42014),
              orderIndex: 1,
            ),
            PlannerStop(
              id: 's2',
              title: 'Cíl',
              placeName: 'Letná',
              point: LatLng(50.09544, 14.43549),
              isDestination: true,
              orderIndex: 2,
            ),
          ],
          transportMode: RouteTransportMode.foot,
          bikeSubtype: BikeSubtype.run,
          apiKey: 'test-mapy-key',
        );

        expect(routingCalls, 1);
        expect(requestedUri, isNotNull);
        expect(requestedUri!.path, '/v1/routing/route');
        expect(requestedUri!.queryParameters['start'], '14.420,50.080');
        expect(requestedUri!.queryParameters['end'], '14.435,50.095');
        expect(requestedUri!.queryParametersAll['waypoints'], const <String>[
          '14.420,50.080',
        ]);
        expect(route.isSyntheticFallback, isFalse);
        expect(route.totalDistanceKm, closeTo(4.2, 0.01));
      },
    );

    test(
      'calculateRoute flags isSyntheticFallback true when Mapy routing API fails with 500',
      () async {
        final client = MockClient((request) async {
          return http.Response('upstream error', 500);
        });
        final planner = MapyRoutePlannerService(client: client);

        final route = await planner.calculateRoute(
          stops: const <PlannerStop>[
            PlannerStop(
              id: 's0',
              title: 'Start',
              placeName: 'A',
              point: LatLng(50.080, 14.420),
              isStart: true,
              orderIndex: 0,
            ),
            PlannerStop(
              id: 's1',
              title: 'Cíl',
              placeName: 'B',
              point: LatLng(50.100, 14.440),
              isDestination: true,
              orderIndex: 1,
            ),
          ],
          transportMode: RouteTransportMode.foot,
          bikeSubtype: BikeSubtype.run,
          apiKey: 'test-mapy-key',
        );

        expect(route.isSyntheticFallback, isTrue);
      },
    );
  });
}
