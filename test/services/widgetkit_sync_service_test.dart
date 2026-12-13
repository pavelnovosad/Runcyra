import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:athletics_app/models/training_session.dart';
import 'package:athletics_app/models/user_profile.dart';
import 'package:athletics_app/services/native/widgetkit_sync_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    WidgetKitSyncService.instance.resetThrottleForTesting();
  });

  TrainingSession makeRun({
    required String id,
    required DateTime dateTime,
    required double distanceKm,
    double? averagePace,
  }) {
    return TrainingSession(
      id: id,
      dateTime: dateTime,
      activityType: ActivityType.running,
      distance: distanceKm,
      duration: Duration(minutes: (distanceKm * 5).round()),
      averagePace: averagePace,
      heartRateZone: 3,
      paceZone: 3,
      perceivedExertion: 6,
    );
  }

  group('WidgetKitSyncService', () {
    final profile = UserProfile(
      name: 'Eliška Běžkyně',
      createdAt: DateTime(2026, 1, 1),
    );

    test(
      'buckets Mon-Sun weeklyVolumes accurately and formats primary metrics',
      () {
        // Wednesday 2026-11-25 (Monday is 2026-11-23, Sunday is 2026-11-29)
        final refNow = DateTime(2026, 11, 25, 18, 0);
        final sessions = <TrainingSession>[
          // Previous week -> must be excluded from this week's bars
          makeRun(
            id: 'prev',
            dateTime: DateTime(2026, 11, 22, 10, 0),
            distanceKm: 15.0,
            averagePace: 320,
          ),
          // Monday
          makeRun(
            id: 'mon',
            dateTime: DateTime(2026, 11, 23, 7, 30),
            distanceKm: 8.4,
            averagePace: 300,
          ),
          // Wednesday (two runs)
          makeRun(
            id: 'wed1',
            dateTime: DateTime(2026, 11, 25, 6, 45),
            distanceKm: 5.0,
            averagePace: 295,
          ),
          makeRun(
            id: 'wed2',
            dateTime: DateTime(2026, 11, 25, 17, 15),
            distanceKm: 4.2,
            averagePace: 280,
          ),
        ];

        final snapshot = WidgetKitSyncService.buildSnapshot(
          profile: profile,
          sessions: sessions,
          recoveryScore: 82,
          now: refNow,
        );

        expect(
          snapshot.weeklyVolumes,
          equals(<double>[8.4, 0.0, 9.2, 0.0, 0.0, 0.0, 0.0]),
        );
        expect(snapshot.weeklyDistanceKm, closeTo(17.6, 0.001));
        expect(snapshot.recoveryScore, 82);
        expect(snapshot.presets.first.primaryMetric, '17.6 km');
        expect(snapshot.presets.first.secondaryMetric, 'Tempo 4:40 /km');
        expect(snapshot.presets.first.priorityLabel, 'VYSOKÁ PŘIPRAVENOST');
      },
    );

    test(
      'persists recoveryScore and weeklyVolumes into AppGroup fallback payload',
      () async {
        final refNow = DateTime(2026, 11, 25, 12, 0);
        final sessions = <TrainingSession>[
          makeRun(
            id: 'run1',
            dateTime: DateTime(2026, 11, 24, 8, 0),
            distanceKm: 10.5,
            averagePace: 305,
          ),
        ];

        await WidgetKitSyncService.instance.syncFromLiveData(
          profile: profile,
          sessions: sessions,
          recoveryScore: 74,
          now: refNow,
          force: true,
        );

        final prefs = await SharedPreferences.getInstance();
        final raw = prefs.getString('native_surface_export_payload_v1');
        expect(raw, isNotNull);

        final decoded = jsonDecode(raw!) as Map<String, dynamic>;
        expect(decoded['athleteName'], 'Eliška Běžkyně');
        expect(decoded['recoveryScore'], 74);
        expect(
          decoded['weeklyVolumes'],
          equals(<dynamic>[0.0, 10.5, 0.0, 0.0, 0.0, 0.0, 0.0]),
        );
        expect((decoded['surfaces'] as List).length, 2);
      },
    );
  });
}
