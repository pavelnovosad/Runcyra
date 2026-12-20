import 'package:athletics_app/models/training_session.dart';
import 'package:athletics_app/models/user_profile.dart';
import 'package:athletics_app/services/aws/aws_backup_service.dart';
import 'package:athletics_app/services/equipment_intelligence_service.dart';
import 'package:athletics_app/services/security/secure_storage_service.dart';
import 'package:athletics_app/widgets/map/pace_route_colorizer.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    SecureStorageService.instance.setMockInitialized();
    EquipmentIntelligenceService.clearCache();
  });

  group('Batch 180 route colorizer & equipment intelligence', () {
    test(
      'PaceRouteColorizer.computeRouteColorData matches buildPolylines via compute()',
      () async {
        final route = List<LatLng>.generate(
          80,
          (i) => LatLng(
            latitude: 50.08 + i * 0.0002,
            longitude: 14.42 + i * 0.0002,
          ),
        );
        final paces = List<double>.generate(80, (i) => 260.0 + (i % 10) * 14.0);

        final directPolylines = PaceRouteColorizer.buildPolylines(
          route: route,
          paceBySecond: paces,
          isCycling: false,
          colorByPace: true,
        );
        final colorData = await compute(
          (args) => PaceRouteColorizer.computeRouteColorData(
            route: args.route,
            paceBySecond: args.paces,
            isCycling: false,
            colorByPace: true,
          ),
          (route: route, paces: paces),
        );
        final isolatePolylines = PaceRouteColorizer.polylinesFromSegments(
          colorData.segments,
        );

        expect(colorData.medianSample, isNotNull);
        expect(isolatePolylines.length, equals(directPolylines.length));
        for (int i = 0; i < directPolylines.length; i++) {
          expect(isolatePolylines[i].color, equals(directPolylines[i].color));
          expect(
            isolatePolylines[i].points.length,
            equals(directPolylines[i].points.length),
          );
        }
      },
    );

    test(
      'EquipmentIntelligenceService groups single-pass, caches results, and clears on sign-out',
      () async {
        final now = DateTime(2026, 12, 15);
        final shoe1 = EquipmentItem(
          id: 'shoe_1',
          name: 'Vaporfly 3',
          category: EquipmentCategory.runningShoes,
          totalDistance: 120,
          initialDistance: 20,
          addedAt: now.subtract(const Duration(days: 120)),
        );
        final shoe2 = EquipmentItem(
          id: 'shoe_2',
          name: 'Pegasus 41',
          category: EquipmentCategory.runningShoes,
          totalDistance: 300,
          initialDistance: 0,
          addedAt: now.subtract(const Duration(days: 200)),
        );
        final sessions = [
          for (int i = 0; i < 40; i++)
            TrainingSession(
              id: 'eq_run_$i',
              dateTime: now.subtract(Duration(days: i * 2)),
              activityType: ActivityType.running,
              distance: 10,
              duration: const Duration(minutes: 50),
              heartRateZone: 2,
              paceZone: 2,
              perceivedExertion: 5,
              equipmentId: i.isEven ? 'shoe_1' : 'shoe_2',
            ),
        ];
        final profile = UserProfile(
          name: 'Gear Runner',
          createdAt: now.subtract(const Duration(days: 300)),
          equipment: [shoe1, shoe2],
        );

        const service = EquipmentIntelligenceService();
        final snap1 = service.build(
          equipment: [shoe1, shoe2],
          sessions: sessions,
          profile: profile,
          now: now,
        );
        final snap2 = service.build(
          equipment: [shoe1, shoe2],
          sessions: sessions,
          profile: profile,
          now: now,
        );
        expect(identical(snap1, snap2), isTrue);
        expect(
          snap1.usageByEquipmentId['shoe_1']?.linkedDistanceKm,
          equals(200),
        );
        expect(
          snap1.usageByEquipmentId['shoe_2']?.linkedDistanceKm,
          equals(200),
        );

        await AwsBackupService.instance.clearLocalData();
        final snap3 = service.build(
          equipment: [shoe1, shoe2],
          sessions: sessions,
          profile: profile,
          now: now,
        );
        expect(identical(snap1, snap3), isFalse);
        expect(
          snap3.usageByEquipmentId['shoe_1']?.linkedDistanceKm,
          equals(200),
        );
      },
    );
  });
}
