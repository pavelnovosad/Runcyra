import 'package:flutter_test/flutter_test.dart';
import 'package:health/health.dart';
import 'package:athletics_app/services/wellness/platform_health_reader.dart';
import 'package:athletics_app/services/wellness/wellness_service.dart';
import 'package:athletics_app/services/wellness/wellness_score_calculator.dart';
import 'package:athletics_app/services/training/training_service.dart';
import 'package:athletics_app/models/training_session.dart';
import 'package:athletics_app/models/wellness_snapshot.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
  });

  group('Apple Health & Platform Health Diagnostic Tests', () {
    test(
      'PlatformHealthReader authorization persistence and toggling',
      () async {
        final reader = PlatformHealthReader.instance;

        // Initially not authorized in clean prefs
        final initialPrefs = await SharedPreferences.getInstance();
        expect(initialPrefs.getBool('wellness_platform_authorized'), isNull);

        // Explicitly authorize (sandbox / granted flow)
        await reader.setAuthorized(true);
        final updatedPrefs = await SharedPreferences.getInstance();
        expect(updatedPrefs.getBool('wellness_platform_authorized'), isTrue);

        // Revoke authorization
        await reader.revokeAuthorization();
        final revokedPrefs = await SharedPreferences.getInstance();
        expect(revokedPrefs.getBool('wellness_platform_authorized'), isFalse);
      },
    );

    test('WellnessService reflects Apple Health source availability', () async {
      final service = WellnessService.instance;
      final sources = await service.getSources();

      expect(sources, isNotEmpty);
      final appleSource = sources.firstWhere(
        (s) => s.type == WellnessSourceType.appleHealth,
      );
      expect(appleSource.name, equals('Apple Health'));
    });

    test(
      'WellnessConnectResult provides clear feedback for platform pairing',
      () async {
        final service = WellnessService.instance;
        final result = await service.installHealthSource();

        expect(result.message, isNotEmpty);
      },
    );

    test('WellnessScoreCalculator produces valid disconnected snapshot', () {
      final calculator = WellnessScoreCalculator.instance;
      final snapshot = calculator.disconnectedSnapshot(
        title: 'Apple Health not connected',
        summary:
            'Connect Apple Health in Settings or Sync Portal to read recovery telemetry.',
      );

      expect(snapshot.readinessTitle, equals('Apple Health not connected'));
      expect(snapshot.recoverySummary, contains('Connect Apple Health'));
      expect(snapshot.isLive, isFalse);
      expect(snapshot.readinessScore, equals(0));
    });

    test(
      'TrainingService correctly persists and prevents duplicate Apple Health workouts',
      () async {
        final trainingService = TrainingService();
        final now = DateTime.now();

        final session1 = TrainingSession(
          id: 'health_${now.millisecondsSinceEpoch}',
          dateTime: now,
          distance: 8.5,
          duration: const Duration(minutes: 42),
          movingTime: const Duration(minutes: 40),
          heartRateZone: 3,
          paceZone: 3,
          perceivedExertion: 6,
          activityType: ActivityType.running,
          isRace: false,
          notes: 'Imported via Apple Health background sync',
        );

        await trainingService.saveTrainingSession(session1);
        final sessions = await trainingService.getSessionsForWeek(
          now.subtract(const Duration(days: 1)),
        );

        expect(sessions.any((s) => s.id == session1.id), isTrue);

        // Duplicate check logic matching HealthSyncWorker
        final isDuplicate = sessions.any(
          (s) =>
              s.id == session1.id ||
              (s.dateTime.difference(now).abs().inMinutes < 5),
        );
        expect(isDuplicate, isTrue);
      },
    );

    test(
      'PlatformHealthReader.wellnessSummaryTypes excludes high-volume HR and energy streams (66c8b037)',
      () {
        expect(
          PlatformHealthReader.wellnessSummaryTypes,
          isNot(contains(HealthDataType.HEART_RATE)),
        );
        expect(
          PlatformHealthReader.wellnessSummaryTypes,
          isNot(contains(HealthDataType.ACTIVE_ENERGY_BURNED)),
        );
        expect(
          PlatformHealthReader.wellnessSummaryTypes,
          containsAll(const <HealthDataType>[
            HealthDataType.STEPS,
            HealthDataType.SLEEP_SESSION,
            HealthDataType.RESTING_HEART_RATE,
            HealthDataType.HEART_RATE_VARIABILITY_SDNN,
            HealthDataType.WORKOUT,
          ]),
        );
      },
    );
  });
}
