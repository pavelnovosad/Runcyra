import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart' as ll;
import 'package:shared_preferences/shared_preferences.dart';

import 'package:athletics_app/models/cycle_command_models.dart';
import 'package:athletics_app/models/habit_models.dart';
import 'package:athletics_app/models/map_area.dart';
import 'package:athletics_app/models/privacy_zone.dart';
import 'package:athletics_app/models/training_session.dart';
import 'package:athletics_app/models/wellness_snapshot.dart';
import 'package:athletics_app/services/aws/aws_backup_service.dart';
import 'package:athletics_app/services/habits/habit_service.dart';
import 'package:athletics_app/services/health/cycle_command_service.dart';
import 'package:athletics_app/services/map/saved_routes_service.dart';
import 'package:athletics_app/services/map_service.dart';
import 'package:athletics_app/services/privacy/privacy_geofence_service.dart';
import 'package:athletics_app/services/security/secure_storage_service.dart';
import 'package:athletics_app/services/wellness/hrv_readiness_diagnostic_service.dart';
import 'package:athletics_app/services/wellness/wellness_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    SecureStorageService.instance.setMockInitialized();
    AwsBackupService.instance.disableSyncForTesting = true;
    MapService.clearCache();
    HabitService.clearCache();
  });

  tearDown(() async {
    AwsBackupService.instance.cancelTimers();
    MapService.clearCache();
    HabitService.clearCache();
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
}
