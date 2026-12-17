import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:latlong2/latlong.dart' as ll;
import 'package:shared_preferences/shared_preferences.dart';

import 'package:athletics_app/models/chat_models.dart';
import 'package:athletics_app/models/cycle_command_models.dart';
import 'package:athletics_app/models/habit_models.dart';
import 'package:athletics_app/models/map_area.dart';
import 'package:athletics_app/models/privacy_zone.dart';
import 'package:athletics_app/models/training_session.dart';
import 'package:athletics_app/models/wellness_snapshot.dart';
import 'package:athletics_app/services/ai/ai_chat_service.dart';
import 'package:athletics_app/services/api/api_client.dart';
import 'package:athletics_app/services/aws/aws_backup_service.dart';
import 'package:athletics_app/services/habits/habit_impact_service.dart';
import 'package:athletics_app/services/habits/habit_service.dart';
import 'package:athletics_app/services/health/cycle_command_service.dart';
import 'package:athletics_app/services/map/saved_routes_service.dart';
import 'package:athletics_app/services/map/territory_capture_service.dart';
import 'package:athletics_app/services/map_service.dart';
import 'package:athletics_app/services/privacy/privacy_geofence_service.dart';
import 'package:athletics_app/services/security/secure_storage_service.dart';
import 'package:athletics_app/services/training/route_fingerprint_matcher.dart';
import 'package:athletics_app/services/wellness/hrv_readiness_diagnostic_service.dart';
import 'package:athletics_app/services/wellness/wellness_service.dart';

