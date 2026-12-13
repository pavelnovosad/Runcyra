import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:athletics_app/models/synced_activity.dart';
import 'package:athletics_app/services/strava/strava_auth_service.dart';
import 'package:athletics_app/services/strava/strava_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({});
  });
  group('StravaEngine - Minetti Grade Adjusted Pace (GAP)', () {
    test(
      'flat terrain grade (0%) has cost ratio 1.0 and identical speed/pace',
      () {
        final actualSpeed = 4.0; // 4.0 m/s = 250 s/km (4:10/km)
        final gapSpeed = StravaService.calculateMinettiGapSpeed(
          actualSpeed,
          0.0,
        );
        expect(gapSpeed, closeTo(4.0, 0.001));

        final gapPace = StravaService.calculateMinettiGapPace(250.0, 0.0);
        expect(gapPace, closeTo(250.0, 0.001));
      },
    );

    test(
      'uphill running increases cost ratio and faster equivalent flat pace',
      () {
        final actualSpeed = 3.33; // ~5:00 min/km (300 s/km)
        // 10% uphill grade
        final gapSpeed = StravaService.calculateMinettiGapSpeed(
          actualSpeed,
          10.0,
        );
        expect(gapSpeed, greaterThan(actualSpeed));

        final gapPace = StravaService.calculateMinettiGapPace(300.0, 10.0);
        expect(gapPace, isNotNull);
        // Equivalent flat pace must be significantly faster (lower seconds)
        expect(gapPace!, lessThan(200.0));
      },
    );
  });

  group('StravaEngine - Rate Limit Tracking & Headers', () {
    test('parses Strava X-RateLimit headers and updates limits', () {
      final auth = StravaAuthService.instance;
      auth.updateRateLimitsFromHeaders({
        'X-RateLimit-Limit': '100,1000',
        'X-RateLimit-Usage': '45,210',
      });

      expect(auth.rateLimit15Min, 100);
      expect(auth.rateLimitDaily, 1000);
      expect(auth.rateLimitUsage15Min, 45);
      expect(auth.rateLimitUsageDaily, 210);
      expect(auth.isRateLimited, isFalse);
    });

    test('marks rate limited on 429 and flags isRateLimited', () {
      final auth = StravaAuthService.instance;
      auth.markRateLimited(resetIn: const Duration(minutes: 5));
      expect(auth.isRateLimited, isTrue);
      expect(auth.lastError, contains('Byl dosažen limit'));
    });
  });

  group('StravaEngine - Activity & Splits Mapping', () {
    test(
      'maps Strava workout_type, suffer_score, cadence and gear to TrainingSession',
      () {
        final json = {
          'id': 'strava_12345678',
          'stravaActivityId': '12345678',
          'name': '10k Prague Championship Race',
          'startDate': '2026-10-30T10:00:00Z',
          'activityType': 'Run',
          'activityTypeLabel': 'Running',
          'distance': 10000.0,
          'movingTime': 2400, // 40 min
          'elapsedTime': 2405,
          'workout_type': 1, // Strava Race
          'suffer_score': 135, // TRIMP Relative Effort
          'average_cadence': 184.0,
          'average_watts': 310.0,
          'gear_id': 'g998877',
          'device_name': 'Garmin Forerunner 965',
          'splits': [
            {
              'splitNumber': 1,
              'distance': 1000.0,
              'elapsedTime': 242,
              'movingTime': 240,
              'paceSeconds': 240.0,
              'cadence': 182.0,
            },
            {
              'splitNumber': 2,
              'distance': 1000.0,
              'elapsedTime': 238,
              'movingTime': 238,
              'paceSeconds': 238.0,
              'cadence': 186.0,
            },
          ],
          'splitAnalysis': {
            'fastestSplit': {'splitNumber': 2, 'pace': 238.0},
            'slowestSplit': {'splitNumber': 1, 'pace': 240.0},
            'splitTrend': 'negative_split',
            'paceConsistency': 'Vysoce konzistentní tempo',
          },
        };

        final syncedActivity = SyncedActivity.fromJson(json);
        expect(syncedActivity.isRace, isTrue);
        expect(syncedActivity.trainingTag, 'race');
        expect(syncedActivity.sufferScore, 135);
        expect(syncedActivity.averageCadence, 184.0);
        expect(syncedActivity.gearId, 'g998877');
        expect(syncedActivity.deviceName, 'Garmin Forerunner 965');
        expect(syncedActivity.splits?.length, 2);
        expect(syncedActivity.splits?.first.cadence, 182.0);

        final session = syncedActivity.toTrainingSession();
        expect(session.isRace, isTrue);
        expect(session.trainingTag, 'race');
        expect(session.equipmentId, 'g998877');
        // Suffer score 135 maps to perceived exertion 8 (hard race effort)
        expect(session.perceivedExertion, 8);
        expect(session.splitsData, isNotNull);
        expect(session.splitsData!.splits.length, 2);
        expect(session.splitsData!.splits.first.cadence, 182.0);
        expect(session.splitsData!.fastestSplitNumber, 2);
      },
    );

    test(
      'OAuth Connect URL includes read,profile:read_all,activity:read_all and auto approval prompt',
      () async {
        final auth = StravaAuthService.instance;
        auth.clientIdOverride = '999001';
        addTearDown(() => auth.clientIdOverride = null);
        final url = await auth.getConnectUrl(forceApproval: false);
        expect(url, contains('client_id=999001'));
        expect(url, contains('scope=read,profile:read_all,activity:read_all'));
        expect(url, contains('approval_prompt=auto'));

        final forceUrl = await auth.getConnectUrl(forceApproval: true);
        expect(forceUrl, contains('approval_prompt=force'));
      },
    );
  });
}
