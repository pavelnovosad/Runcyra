import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:latlong2/latlong.dart' as ll;
import 'package:shared_preferences/shared_preferences.dart';

import 'package:athletics_app/models/athlete_identity_profile.dart';
import 'package:athletics_app/models/map_area.dart';
import 'package:athletics_app/models/nutrition_models.dart';
import 'package:athletics_app/models/privacy_zone.dart';
import 'package:athletics_app/models/review_inbox_models.dart';
import 'package:athletics_app/models/training_session.dart';
import 'package:athletics_app/models/user_profile.dart';
import 'package:athletics_app/services/aws/aws_backup_service.dart';
import 'package:athletics_app/services/crash_reporting_service.dart';
import 'package:athletics_app/services/habits/habit_service.dart';
import 'package:athletics_app/services/map/mapy_route_planner_service.dart';
import 'package:athletics_app/services/map/territory_capture_service.dart';
import 'package:athletics_app/services/map_service.dart';
import 'package:athletics_app/services/nutrition/nutrition_service.dart';
import 'package:athletics_app/services/offline/offline_mode_service.dart';
import 'package:athletics_app/services/offline/offline_mutation_queue.dart';
import 'package:athletics_app/services/privacy/privacy_geofence_service.dart';
import 'package:athletics_app/services/review/review_inbox_service.dart';
import 'package:athletics_app/services/security/secure_storage_service.dart';
import 'package:athletics_app/services/setup/athlete_identity_service.dart';
import 'package:athletics_app/services/sync/aws_sync_service.dart';
import 'package:athletics_app/services/training/adaptive_plan_companion_service.dart';
import 'package:athletics_app/services/training/elevation_dem_service.dart';
import 'package:athletics_app/services/training/gym_workout_service.dart';
import 'package:athletics_app/services/wellness/wellness_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    SecureStorageService.instance.setMockInitialized(healthy: true);
    AwsBackupService.instance.disableSyncForTesting = true;
    await OfflineModeService.instance.setOfflineMode(false);
    OfflineMutationQueue.instance.resetInMemoryState();
    PrivacyGeofenceService.instance.resetInMemoryState();
    UserProfileService.clearCache();
    AthleteIdentityService.clearCache();
    MapService.clearCache();
    TerritoryCaptureService.instance.resetCache();
    WellnessService.instance.clearCache();
    HabitService.clearCache();
    CrashReportingService.instance.clearInMemoryReports();
  });

  tearDown(() async {
    AwsBackupService.instance.cancelTimers();
    AwsSyncService.instance.currentUserIdOverride = null;
    AwsSyncService.instance.allowUnconfiguredForTesting = false;
    AwsSyncService.instance.analyticsConsentCheckerOverride = null;
    AwsSyncService.instance.resetForSignOut();
    OfflineMutationQueue.instance.resetInMemoryState();
    PrivacyGeofenceService.instance.resetInMemoryState();
    UserProfileService.clearCache();
    AthleteIdentityService.clearCache();
    MapService.clearCache();
    TerritoryCaptureService.instance.resetCache();
    WellnessService.instance.clearCache();
    HabitService.clearCache();
    CrashReportingService.instance.clearInMemoryReports();
  });

  group('Sign-out PII cache clear & encrypted OfflineMutationQueue (5032c11f)', () {
    test(
      'classifies gps_routes and offline queue keys as secure & device-only',
      () {
        const keys = <String>[
          'gps_routes',
          'runcyra_offline_mutation_queue_v1',
          'runcyra_offline_conflicts_log_v1',
        ];
        for (final key in keys) {
          expect(SecureStorageService.instance.isSecureKey(key), isTrue);
          expect(
            SecureStorageService.instance.isDeviceOnlySecretKey(key),
            isTrue,
          );
        }
      },
    );

    test(
      'OfflineMutationQueue encrypts queue & conflicts, migrates legacy prefs, and is excluded from cloud backup',
      () async {
        final prefs = await SharedPreferences.getInstance();
        final legacyMutation = OfflineMutation(
          id: 'mut-legacy-1',
          action: 'save_workout',
          payload: <String, Object>{'userId': 'u-secret-1', 'hr': 162},
          timestamp: DateTime(2026, 12, 16, 8),
          priority: MutationPriority.critical,
        );
        await prefs.setString(
          OfflineMutationQueue.kQueuePrefKey,
          jsonEncode(<Map<String, dynamic>>[legacyMutation.toJson()]),
        );

        await OfflineMutationQueue.instance.init();
        expect(OfflineMutationQueue.instance.peek()?.id, 'mut-legacy-1');
        expect(prefs.getString(OfflineMutationQueue.kQueuePrefKey), isNull);
        expect(
          SecureStorageService.instance.getString(
            OfflineMutationQueue.kQueuePrefKey,
          ),
          contains('mut-legacy-1'),
        );

        await OfflineMutationQueue.instance.recordConflict(
          ConflictRecord(
            conflictId: 'conflict-legacy-1',
            mutationId: 'mut-legacy-1',
            action: 'save_workout',
            clientTimestamp: DateTime(2026, 12, 16, 8),
            serverTimestamp: DateTime(2026, 12, 16, 8, 5),
            clientPayload: const <String, Object>{'hr': 162},
            serverPayload: const <String, Object>{'hr': 164},
            resolution: ConflictResolutionChoice.serverWins,
            reason: 'timestamp newer',
            resolvedAt: DateTime(2026, 12, 16, 8, 5),
          ),
        );
        expect(prefs.getString(OfflineMutationQueue.kConflictsPrefKey), isNull);
        expect(
          OfflineMutationQueue.instance.conflicts.single.resolution,
          ConflictResolutionChoice.serverWins,
        );
        expect(
          SecureStorageService.instance.getString(
            OfflineMutationQueue.kConflictsPrefKey,
          ),
          isNotNull,
        );

        await SecureStorageService.instance.put(
          'user_profile',
          '{"name":"Run"}',
        );
        final captured = await AwsBackupService.instance
            .captureLocalStateForTesting();
        expect(captured.containsKey('user_profile'), isTrue);
        expect(
          captured.containsKey(OfflineMutationQueue.kQueuePrefKey),
          isFalse,
        );
        expect(
          captured.containsKey(OfflineMutationQueue.kConflictsPrefKey),
          isFalse,
        );
      },
    );

    test(
      'AwsBackupService.clearLocalData wipes all in-memory singleton/static caches',
      () async {
        await PrivacyGeofenceService.instance.saveZone(
          PrivacyZone.createDefault(
            id: 'home-clear-1',
            latitude: 50.08,
            longitude: 14.42,
          ),
        );
        expect(PrivacyGeofenceService.instance.zones, isNotEmpty);

        await OfflineMutationQueue.instance.enqueue(
          OfflineMutation(
            id: 'mut-clear-1',
            action: 'sync_hr',
            payload: <String, Object>{'userId': 'u-old'},
            timestamp: DateTime(2026, 12, 16, 9),
          ),
        );
        expect(OfflineMutationQueue.instance.length, 1);

        await UserProfileService().saveProfile(
          UserProfile(name: 'Secret User A', createdAt: DateTime(2026, 1, 1)),
        );
        await CrashReportingService.instance.recordError(
          StateError('user-a-error'),
          StackTrace.current,
          reason: 'test',
        );
        expect(CrashReportingService.instance.reportCount, 1);

        await TerritoryCaptureService.instance.loadSnapshot(
          anchor: const ll.LatLng(50.08, 14.42),
        );
        expect(
          SecureStorageService.instance.getString(
            'territory_capture_v1_rivals',
          ),
          isNotNull,
        );

        await AwsBackupService.instance.clearLocalData();

        expect(PrivacyGeofenceService.instance.zones, isEmpty);
        expect(OfflineMutationQueue.instance.length, 0);
        expect(OfflineMutationQueue.instance.peek(), isNull);
        expect(CrashReportingService.instance.reportCount, 0);
        expect(
          SecureStorageService.instance.getString(
            'territory_capture_v1_rivals',
          ),
          isNull,
        );
        expect(SecureStorageService.instance.getString('user_profile'), isNull);
        final freshProfile = await UserProfileService().getProfile();
        expect(freshProfile.name, isNot('Secret User A'));
      },
    );
  });

  group(
    'Third-party GPS privacy geofences & coordinate quantization (9b986e5a)',
    () {
      test(
        'ElevationDemService strips points inside PrivacyZone and rounds remaining to 3 decimals',
        () async {
          await PrivacyGeofenceService.instance.saveZone(
            PrivacyZone.createDefault(
              id: 'home-dem',
              latitude: 50.0800,
              longitude: 14.4200,
              radiusMeters: 200.0,
            ),
          );

          const service = ElevationDemService();
          int calls = 0;
          String? sentLat;
          String? sentLon;
          final client = MockClient((request) async {
            calls++;
            sentLat = request.url.queryParameters['latitude'];
            sentLon = request.url.queryParameters['longitude'];
            return http.Response(
              jsonEncode(<String, dynamic>{
                'elevation': <double>[220.0, 240.0],
              }),
              200,
            );
          });

          final allPrivate = await service.fetchCorrectedElevation(<LatLng>[
            LatLng(latitude: 50.08005, longitude: 14.42005),
            LatLng(latitude: 50.08010, longitude: 14.42010),
          ], client: client);
          expect(allPrivate, isNotNull);
          expect(calls, 0);

          final mixed = await service.fetchCorrectedElevation(<LatLng>[
            LatLng(latitude: 50.08005, longitude: 14.42005),
            LatLng(latitude: 50.111234, longitude: 14.511987),
            LatLng(latitude: 50.122345, longitude: 14.522678),
          ], client: client);
          expect(mixed, isNotNull);
          expect(calls, 1);
          expect(sentLat, '50.111,50.122');
          expect(sentLon, '14.512,14.523');
        },
      );

      test(
        'MapyRoutePlannerService suppresses reverseGeocode & elevation calls inside PrivacyZone and rounds outside coords to 3 decimals',
        () async {
          await PrivacyGeofenceService.instance.saveZone(
            PrivacyZone.createDefault(
              id: 'home-mapy',
              latitude: 50.0800,
              longitude: 14.4200,
              radiusMeters: 200.0,
            ),
          );

          int calls = 0;
          Uri? lastUri;
          final client = MockClient((request) async {
            calls++;
            lastUri = request.url;
            if (request.url.path == '/v1/rgeocode') {
              return http.Response(
                jsonEncode(<String, dynamic>{
                  'items': <Map<String, String>>[
                    <String, String>{
                      'name': 'Divoká Šárka',
                      'location': 'Praha 6',
                    },
                  ],
                }),
                200,
                headers: const <String, String>{
                  'content-type': 'application/json; charset=utf-8',
                },
              );
            }
            return http.Response(
              jsonEncode(<String, dynamic>{
                'items': <Map<String, num>>[
                  <String, num>{'elevation': 255},
                ],
              }),
              200,
            );
          });

          final planner = MapyRoutePlannerService(client: client);
          final insideLabel = await planner.reverseGeocode(
            const ll.LatLng(50.08005, 14.42005),
            apiKey: 'test-mapy-key',
          );
          expect(insideLabel, 'Zóna soukromí');
          expect(calls, 0);

          final outsideLabel = await planner.reverseGeocode(
            const ll.LatLng(50.111234, 14.511987),
            apiKey: 'test-mapy-key',
          );
          expect(outsideLabel, contains('Divoká Šárka'));
          expect(calls, 1);
          expect(lastUri!.queryParameters['lat'], '50.111');
          expect(lastUri!.queryParameters['lon'], '14.512');

          final insideEle = await planner.fetchMapyElevations(const <ll.LatLng>[
            ll.LatLng(50.08005, 14.42005),
          ], apiKey: 'test-mapy-key');
          expect(insideEle, isNull);
          expect(calls, 1);

          final outsideEle = await planner.fetchMapyElevations(
            const <ll.LatLng>[
              ll.LatLng(50.08005, 14.42005),
              ll.LatLng(50.133456, 14.533789),
            ],
            apiKey: 'test-mapy-key',
          );
          expect(outsideEle, hasLength(1));
          expect(calls, 2);
          expect(lastUri!.queryParameters['positions'], '14.534,50.133');
        },
      );
    },
  );

  group(
    'Account PII & health life-mode encryption & sign-out cache clear (77f673ae)',
    () {
      test(
        'classifies cloud_account_profile_v1 as secure and runcyra_plan_life_mode_v1 as secure + device-only',
        () {
          expect(
            SecureStorageService.instance.isSecureKey(
              'cloud_account_profile_v1',
            ),
            isTrue,
          );
          expect(
            SecureStorageService.instance.isSecureKey(
              'runcyra_plan_life_mode_v1',
            ),
            isTrue,
          );
          expect(
            SecureStorageService.instance.isDeviceOnlySecretKey(
              'runcyra_plan_life_mode_v1',
            ),
            isTrue,
          );
        },
      );

      test(
        'AdaptivePlanCompanionService migrates legacy life-mode, encrypts writes, excludes from cloud backup, and clears cache on sign-out',
        () async {
          final prefs = await SharedPreferences.getInstance();
          final legacyState = PlanLifeModeState(
            mode: PlanLifeMode.illness,
            startedAt: DateTime(2026, 12, 20),
            untilDate: DateTime(2026, 12, 24),
            note: 'Fever 38.2C',
          );
          await prefs.setString(
            'runcyra_plan_life_mode_v1',
            jsonEncode(legacyState.toJson()),
          );

          final loaded = await AdaptivePlanCompanionService.instance
              .getLifeMode();
          expect(loaded.mode, PlanLifeMode.illness);
          expect(loaded.note, 'Fever 38.2C');
          expect(prefs.getString('runcyra_plan_life_mode_v1'), isNull);
          expect(
            SecureStorageService.instance.getString(
              'runcyra_plan_life_mode_v1',
            ),
            contains('Fever 38.2C'),
          );

          await AdaptivePlanCompanionService.instance.setLifeMode(
            PlanLifeModeState(
              mode: PlanLifeMode.injury,
              startedAt: DateTime(2026, 12, 25),
              note: 'Left calf strain',
            ),
          );
          expect(prefs.getString('runcyra_plan_life_mode_v1'), isNull);
          expect(
            SecureStorageService.instance.getString(
              'runcyra_plan_life_mode_v1',
            ),
            contains('Left calf strain'),
          );

          final backupPayload = await AwsBackupService.instance
              .captureLocalStateForTesting();
          expect(
            backupPayload.containsKey('runcyra_plan_life_mode_v1'),
            isFalse,
          );

          await AdaptivePlanCompanionService.instance.applyPaceInsightDelta(-6);
          await AwsBackupService.instance.clearLocalData();
          final afterSignOut = await AdaptivePlanCompanionService.instance
              .getLifeMode();
          expect(afterSignOut.mode, PlanLifeMode.normal);
          expect(afterSignOut.note, isNull);
          expect(
            await AdaptivePlanCompanionService.instance
                .getAppliedPaceDeltaSecPerKm(),
            0,
          );
        },
      );
    },
  );

  group('Check-in, workout & identity encryption + sign-out guards (3e2ea1de)', () {
    test(
      'classifies review_submissions_v1, athlete_identity_profile_v2, and runcyra_gym_workouts_v1 as secure + device-only',
      () {
        for (final key in const <String>[
          'review_submissions_v1',
          'athlete_identity_profile_v2',
          'runcyra_gym_workouts_v1',
        ]) {
          expect(SecureStorageService.instance.isSecureKey(key), isTrue);
          expect(
            SecureStorageService.instance.isDeviceOnlySecretKey(key),
            isTrue,
          );
        }
      },
    );

    test(
      'ReviewInboxService, AthleteIdentityService, and GymWorkoutService migrate legacy prefs, encrypt writes, exclude from backup, and clear on sign-out',
      () async {
        final prefs = await SharedPreferences.getInstance();

        // Legacy plaintext seeding
        await prefs.setString(
          'athlete_identity_profile_v2',
          AthleteIdentityProfile.defaults(
            athleteName: 'Legacy Runner',
          ).encode(),
        );
        await prefs.setString(
          'runcyra_gym_workouts_v1',
          jsonEncode(<Map<String, dynamic>>[]),
        );

        // Migrate on read
        final loadedId = await AthleteIdentityService().load();
        expect(loadedId.athleteName, 'Legacy Runner');
        expect(prefs.getString('athlete_identity_profile_v2'), isNull);
        expect(
          SecureStorageService.instance.getString(
            'athlete_identity_profile_v2',
          ),
          contains('Legacy Runner'),
        );

        await GymWorkoutService.instance.getWorkoutHistory();
        expect(prefs.getString('runcyra_gym_workouts_v1'), isNull);

        // Encrypted writes
        await AthleteIdentityService().save(
          AthleteIdentityProfile.defaults(athleteName: 'Encrypted Athlete'),
        );
        expect(prefs.getString('athlete_identity_profile_v2'), isNull);
        expect(
          SecureStorageService.instance.getString(
            'athlete_identity_profile_v2',
          ),
          contains('Encrypted Athlete'),
        );

        const template = ReviewQuestionnaireTemplate(
          id: 'tpl-719',
          title: 'Daily Health Check',
          description: 'Health check',
          questions: <ReviewQuestion>[
            ReviewQuestion(
              id: 'q1',
              prompt: 'Any pain?',
              type: ReviewQuestionType.text,
            ),
          ],
        );
        await ReviewInboxService().submitTemplate(
          template,
          const <ReviewQuestionAnswer>[
            ReviewQuestionAnswer(questionId: 'q1', value: 'Left knee soreness'),
          ],
        );
        expect(prefs.getString('review_submissions_v1'), isNull);
        expect(
          SecureStorageService.instance.getString('review_submissions_v1'),
          contains('Left knee soreness'),
        );

        // Cloud backup excludes all 3 keys
        final backupPayload = await AwsBackupService.instance
            .captureLocalStateForTesting();
        expect(backupPayload.containsKey('review_submissions_v1'), isFalse);
        expect(
          backupPayload.containsKey('athlete_identity_profile_v2'),
          isFalse,
        );
        expect(backupPayload.containsKey('runcyra_gym_workouts_v1'), isFalse);

        // Sign-out wipes storage and caches
        await AwsBackupService.instance.clearLocalData();
        expect(
          SecureStorageService.instance.getString('review_submissions_v1'),
          isNull,
        );
        expect(
          SecureStorageService.instance.getString(
            'athlete_identity_profile_v2',
          ),
          isNull,
        );
        final afterSignOut = await AthleteIdentityService().load(
          fallbackName: 'Fresh User',
        );
        expect(afterSignOut.athleteName, 'Fresh User');
      },
    );
  });

  group('Batch 795 (e4a45a0e): lazy Hive write/remove sign-out epoch guards', () {
    test(
      'domainRemove and domainRemoveAll skip deletions when expectedEpoch is stale',
      () async {
        final secure = SecureStorageService.instance;
        await secure.init();
        await secure.domainPut(
          SecureStorageDomain.mapRoutes,
          'keep_key_1',
          'user_b_data_1',
        );
        await secure.domainPut(
          SecureStorageDomain.mapRoutes,
          'keep_key_2',
          'user_b_data_2',
        );

        final staleEpoch = secure.clearEpoch - 1;
        await secure.domainRemove(
          SecureStorageDomain.mapRoutes,
          'keep_key_1',
          expectedEpoch: staleEpoch,
        );
        await secure.domainRemoveAll(SecureStorageDomain.mapRoutes, const [
          'keep_key_1',
          'keep_key_2',
        ], expectedEpoch: staleEpoch);

        expect(
          await secure.domainGet(SecureStorageDomain.mapRoutes, 'keep_key_1'),
          'user_b_data_1',
        );
        expect(
          await secure.domainGet(SecureStorageDomain.mapRoutes, 'keep_key_2'),
          'user_b_data_2',
        );
      },
    );

    test(
      'MapService.saveAreas aborts without writing when expectedStorageEpoch is stale',
      () async {
        final secure = SecureStorageService.instance;
        await secure.init();
        final mapService = MapService();
        MapService.clearCache();

        final staleStorageEpoch = secure.clearEpoch - 1;
        final area = MapArea(
          id: 'area-stale-795',
          boundary: const [
            ll.LatLng(50.08, 14.42),
            ll.LatLng(50.09, 14.42),
            ll.LatLng(50.09, 14.43),
          ],
          areaKm2: 0.5,
          createdAt: DateTime.utc(2026, 12, 30),
          color: '#00FF00',
        );

        await mapService.saveAreas([
          area,
        ], expectedStorageEpoch: staleStorageEpoch);

        final keys = await secure.domainKeys(
          SecureStorageDomain.mapRoutes,
          prefix: 'map_area:',
        );
        expect(keys, isEmpty);
        expect(await mapService.getAllAreas(), isEmpty);
      },
    );

    test(
      'NutritionService.saveMealEntry and saveMealEntriesBatch abort cleanly on concurrent sign-out wipe',
      () async {
        final prefs = await SharedPreferences.getInstance();
        final secure = SecureStorageService.instance;
        await secure.init();
        final nutrition = NutritionService(prefs);
        NutritionService.clearCache();

        final entry = FoodEntry(
          id: 'meal-stale-795',
          food: Food(
            id: 'food-795',
            name: 'Banana',
            calories: 100,
            protein: 1,
            carbs: 25,
            fat: 0.3,
          ),
          amount: 100,
          mealType: MealType.snack,
          timestamp: DateTime.utc(2026, 12, 30, 10, 0),
        );

        final f1 = nutrition.saveMealEntry(entry);
        final f2 = nutrition.saveMealEntriesBatch([entry]);
        await AwsBackupService.instance.clearLocalData();
        await Future.wait([f1, f2]);

        final mealKeys = await secure.domainKeys(
          SecureStorageDomain.nutritionHistory,
          prefix: 'meals_v1:',
        );
        expect(mealKeys, isEmpty);
      },
    );
  });

  group(
    'Batch 797 (4f2c661a): offline queue sign-out epoch & owner-bound replay guards',
    () {
      test(
        'sendTelemetry, syncAthleteState, and backupCloudDataWithConfirmation do not resurrect queue items after sign-out wipe',
        () async {
          final requestGate = Completer<http.Response>();
          final started = Completer<void>();
          int requests = 0;

          AwsSyncService.instance.allowUnconfiguredForTesting = true;
          AwsSyncService.instance.currentUserIdOverride = () => 'user-a';
          AwsSyncService.instance.analyticsConsentCheckerOverride = () async =>
              true;
          AwsSyncService.instance.setClientForTesting(
            MockClient((_) async {
              requests++;
              if (!started.isCompleted) started.complete();
              return requestGate.future;
            }),
          );

          final telemetryFuture = AwsSyncService.instance.sendTelemetry(
            sessionId: 'sess-797-a',
            maxSpeed: 14.0,
            avgHr: 152.0,
            distance: 5.0,
            durationSeconds: 1500,
            activityType: 'run',
          );
          final syncFuture = AwsSyncService.instance.syncAthleteState();
          final backupFuture = AwsSyncService.instance
              .backupCloudDataWithConfirmation({'k': 'v'});

          await started.future;
          expect(requests, greaterThanOrEqualTo(1));

          await AwsBackupService.instance.clearLocalData();
          requestGate.complete(http.Response('server error', 500));

          await Future.wait([telemetryFuture, syncFuture, backupFuture]);

          expect(OfflineMutationQueue.instance.isEmpty, isTrue);
          expect(
            SecureStorageService.instance.getString(
              OfflineMutationQueue.kQueuePrefKey,
            ),
            isNull,
          );
        },
      );

      test(
        'processQueue aborts remaining mutations and skips persistence when clearLocalData runs mid-drain',
        () async {
          final queue = OfflineMutationQueue.instance;
          await queue.init();
          await queue.enqueue(
            OfflineMutation(
              id: 'm1-797',
              action: 'sync_athlete_state',
              payload: const {'step': 1},
              timestamp: DateTime.utc(2026, 12, 30, 12, 0),
              ownerUserId: 'user-a',
            ),
          );
          await queue.enqueue(
            OfflineMutation(
              id: 'm2-797',
              action: 'sync_athlete_state',
              payload: const {'step': 2},
              timestamp: DateTime.utc(2026, 12, 30, 12, 1),
              ownerUserId: 'user-a',
            ),
          );

          final executed = <String>[];
          await queue.processQueue(
            executor: (mutation) async {
              executed.add(mutation.id);
              await AwsBackupService.instance.clearLocalData();
              return false;
            },
          );

          expect(executed, equals(<String>['m1-797']));
          expect(queue.isEmpty, isTrue);
          expect(
            SecureStorageService.instance.getString(
              OfflineMutationQueue.kQueuePrefKey,
            ),
            isNull,
          );
        },
      );

      test(
        '_doInit ignores persisted mutations when resetInMemoryState runs while init is in flight',
        () async {
          final seeded = json.encode([
            OfflineMutation(
              id: 'seeded-797',
              action: 'send_telemetry',
              payload: const {'user_id': 'user-a', 'session_id': 's1'},
              timestamp: DateTime.utc(2026, 12, 30, 12, 0),
              ownerUserId: 'user-a',
            ).toJson(),
          ]);
          await SecureStorageService.instance.putAndPurgeLegacy(
            OfflineMutationQueue.kQueuePrefKey,
            seeded,
          );
          OfflineMutationQueue.instance.resetInMemoryState();

          final initFuture = OfflineMutationQueue.instance.init();
          OfflineMutationQueue.instance.resetInMemoryState();
          await initFuture;

          expect(OfflineMutationQueue.instance.isEmpty, isTrue);
          expect(OfflineMutationQueue.instance.isInitialized, isFalse);
        },
      );

      test(
        'drainOfflineQueue drops cross-account send_telemetry without signing or HTTP POST',
        () async {
          int httpCalls = 0;
          AwsSyncService.instance.allowUnconfiguredForTesting = true;
          AwsSyncService.instance.currentUserIdOverride = () => 'user-b';
          AwsSyncService.instance.setClientForTesting(
            MockClient((_) async {
              httpCalls++;
              return http.Response('{"isValid":true}', 200);
            }),
          );

          final queue = OfflineMutationQueue.instance;
          await queue.init();
          await queue.enqueue(
            OfflineMutation(
              id: 'telemetry_cross_797',
              action: 'send_telemetry',
              payload: const {
                'user_id': 'user-a',
                'session_id': 'cross-797',
                'device_signature_id': 'dev-a',
              },
              timestamp: DateTime.utc(2026, 12, 30, 12, 0),
              priority: MutationPriority.critical,
              ownerUserId: 'user-a',
            ),
          );
          // Legacy entry missing both ownerUserId and payload user_id
          await queue.enqueue(
            OfflineMutation(
              id: 'telemetry_unowned_797',
              action: 'send_telemetry',
              payload: const {'session_id': 'unowned-797'},
              timestamp: DateTime.utc(2026, 12, 30, 12, 1),
              priority: MutationPriority.critical,
            ),
          );

          final summary = await AwsSyncService.instance.drainOfflineQueue();
          expect(httpCalls, 0);
          expect(summary.succeededCount, 2);
          expect(queue.isEmpty, isTrue);
        },
      );

      test(
        'OfflineMutation preserves backward compatibility when ownerUserId is omitted',
        () {
          final legacy = OfflineMutation.fromJson(<String, dynamic>{
            'id': 'legacy-797',
            'action': 'sync_athlete_state',
            'payload': const <String, dynamic>{'retry': true},
            'timestamp': DateTime.utc(2026, 12, 30).toIso8601String(),
          });
          expect(legacy.ownerUserId, isNull);
          expect(legacy.toJson().containsKey('ownerUserId'), isFalse);

          final owned = legacy.copyWith(ownerUserId: 'user-a');
          expect(owned.ownerUserId, 'user-a');
          expect(owned.toJson()['ownerUserId'], 'user-a');
          expect(
            OfflineMutation.fromJson(owned.toJson()).ownerUserId,
            'user-a',
          );
        },
      );

      test(
        'resetForSignOut detaches an active drain future so a new drain executes fresh',
        () async {
          final firstGate = Completer<http.Response>();
          final firstStarted = Completer<void>();
          int calls = 0;

          AwsSyncService.instance.allowUnconfiguredForTesting = true;
          AwsSyncService.instance.currentUserIdOverride = () => 'user-a';
          AwsSyncService.instance.analyticsConsentCheckerOverride = () async =>
              true;
          AwsSyncService.instance.setClientForTesting(
            MockClient((_) async {
              calls++;
              if (calls == 1) {
                if (!firstStarted.isCompleted) firstStarted.complete();
                return firstGate.future;
              }
              return http.Response('{"isValid":true}', 200);
            }),
          );

          final queue = OfflineMutationQueue.instance;
          await queue.init();
          await queue.enqueue(
            OfflineMutation(
              id: 'drain-a-797',
              action: 'send_telemetry',
              payload: const {
                'user_id': 'user-a',
                'session_id': 'drain-a',
                'device_signature_id': 'dev-a',
              },
              timestamp: DateTime.utc(2026, 12, 30, 12, 0),
              priority: MutationPriority.critical,
              ownerUserId: 'user-a',
            ),
          );

          final firstDrain = AwsSyncService.instance.drainOfflineQueue();
          await firstStarted.future;

          AwsSyncService.instance.resetForSignOut();
          OfflineMutationQueue.instance.resetInMemoryState();
          await SecureStorageService.instance.remove(
            OfflineMutationQueue.kQueuePrefKey,
          );
          AwsSyncService.instance.currentUserIdOverride = () => 'user-b';

          await queue.init();
          await queue.enqueue(
            OfflineMutation(
              id: 'drain-b-797',
              action: 'send_telemetry',
              payload: const {
                'user_id': 'user-b',
                'session_id': 'drain-b',
                'device_signature_id': 'dev-b',
              },
              timestamp: DateTime.utc(2026, 12, 30, 12, 1),
              priority: MutationPriority.critical,
              ownerUserId: 'user-b',
            ),
          );

          final secondDrain = AwsSyncService.instance.drainOfflineQueue();
          expect(identical(firstDrain, secondDrain), isFalse);

          final secondSummary = await secondDrain;
          expect(secondSummary.succeededCount, 1);
          expect(calls, 2);

          firstGate.complete(http.Response('{"isValid":true}', 200));
          await firstDrain;
        },
      );
    },
  );
}