class _OfflineApiClient extends ApiClient {
  @override
  Future<dynamic> get(
    String endpoint, {
    Map<String, String>? queryParams,
    bool requiresAuth = true,
  }) async {
    throw Exception('offline');
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    SecureStorageService.instance.setMockInitialized(healthy: true);
    AwsBackupService.instance.disableSyncForTesting = true;
    MapService.clearCache();
    HabitService.clearCache();
    TerritoryCaptureService.instance.resetCache();
  });

  tearDown(() async {
    AwsBackupService.instance.cancelTimers();
    MapService.clearCache();
    HabitService.clearCache();
    TerritoryCaptureService.instance.resetCache();
    for (final zone in List<PrivacyZone>.from(
      PrivacyGeofenceService.instance.zones,
    )) {
      await PrivacyGeofenceService.instance.deleteZone(zone.id);
    }
  });

  group('Encrypted health & GPS storage classification (da26820e)', () {
    test(
      'marks newly encrypted health and GPS keys as secure & device-only',
      () {
        const expectedKeys = <String>[
          'cycle_command_settings_v1',
          'cycle_command_logs_v1',
          'hrv_readiness_history_v1',
          'wellness_last_detected_sources',
          'wellness_day_annotation_2026-12-16',
          'habit_definitions_v1',
          'habit_logs_v1',
          'recovery_checkins_v1',
          'map_areas',
          'runcyra_saved_routes_v1',
        ];

        for (final key in expectedKeys) {
          expect(
            SecureStorageService.instance.isSecureKey(key),
            isTrue,
            reason: '$key should be classified as secure',
          );
          expect(
            SecureStorageService.instance.isDeviceOnlySecretKey(key),
            isTrue,
            reason: '$key should stay device-only (excluded from cloud backup)',
          );
        }
      },
    );

    test(
      'AwsBackupService excludes map_areas and wellness annotations',
      () async {
        await SecureStorageService.instance.put(
          'user_profile',
          '{"name":"Run"}',
        );
        await SecureStorageService.instance.put('map_areas', <String>[
          '{"id":"a1"}',
        ]);
        await SecureStorageService.instance.put('gps_routes', <String>[
          '{"id":"r1"}',
        ]);
        await SecureStorageService.instance.put(
          'wellness_day_annotation_2026-12-16',
          '{"tags":["tired"],"note":"private"}',
        );
        await SecureStorageService.instance.put(
          'habit_logs_v1',
          '[{"id":"h1"}]',
        );

        final captured = await AwsBackupService.instance
            .captureLocalStateForTesting();

        expect(captured.containsKey('user_profile'), isTrue);
        expect(captured.containsKey('map_areas'), isFalse);
        expect(captured.containsKey('gps_routes'), isFalse);
        expect(
          captured.containsKey('wellness_day_annotation_2026-12-16'),
          isFalse,
        );
        expect(captured.containsKey('habit_logs_v1'), isFalse);
      },
    );
  });

  group('Services store health/GPS state in SecureStorageService only', () {
    test(
      'CycleCommandService stores & migrates without leaving SharedPreferences',
      () async {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(
          'cycle_command_logs_v1',
          jsonEncode(<Map<String, dynamic>>[
            CycleLogEntry(
              id: 'legacy-log-1',
              date: DateTime(2026, 12, 10),
              flowLevel: 2,
              symptoms: const <String>['cramps'],
              note: 'legacy',
            ).toJson(),
          ]),
        );

        final service = CycleCommandService();
        final migratedLogs = await service.loadLogs();
        expect(migratedLogs, hasLength(1));
        expect(migratedLogs.first.id, 'legacy-log-1');
        expect(prefs.getString('cycle_command_logs_v1'), isNull);
        expect(
          SecureStorageService.instance.getString('cycle_command_logs_v1'),
          isNotNull,
        );

        final settings = CycleCommandSettings(
          lastCycleStart: DateTime(2026, 12, 1),
          cycleLengthDays: 29,
          periodLengthDays: 5,
        );
        await service.saveSettings(settings);

        expect(prefs.getString('cycle_command_settings_v1'), isNull);
        expect(
          SecureStorageService.instance.getString('cycle_command_settings_v1'),
          contains('29'),
        );
      },
    );

    test(
      'HrvReadinessDiagnosticService persists HRV history in SecureStorageService',
      () async {
        final service = HrvReadinessDiagnosticService.instance;
        service.evaluateRrIntervals(
          rrIntervalsMs: const <double>[
            980,
            1010,
            995,
            1020,
            1005,
            990,
            1015,
            1000,
            1025,
            985,
            1012,
            998,
          ],
          timestamp: DateTime(2026, 12, 16, 7, 30),
        );
        await Future<void>.delayed(const Duration(milliseconds: 50));

        final prefs = await SharedPreferences.getInstance();
        expect(prefs.getString('hrv_readiness_history_v1'), isNull);
        final stored = SecureStorageService.instance.getString(
          'hrv_readiness_history_v1',
        );
        expect(stored, isNotNull);
        expect(stored, contains('2026-12-16'));
      },
    );

    test(
      'WellnessService persists and migrates day annotations in SecureStorageService',
      () async {
        final prefs = await SharedPreferences.getInstance();
        final legacyDate = DateTime(2026, 12, 15);
        await prefs.setString(
          'wellness_day_annotation_2026-12-15',
          '{"tags":["travel"],"note":"migrated flight"}',
        );

        final service = WellnessService.instance;
        final migrated = await service.loadDayAnnotation(legacyDate);
        expect(migrated.note, 'migrated flight');
        expect(migrated.tags, const <String>['travel']);
        expect(prefs.getString('wellness_day_annotation_2026-12-15'), isNull);
        expect(
          SecureStorageService.instance.getString(
            'wellness_day_annotation_2026-12-15',
          ),
          contains('migrated flight'),
        );

        final date = DateTime(2026, 12, 16);
        await service.saveDayAnnotation(
          WellnessDayAnnotation(
            date: date,
            tags: const <String>['soreness'],
            note: 'heavy legs',
          ),
        );

        expect(prefs.getString('wellness_day_annotation_2026-12-16'), isNull);
        final stored = SecureStorageService.instance.getString(
          'wellness_day_annotation_2026-12-16',
        );
        expect(stored, contains('heavy legs'));
      },
    );

    test(
      'HabitService persists habits and recovery check-ins in SecureStorageService',
      () async {
        final service = HabitService();
        await service.getHabits();
        await service.saveRecoveryCheckIn(
          RecoveryCheckIn(
            date: DateTime(2026, 12, 16),
            energy: 4,
            mood: 5,
            soreness: 2,
            stress: 2,
            sleepQuality: 4,
            note: 'fresh',
          ),
        );

        final prefs = await SharedPreferences.getInstance();
        expect(prefs.getString('habit_definitions_v1'), isNull);
        expect(prefs.getString('recovery_checkins_v1'), isNull);
        expect(
          SecureStorageService.instance.getString('habit_definitions_v1'),
          isNotNull,
        );
        expect(
          SecureStorageService.instance.getString('recovery_checkins_v1'),
          contains('fresh'),
        );
      },
    );

    test(
      'SavedRoutesService stores GPX routes encrypted and migrates legacy prefs',
      () async {
        final prefs = await SharedPreferences.getInstance();
        const service = SavedRoutesService();
        final route = SavedRoute(
          id: 'route-enc-1',
          name: 'Vltava Loop',
          distanceKm: 10.2,
          elevationGainMeters: 90,
          activityType: ActivityType.running,
          savedAt: DateTime(2026, 12, 16, 8),
          source: 'planner',
          points: <LatLng>[
            LatLng(latitude: 50.0800, longitude: 14.4200),
            LatLng(latitude: 50.0900, longitude: 14.4300),
          ],
        );
        await prefs.setStringList(SavedRoutesService.storageKey, <String>[
          jsonEncode(route.toJson()),
        ]);

        final loaded = await service.loadAll();
        expect(loaded, hasLength(1));
        expect(loaded.first.id, 'route-enc-1');
        expect(prefs.getStringList(SavedRoutesService.storageKey), isNull);
        expect(
          SecureStorageService.instance.getStringList(
            SavedRoutesService.storageKey,
          ),
          hasLength(1),
        );

        await service.save(route);
        expect(prefs.getStringList(SavedRoutesService.storageKey), isNull);
      },
    );

    test(
      'MapService stores routes/areas encrypted and masks PrivacyZone coordinates from MapArea polygons',
      () async {
        await PrivacyGeofenceService.instance.saveZone(
          PrivacyZone.createDefault(
            id: 'home-zone',
            latitude: 50.0800,
            longitude: 14.4200,
            radiusMeters: 150.0,
          ),
        );

        final mapService = MapService();
        final routes = <GpsRoute>[
          GpsRoute(
            id: 'gps-privacy-1',
            isClosedLoop: true,
            points: const <ll.LatLng>[
              ll.LatLng(50.0800, 14.4200), // Inside home PrivacyZone
              ll.LatLng(50.0802, 14.4202), // Inside home PrivacyZone
              ll.LatLng(50.0950, 14.4200), // Outside
              ll.LatLng(50.0950, 14.4400), // Outside
              ll.LatLng(50.0850, 14.4400), // Outside
              ll.LatLng(50.0801, 14.4201), // Inside home PrivacyZone
            ],
          ),
        ];

        await mapService.saveRoutes(routes);
        final areas = await mapService.detectAreas();
        await mapService.saveAreas(areas);

        final prefs = await SharedPreferences.getInstance();
        expect(prefs.getStringList('gps_routes'), isNull);
        expect(prefs.getStringList('map_areas'), isNull);
        expect(
          SecureStorageService.instance.getStringList('gps_routes'),
          hasLength(1),
        );
        expect(
          SecureStorageService.instance.getStringList('map_areas'),
          hasLength(1),
        );

        expect(areas, hasLength(1));
        final boundary = areas.first.boundary;
        expect(boundary, hasLength(3));
        for (final point in boundary) {
          expect(
            PrivacyGeofenceService.instance.isPointInsideAnyZone(
              point.latitude,
              point.longitude,
            ),
            isFalse,
            reason:
                'MapArea polygon must not retain coordinates inside PrivacyZone',
          );
        }
      },
    );
  });

  group('Territory, AI chat, habit impact & route cluster encryption (e2eb0459)', () {
    test(
      'classifies all 12 keys + ai_chat_messages_cache_ as secure and device-only',
      () async {
        const e2ebKeys = <String>[
          'territory_capture_v1_player',
          'territory_capture_v1_rivals',
          'territory_capture_v1_events',
          'territory_capture_v1_processed',
          'territory_capture_v1_color',
          'territory_capture_v1_stolen_m2',
          'territory_capture_v2_anchor',
          'ai_chat_local_user_id',
          'ai_chat_sessions_cache',
          'ai_chat_messages_cache_test-session',
          'ai_athlete_story_cache',
          'whoop_habit_impact_checkins_v1',
          'runcyra_matched_route_clusters_v1',
        ];

        for (final key in e2ebKeys) {
          expect(
            SecureStorageService.instance.isSecureKey(key),
            isTrue,
            reason: '$key should be encrypted in SecureStorageService',
          );
          expect(
            SecureStorageService.instance.isDeviceOnlySecretKey(key),
            isTrue,
            reason: '$key must stay device-only',
          );
          await SecureStorageService.instance.put(key, 'sensitive-$key');
        }

        await SecureStorageService.instance.put(
          'user_profile',
          '{"name":"Run"}',
        );
        final captured = await AwsBackupService.instance
            .captureLocalStateForTesting();
        expect(captured.containsKey('user_profile'), isTrue);
        for (final key in e2ebKeys) {
          expect(
            captured.containsKey(key),
            isFalse,
            reason: '$key must be excluded from cloud backup',
          );
        }
      },
    );

    test(
      'TerritoryCaptureService persists encrypted, suppresses rgeocode inside PrivacyZone, and rounds outside to 3 decimals',
      () async {
        await PrivacyGeofenceService.instance.saveZone(
          PrivacyZone.createDefault(
            id: 'home-rgeocode-zone',
            latitude: 50.0800,
            longitude: 14.4200,
            radiusMeters: 200.0,
          ),
        );

        final service = TerritoryCaptureService.instance;
        int httpCalls = 0;
        String? seenLat;
        String? seenLon;
        final client = MockClient((request) async {
          httpCalls++;
          seenLat = request.url.queryParameters['lat'];
          seenLon = request.url.queryParameters['lon'];
          return http.Response(
            jsonEncode(<String, dynamic>{
              'items': <Map<String, String>>[
                <String, String>{'name': 'Stromovka', 'location': 'Praha 7'},
              ],
            }),
            200,
            headers: <String, String>{'content-type': 'application/json'},
          );
        });

        final insideName = await service.resolveZoneName(
          const ll.LatLng(50.0801, 14.4201),
          client: client,
          apiKey: 'test-mapy-key',
        );
        expect(insideName, isNull);
        expect(httpCalls, 0);

        final outsideName = await service.resolveZoneName(
          const ll.LatLng(50.111234, 14.511987),
          client: client,
          apiKey: 'test-mapy-key',
        );
        expect(outsideName, 'Stromovka');
        expect(httpCalls, 1);
        expect(seenLat, '50.111');
        expect(seenLon, '14.512');

        await service.loadSnapshot(
          anchor: const ll.LatLng(50.123456, 14.567891),
          routes: <GpsRoute>[
            GpsRoute(
              id: 'route-ter-1',
              isClosedLoop: true,
              points: const <ll.LatLng>[
                ll.LatLng(50.1200, 14.5600),
                ll.LatLng(50.1220, 14.5600),
                ll.LatLng(50.1220, 14.5630),
                ll.LatLng(50.1200, 14.5630),
                ll.LatLng(50.1200, 14.5600),
              ],
            ),
          ],
        );

        final prefs = await SharedPreferences.getInstance();
        expect(prefs.getString('territory_capture_v1_player'), isNull);
        expect(prefs.getString('territory_capture_v1_rivals'), isNull);
        expect(prefs.getString('territory_capture_v1_events'), isNull);
        expect(prefs.getStringList('territory_capture_v1_processed'), isNull);
        expect(prefs.getString('territory_capture_v1_color'), isNull);
        expect(prefs.getDouble('territory_capture_v1_stolen_m2'), isNull);
        expect(prefs.getBool('territory_capture_v2_anchor'), isNull);

        expect(
          SecureStorageService.instance.getString(
            'territory_capture_v1_rivals',
          ),
          isNotNull,
        );
        expect(
          SecureStorageService.instance.get('territory_capture_v2_anchor'),
          isTrue,
        );
      },
    );

    test(
      'AiChatService migrates and persists local id, sessions, messages, and story in SecureStorageService',
      () async {
        final prefs = await SharedPreferences.getInstance();
        final now = DateTime(2026, 12, 16, 9, 0);
        await prefs.setString('ai_chat_local_user_id', 'legacy-local-id');
        await prefs.setString(
          'ai_chat_sessions_cache',
          jsonEncode(<Map<String, dynamic>>[
            ChatSession(
              id: 'sess-1',
              userId: 'u-1',
              title: 'Tempo Check',
              createdAt: now,
              updatedAt: now,
            ).toJson(),
          ]),
        );
        await prefs.setString(
          'ai_chat_messages_cache_sess-1',
          jsonEncode(<Map<String, dynamic>>[
            ChatMessage(
              id: 'msg-1',
              sessionId: 'sess-1',
              sender: 'coach',
              message: 'Keep Zone 2 steady.',
              createdAt: now,
            ).toJson(),
          ]),
        );
        await prefs.setString(
          'ai_athlete_story_cache',
          jsonEncode(<String, dynamic>{
            'story': 'Consistent week',
            'stats': <String, Object>{
              'runsCount': 4,
              'totalDistanceKm': 42.0,
              'totalTimeFormatted': '3h 20m',
              'totalTss': 210,
              'acwr': 1.05,
              'avgHeartRate': 148,
            },
          }),
        );

        final resolvedId = await AiChatService.resolveChatUserId();
        expect(resolvedId, 'legacy-local-id');
        expect(prefs.getString('ai_chat_local_user_id'), isNull);
        expect(
          SecureStorageService.instance.getString('ai_chat_local_user_id'),
          'legacy-local-id',
        );

        final chatService = AiChatService(apiClient: _OfflineApiClient());
        final sessions = await chatService.getSessions('u-1');
        expect(sessions.single.title, 'Tempo Check');
        expect(prefs.getString('ai_chat_sessions_cache'), isNull);
        expect(
          SecureStorageService.instance.getString('ai_chat_sessions_cache'),
          contains('Tempo Check'),
        );

        final messages = await chatService.getMessages('sess-1');
        expect(messages.single.message, 'Keep Zone 2 steady.');
        expect(prefs.getString('ai_chat_messages_cache_sess-1'), isNull);
        expect(
          SecureStorageService.instance.getString(
            'ai_chat_messages_cache_sess-1',
          ),
          contains('Keep Zone 2 steady.'),
        );

        final story = await chatService.getAthleteStory('u-1');
        expect(story.story, 'Consistent week');
        expect(prefs.getString('ai_athlete_story_cache'), isNull);
        expect(
          SecureStorageService.instance.getString('ai_athlete_story_cache'),
          contains('Consistent week'),
        );
      },
    );

    test(
      'HabitImpactService persists check-ins in SecureStorageService and purges legacy prefs',
      () async {
        final prefs = await SharedPreferences.getInstance();
        final date = DateTime(2026, 12, 16);
        await prefs.setString(
          'whoop_habit_impact_checkins_v1',
          jsonEncode(<Map<String, dynamic>>[
            HabitCheckInEntry(
              date: date,
              caffeineAfter14: true,
              magnesiumSupplements: true,
            ).toJson(),
          ]),
        );

        final service = HabitImpactService.instance;
        final loaded = await service.getCheckIns();
        expect(loaded, hasLength(1));
        expect(loaded.first.caffeineAfter14, isTrue);
        expect(prefs.getString('whoop_habit_impact_checkins_v1'), isNull);
        expect(
          SecureStorageService.instance.getString(
            'whoop_habit_impact_checkins_v1',
          ),
          isNotNull,
        );

        await service.saveCheckIn(
          HabitCheckInEntry(date: date, coldShower: true),
        );
        expect(prefs.getString('whoop_habit_impact_checkins_v1'), isNull);
        expect(
          SecureStorageService.instance.getString(
            'whoop_habit_impact_checkins_v1',
          ),
          isNotNull,
        );
      },
    );

    test(
      'RouteFingerprintMatcher stores matched route clusters in SecureStorageService only',
      () async {
        final session = TrainingSession(
          id: 'rfm-session-1',
          dateTime: DateTime(2026, 12, 16, 7, 0),
          distance: 5.0,
          duration: const Duration(minutes: 25),
          heartRateZone: 2,
          paceZone: 2,
          perceivedExertion: 5,
          route: <LatLng>[
            LatLng(latitude: 50.090, longitude: 14.410),
            LatLng(latitude: 50.095, longitude: 14.415),
            LatLng(latitude: 50.100, longitude: 14.420),
          ],
        );

        final cluster = await RouteFingerprintMatcher.matchOrClusterSession(
          session,
        );
        expect(cluster.effortsList, isNotEmpty);

        final prefs = await SharedPreferences.getInstance();
        expect(prefs.getString('runcyra_matched_route_clusters_v1'), isNull);
        expect(
          SecureStorageService.instance.getString(
            'runcyra_matched_route_clusters_v1',
          ),
          contains('rfm-session-1'),
        );

        final reloaded = await RouteFingerprintMatcher.getClusters();
        expect(reloaded, isNotEmpty);
      },
    );

    test(
      'preserves legacy SharedPreferences keys when SecureStorageService is unhealthy (memory fallback)',
      () async {
        SharedPreferences.setMockInitialValues(<String, Object>{
          'habit_definitions_v1': '[{"id":"h1"}]',
          'gps_routes': <String>['{"id":"r1"}'],
          'territory_capture_v1_stolen_m2': 42.5,
          'territory_capture_v2_anchor': true,
          'coach_profile_v2': '{"goal":"5k"}',
        });
        SecureStorageService.instance.setMockInitialized(healthy: false);
        expect(SecureStorageService.instance.isHealthy, isFalse);

        final strVal = await SecureStorageService.instance.getStringMigrated(
          'habit_definitions_v1',
        );
        final listVal = await SecureStorageService.instance
            .getStringListMigrated('gps_routes');
        final dblVal = await SecureStorageService.instance.getDoubleMigrated(
          'territory_capture_v1_stolen_m2',
        );
        final boolVal = await SecureStorageService.instance.getBoolMigrated(
          'territory_capture_v2_anchor',
        );
        await SecureStorageService.instance.putAndPurgeLegacy(
          'coach_profile_v2',
          '{"goal":"10k"}',
        );

        expect(strVal, '[{"id":"h1"}]');
        expect(listVal, <String>['{"id":"r1"}']);
        expect(dblVal, 42.5);
        expect(boolVal, isTrue);

        final prefs = await SharedPreferences.getInstance();
        expect(prefs.getString('habit_definitions_v1'), '[{"id":"h1"}]');
        expect(prefs.getStringList('gps_routes'), <String>['{"id":"r1"}']);
        expect(prefs.getDouble('territory_capture_v1_stolen_m2'), 42.5);
        expect(prefs.getBool('territory_capture_v2_anchor'), isTrue);
        expect(prefs.getString('coach_profile_v2'), '{"goal":"5k"}');
      },
    );
  });
}
