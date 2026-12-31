import 'dart:convert';

import 'package:athletics_app/models/glucose_command_models.dart';
import 'package:athletics_app/models/map_area.dart';
import 'package:athletics_app/models/nutrition_models.dart';
import 'package:athletics_app/models/training_session.dart';
import 'package:athletics_app/services/map_service.dart';
import 'package:athletics_app/services/nutrition/glucose_command_service.dart';
import 'package:athletics_app/services/nutrition/nutrition_service.dart';
import 'package:athletics_app/services/security/secure_storage_service.dart';
import 'package:athletics_app/services/training/training_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart' as ll;
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    SecureStorageService.instance.setMockInitialized(healthy: true);
    TrainingService.clearCache();
    MapService.clearCache();
    NutritionService.clearCache();
    GlucoseCommandService.clearCache();
  });

  TrainingSession makeSession(String id, DateTime dt, {double km = 5.0}) =>
      TrainingSession(
        id: id,
        dateTime: dt,
        distance: km,
        duration: const Duration(minutes: 25),
        heartRateZone: 2,
        paceZone: 2,
        perceivedExertion: 5,
      );

  GpsRoute makeRoute(String id, DateTime dt) => GpsRoute(
    id: id,
    points: const <ll.LatLng>[ll.LatLng(50.08, 14.42), ll.LatLng(50.09, 14.43)],
    isClosedLoop: false,
    recordedAt: dt,
    sessionId: id,
  );

  Food makeFood(String id) => Food(
    id: id,
    name: 'Oats $id',
    calories: 380,
    protein: 13,
    carbs: 67,
    fat: 7,
  );

  group('Batch 724 lazy Hive box partitioning & sharded writes (5d9ee2e8)', () {
    test('init() does not eagerly open any domain lazy boxes', () async {
      await SecureStorageService.instance.init();
      for (final domain in SecureStorageDomain.values) {
        expect(
          SecureStorageService.instance.isDomainBoxOpenForTesting(domain),
          isFalse,
        );
      }
      expect(SecureStorageService.instance.isHealthy, isTrue);
    });

    test(
      'TrainingService migrates legacy list idempotently and writes only target record',
      () async {
        final s1 = makeSession('t1', DateTime(2026, 1, 10, 7));
        final s2 = makeSession('t2', DateTime(2026, 2, 12, 8));
        await SecureStorageService.instance.put('training_sessions', <String>[
          jsonEncode(s1.toJson()),
          jsonEncode(s2.toJson()),
        ]);

        final service = TrainingService();
        final loaded1 = await service.getAllTrainingSessions();
        expect(loaded1.map((s) => s.id).toSet(), <String>{'t1', 't2'});
        expect(
          SecureStorageService.instance.getStringList('training_sessions'),
          isNull,
        );

        // Re-running migration after clearing cache keeps zero duplicates / zero loss.
        TrainingService.clearCache();
        final loaded2 = await service.getAllTrainingSessions();
        expect(loaded2.length, 2);
        expect(loaded2.map((s) => s.id).toSet(), <String>{'t1', 't2'});

        // Single-session save writes ONLY session_t3.
        final log = <(String, SecureStorageDomain, String)>[];
        SecureStorageService.instance.debugDomainMutationLog = log;
        final s3 = makeSession('t3', DateTime(2026, 3, 15, 9));
        await service.saveTrainingSession(s3);
        expect(
          log.where((e) => e.$1 == 'put').map((e) => e.$3).toList(),
          <String>['session_t3'],
        );

        // Single-session delete removes ONLY session_t2 in trainingHistory.
        log.clear();
        await service.deleteTrainingSession('t2');
        expect(
          log
              .where(
                (e) =>
                    e.$1 == 'remove' &&
                    e.$2 == SecureStorageDomain.trainingHistory,
              )
              .map((e) => e.$3)
              .toList(),
          <String>['session_t2'],
        );
        expect(
          log.where(
            (e) => e.$1 == 'put' && e.$2 == SecureStorageDomain.trainingHistory,
          ),
          isEmpty,
        );
        final after = await service.getAllTrainingSessions();
        expect(after.map((s) => s.id).toSet(), <String>{'t1', 't3'});
      },
    );

    test(
      'MapService migrates legacy routes/areas and upserts single route without rewriting others',
      () async {
        final r1 = makeRoute('r1', DateTime(2026, 1, 5));
        final r2 = makeRoute('r2', DateTime(2026, 2, 6));
        final a1 = MapArea(
          id: 'a1',
          boundary: const <ll.LatLng>[
            ll.LatLng(50.0, 14.0),
            ll.LatLng(50.1, 14.0),
            ll.LatLng(50.1, 14.1),
          ],
          areaKm2: 1.2,
          createdAt: DateTime(2026, 1, 5),
          color: '#00AAFF',
        );
        await SecureStorageService.instance.put('gps_routes', <String>[
          jsonEncode(r1.toJson()),
          jsonEncode(r2.toJson()),
        ]);
        await SecureStorageService.instance.put('map_areas', <String>[
          jsonEncode(a1.toJson()),
        ]);

        final mapService = MapService();
        expect((await mapService.getAllRoutes()).length, 2);
        expect((await mapService.getAllAreas()).length, 1);
        expect(
          SecureStorageService.instance.getStringList('gps_routes'),
          isNull,
        );
        expect(
          SecureStorageService.instance.getStringList('map_areas'),
          isNull,
        );

        // Single route upsert writes ONLY route_r3.
        final log = <(String, SecureStorageDomain, String)>[];
        SecureStorageService.instance.debugDomainMutationLog = log;
        final sessionWithRoute = TrainingSession(
          id: 'r3',
          dateTime: DateTime(2026, 3, 1),
          distance: 6.0,
          duration: const Duration(minutes: 30),
          heartRateZone: 2,
          paceZone: 2,
          perceivedExertion: 5,
          route: <LatLng>[
            LatLng(latitude: 50.08, longitude: 14.42),
            LatLng(latitude: 50.09, longitude: 14.43),
          ],
        );
        await mapService.upsertRouteFromSession(sessionWithRoute);
        expect(
          log.where((e) => e.$1 == 'put').map((e) => e.$3).toList(),
          <String>['route_r3'],
        );
      },
    );

    test(
      'NutritionService migrates legacy arrays into monthly shards and mutates only target month',
      () async {
        final janMeal = FoodEntry(
          id: 'm-jan',
          food: makeFood('f1'),
          amount: 100,
          timestamp: DateTime(2026, 1, 15, 8),
          mealType: MealType.breakfast,
        );
        final febMeal = FoodEntry(
          id: 'm-feb',
          food: makeFood('f2'),
          amount: 120,
          timestamp: DateTime(2026, 2, 18, 12),
          mealType: MealType.lunch,
        );
        final janGlucose = GlucoseReading(
          id: 'g-jan',
          valueMmol: 5.4,
          timestamp: DateTime(2026, 1, 15, 7),
          state: 'fasting',
        );
        await SecureStorageService.instance.put(
          'nutrition_meals',
          jsonEncode(<Map<String, dynamic>>[
            janMeal.toJson(),
            febMeal.toJson(),
          ]),
        );
        await SecureStorageService.instance.put(
          'glucose_readings_v1',
          jsonEncode(<Map<String, dynamic>>[janGlucose.toJson()]),
        );

        final nutrition = await NutritionService.init();
        final allMeals = await nutrition.getMealEntries();
        expect(allMeals.map((m) => m.id).toSet(), <String>{'m-jan', 'm-feb'});
        expect(
          SecureStorageService.instance.getString('nutrition_meals'),
          isNull,
        );
        expect(
          await SecureStorageService.instance.domainKeys(
            SecureStorageDomain.nutritionHistory,
            prefix: 'meals_',
          ),
          containsAll(<String>['meals_2026-01', 'meals_2026-02']),
        );

        // Adding a March meal writes ONLY meals_2026-03.
        final log = <(String, SecureStorageDomain, String)>[];
        SecureStorageService.instance.debugDomainMutationLog = log;
        final marMeal = FoodEntry(
          id: 'm-mar',
          food: makeFood('f3'),
          amount: 90,
          timestamp: DateTime(2026, 3, 2, 19),
          mealType: MealType.dinner,
        );
        await nutrition.saveMealEntry(marMeal);
        expect(
          log.where((e) => e.$1 == 'put').map((e) => e.$3).toList(),
          <String>['meals_2026-03'],
        );

        // Reading glucose migrates into glucose_2026-01.
        final glucose = await nutrition.getGlucoseReadings();
        expect(glucose.map((g) => g.id).toList(), <String>['g-jan']);
        expect(
          SecureStorageService.instance.getString('glucose_readings_v1'),
          isNull,
        );
      },
    );

    test(
      'GlucoseCommandService migrates legacy checkpoints and writes only new record',
      () async {
        final c1 = GlucoseCheckpoint(
          id: 'c1',
          timestamp: DateTime(2026, 1, 10, 7),
          mgDl: 94,
          contextLabel: 'Fasting',
          note: 'Legacy checkpoint',
        );
        await SecureStorageService.instance.put(
          'glucose_checkpoints_v1',
          <String>[jsonEncode(c1.toJson())],
        );

        final service = GlucoseCommandService();
        final loaded = await service.loadCheckpoints();
        expect(loaded.map((c) => c.id).toList(), <String>['c1']);
        expect(
          SecureStorageService.instance.getStringList('glucose_checkpoints_v1'),
          isNull,
        );

        final log = <(String, SecureStorageDomain, String)>[];
        SecureStorageService.instance.debugDomainMutationLog = log;
        await service.addCustomCheckpoint(
          mgDl: 108,
          contextLabel: 'Post-run',
          note: 'Steady',
        );
        final puts = log.where((e) => e.$1 == 'put').toList();
        expect(puts.length, 1);
        expect(puts.first.$2, SecureStorageDomain.glucoseHistory);
        expect(puts.first.$3, startsWith('checkpoint_'));
      },
    );

    test(
      'SecureStorageService.clear() wipes hot box and all 4 domain lazy boxes',
      () async {
        await SecureStorageService.instance.put('athlete_id', 'u-1');
        for (final domain in SecureStorageDomain.values) {
          await SecureStorageService.instance.domainPut(domain, 'k1', 'v1');
        }
        await SecureStorageService.instance.clear();
        expect(SecureStorageService.instance.getString('athlete_id'), isNull);
        for (final domain in SecureStorageDomain.values) {
          expect(
            await SecureStorageService.instance.domainKeys(domain),
            isEmpty,
          );
        }
      },
    );

    test(
      'single >=200-point GPS workout & route save writes only target shard via isolate path (34d99205)',
      () async {
        final bigRoute = List<LatLng>.generate(
          220,
          (i) =>
              LatLng(latitude: 50.0 + i * 0.0001, longitude: 14.4 + i * 0.0001),
        );
        final session = TrainingSession(
          id: 'big-gps-727',
          dateTime: DateTime(2026, 4, 1, 8),
          distance: 8.5,
          duration: const Duration(minutes: 40),
          heartRateZone: 3,
          paceZone: 3,
          perceivedExertion: 6,
          route: bigRoute,
        );
        final log = <(String, SecureStorageDomain, String)>[];
        SecureStorageService.instance.debugDomainMutationLog = log;

        await TrainingService().saveTrainingSession(session);
        await MapService().upsertRouteFromSession(session);

        expect(
          log
              .where(
                (e) =>
                    e.$1 == 'put' &&
                    e.$2 == SecureStorageDomain.trainingHistory,
              )
              .map((e) => e.$3)
              .toList(),
          <String>['session_big-gps-727'],
        );
        expect(
          log
              .where(
                (e) => e.$1 == 'put' && e.$2 == SecureStorageDomain.mapRoutes,
              )
              .map((e) => e.$3)
              .toList(),
          <String>['route_big-gps-727'],
        );
        TrainingService.clearCache();
        MapService.clearCache();
        expect(
          (await TrainingService().getAllTrainingSessions())
              .single
              .route
              ?.length,
          220,
        );
        expect((await MapService().getAllRoutes()).single.points.length, 220);
      },
    );

    test(
      'domainGetAllStrings preserves full parity across >24 chunked keys (34d99205)',
      () async {
        final entries = <String, String>{
          for (var i = 0; i < 60; i++) 'session_k$i': '{"id":"k$i"}',
        };
        await SecureStorageService.instance.domainPutAll(
          SecureStorageDomain.trainingHistory,
          entries,
        );
        final loaded = await SecureStorageService.instance.domainGetAllStrings(
          SecureStorageDomain.trainingHistory,
          prefix: 'session_',
        );
        expect(loaded.length, 60);
        expect(loaded['session_k0'], '{"id":"k0"}');
        expect(loaded['session_k59'], '{"id":"k59"}');
      },
    );
  });
}
