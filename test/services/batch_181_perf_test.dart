import 'dart:convert';

import 'package:athletics_app/models/map_area.dart';
import 'package:athletics_app/models/training_plan.dart';
import 'package:athletics_app/models/training_session.dart';
import 'package:athletics_app/models/user_profile.dart';
import 'package:athletics_app/services/aws/aws_backup_service.dart';
import 'package:athletics_app/services/map/personal_heatmap_service.dart';
import 'package:athletics_app/services/map_service.dart';
import 'package:athletics_app/services/security/secure_storage_service.dart';
import 'package:athletics_app/services/training/garmin_race_time_predictor_service.dart';
import 'package:athletics_app/services/training/training_plan_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart' as ll;
import 'package:shared_preferences/shared_preferences.dart';

TrainingSession _makeRun({
  required String id,
  required DateTime dateTime,
  double distanceKm = 10.0,
  int durationMinutes = 48,
  double averageHeartRate = 158,
}) {
  return TrainingSession(
    id: id,
    dateTime: dateTime,
    activityType: ActivityType.running,
    distance: distanceKm,
    duration: Duration(minutes: durationMinutes),
    averagePace: (durationMinutes * 60) / distanceKm,
    averageHeartRate: averageHeartRate,
    heartRateZone: 3,
    paceZone: 3,
    perceivedExertion: 6,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    SecureStorageService.instance.setMockInitialized();
    GarminRaceTimePredictorService.clearCache();
    TrainingPlanService.clearCache();
    MapService.clearCache();
    PersonalHeatmapService.instance.clearCache();
  });

  group('Batch 181 predictor, coach & map performance', () {
    test(
      'GarminRaceTimePredictorService caches predictions and clears on clearLocalData',
      () async {
        final service = GarminRaceTimePredictorService.instance;
        final now = DateTime(2026, 12, 20, 9, 0);
        final sessions = [
          for (int i = 0; i < 14; i++)
            _makeRun(
              id: 'pred_$i',
              dateTime: now.subtract(Duration(days: i * 4)),
              distanceKm: 8.0 + (i % 5),
              durationMinutes: 40 + (i % 4) * 3,
              averageHeartRate: 152 + (i % 6),
            ),
        ];
        final profile = UserProfile(
          name: 'Test Runner',
          birthYear: 1990,
          createdAt: now.subtract(const Duration(days: 365)),
        );

        final first = service.predict(
          allSessions: sessions,
          profile: profile,
          referenceDate: now,
        );
        final second = service.predict(
          allSessions: sessions,
          profile: profile,
          referenceDate: now,
        );

        expect(identical(first, second), isTrue);
        expect(first.predictions.length, 4);
        expect(first.effectiveVo2max, greaterThanOrEqualTo(30.0));
        expect(first.recentWeeklyMileageKm, greaterThan(0.0));

        await AwsBackupService.instance.clearLocalData();

        final afterClear = service.predict(
          allSessions: sessions,
          profile: profile,
          referenceDate: now,
        );
        expect(identical(first, afterClear), isFalse);
        expect(
          afterClear.fiveKm.predictedDuration,
          first.fiveKm.predictedDuration,
        );
      },
    );

    test(
      'TrainingPlanService caches coach profile and check-ins and clears on clearLocalData',
      () async {
        final service = TrainingPlanService();
        final defaultProfile = await service.getCoachProfile();
        final updatedProfile = defaultProfile.copyWith(
          athleteName: 'Batch 181 Athlete',
          currentWeeklyRunKm: 55.0,
        );

        await service.saveCoachProfile(updatedProfile);
        final loaded1 = await service.getCoachProfile();
        final loaded2 = await service.getCoachProfile();
        expect(identical(loaded1, loaded2), isTrue);
        expect(loaded1.athleteName, 'Batch 181 Athlete');

        final day1 = DateTime(2026, 12, 19);
        final day2 = DateTime(2026, 12, 20);
        await service.saveCoachCheckIn(
          CoachDailyCheckIn(
            date: day1,
            sleepQuality: 4,
            soreness: 2,
            stress: 2,
            motivation: 4,
            hasPain: false,
            feelsIll: false,
          ),
        );
        await service.saveCoachCheckIn(
          CoachDailyCheckIn(
            date: day2,
            sleepQuality: 5,
            soreness: 1,
            stress: 1,
            motivation: 5,
            hasPain: false,
            feelsIll: false,
            note: 'Fresh legs',
          ),
        );

        final loadedDay1 = await service.getCoachCheckIn(day1);
        final loadedDay2 = await service.getCoachCheckIn(day2);
        expect(loadedDay1?.sleepQuality, 4);
        expect(loadedDay2?.note, 'Fresh legs');

        await AwsBackupService.instance.clearLocalData();
        final afterClear = await service.getCoachCheckIn(day2);
        expect(afterClear, isNull);
      },
    );

    test(
      'MapService decodes large route and area lists (>4KB) via isolate and caches them',
      () async {
        final densePoints = List<ll.LatLng>.generate(
          160,
          (i) => ll.LatLng(50.0755 + i * 0.0002, 14.4378 + (i % 7) * 0.0002),
        );
        final route = GpsRoute(
          id: 'dense_route_181',
          activityType: 'running',
          points: densePoints,
          isClosedLoop: false,
          recordedAt: DateTime(2026, 12, 18),
        );
        final area = MapArea(
          id: 'dense_area_181',
          boundary: densePoints,
          areaKm2: 1.25,
          createdAt: DateTime(2026, 12, 18),
          color: '#34C759',
        );

        final routeJson = jsonEncode(route.toJson());
        final areaJson = jsonEncode(area.toJson());
        expect(routeJson.length, greaterThanOrEqualTo(4096));
        expect(areaJson.length, greaterThanOrEqualTo(4096));

        final mapService = MapService();
        await mapService.saveRoutes([route]);
        await mapService.saveAreas([area]);
        MapService.clearCache();

        final routes1 = await mapService.getAllRoutes();
        final routes2 = await mapService.getAllRoutes();
        expect(routes1.length, 1);
        expect(routes1.first.id, 'dense_route_181');
        expect(routes1.first.points.length, 160);
        expect(routes2.length, 1);

        final areas1 = await mapService.getAllAreas();
        final areas2 = await mapService.getAllAreas();
        expect(areas1.length, 1);
        expect(areas1.first.id, 'dense_area_181');
        expect(areas1.first.boundary.length, 160);
        expect(areas2.length, 1);

        MapService.clearCache();
        expect(await mapService.getAllRoutes(), hasLength(1));
      },
    );
  });
}
