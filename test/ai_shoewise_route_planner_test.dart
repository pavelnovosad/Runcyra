import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:athletics_app/models/user_profile.dart';
import 'package:athletics_app/models/training_session.dart';
import 'package:athletics_app/services/map/ai_shoewise_route_planner_service.dart';
import 'package:athletics_app/services/privacy/privacy_geofence_service.dart';
import 'package:athletics_app/services/security/secure_storage_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('AiShoewiseRoutePlannerService Tests', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
      SecureStorageService.instance.setMockInitialized();
      PrivacyGeofenceService.instance.resetInMemoryState();
    });
    final normalShoe = EquipmentItem(
      id: 'normal_shoe',
      name: 'Pegasus 40',
      category: EquipmentCategory.runningShoes,
      addedAt: DateTime(2026, 1, 1),
    );

    final carbonShoe = EquipmentItem(
      id: 'carbon_shoe',
      name: 'Vaporfly 3',
      category: EquipmentCategory.runningShoes,
      addedAt: DateTime(2026, 1, 1),
    );

    final wornShoe = EquipmentItem(
      id: 'worn_shoe',
      name: 'Flat Trainer',
      category: EquipmentCategory.runningShoes,
      addedAt: DateTime(2026, 1, 1),
    );

    // Worn shoe session to reduce cushioning integrity to < 40% (e.g. 510km)
    final sessions = <TrainingSession>[
      TrainingSession(
        id: 'session_1',
        dateTime: DateTime(2026, 5, 20),
        distance: 510.0,
        duration: const Duration(hours: 1),
        heartRateZone: 3,
        paceZone: 3,
        perceivedExertion: 6,
        equipmentId: 'worn_shoe',
      ),
    ];

    test('plans carbon-plated flat asphalt route correctly', () async {
      final route = await AiShoewiseRoutePlannerService.instance.planRoute(
        selectedShoe: carbonShoe,
        allEquipment: [carbonShoe],
        sessions: [],
        targetDistanceKm: 10.0,
      );

      expect(route.title, contains('Carbon'));
      expect(route.distanceKm, 10.0);
      expect(route.hardSurfacePercentage, 90.0);
      expect(route.softSurfacePercentage, 10.0);
      // Fallback is 12.0m for flat
      expect(route.elevationGainMeters, isNonNegative);
    });

    test(
      'plans soft prehab route for worn-out cushioning shoe correctly',
      () async {
        final route = await AiShoewiseRoutePlannerService.instance.planRoute(
          selectedShoe: wornShoe,
          allEquipment: [wornShoe],
          sessions: sessions,
          targetDistanceKm: 8.0,
        );

        expect(route.title, contains('Prehab'));
        expect(route.distanceKm, 8.0);
        expect(route.hardSurfacePercentage, 15.0);
        expect(route.softSurfacePercentage, 85.0);
        // Fallback is 45.0m for moderate hills
        expect(route.elevationGainMeters, isNonNegative);
      },
    );

    test(
      'plans balanced route for healthy normal training shoe correctly',
      () async {
        final route = await AiShoewiseRoutePlannerService.instance.planRoute(
          selectedShoe: normalShoe,
          allEquipment: [normalShoe],
          sessions: [],
          targetDistanceKm: 12.0,
        );

        expect(route.title, contains('Balanced'));
        expect(route.distanceKm, 12.0);
        expect(route.hardSurfacePercentage, 60.0);
        expect(route.softSurfacePercentage, 40.0);
        // Fallback is 65.0m for hilly
        expect(route.elevationGainMeters, isNonNegative);
      },
    );
  });
}
