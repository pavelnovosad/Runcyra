import 'package:athletics_app/models/synced_activity.dart';
import 'package:athletics_app/models/training_session.dart';
import 'package:athletics_app/models/user_zones.dart';
import 'package:athletics_app/services/training/zone_calculation_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'does not derive automatic splits from distance stream when Strava laps are missing',
    () {
      final distanceBySecond = <double>[];
      double distanceKm = 0;

      for (var second = 0; second <= 750; second++) {
        distanceBySecond.add(distanceKm);
        if (second < 750) {
          distanceKm += 0.002;
        }
      }

      final activity = SyncedActivity(
        id: '1',
        stravaActivityId: '1',
        name: 'Tempo run',
        startDate: DateTime(2026, 5, 19, 18),
        activityType: ActivityType.running,
        activityTypeLabel: 'Run',
        distanceMeters: 1500,
        movingTime: const Duration(seconds: 750),
        elapsedTime: const Duration(seconds: 750),
        distanceBySecond: distanceBySecond,
        heartRateBySecond: List<double>.filled(distanceBySecond.length, 160),
        paceBySecond: List<double>.filled(distanceBySecond.length, 500),
      );

      final session = activity.toTrainingSession();

      expect(session.splitsData, isNull);
    },
  );

  test('matches running pace zones using descending pace thresholds', () {
    final service = ZoneCalculationService();
    final config = UserZoneConfig.withDefaults();

    expect(service.getZoneForPace(330, config), 1);
    expect(service.getZoneForPace(270, config), 2);
    expect(service.getZoneForPace(225, config), 3);
    expect(service.getZoneForPace(195, config), 4);
    expect(service.getZoneForPace(150, config), 5);
  });
}
