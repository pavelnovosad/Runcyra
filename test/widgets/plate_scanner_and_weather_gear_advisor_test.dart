import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:athletics_app/models/user_profile.dart';
import 'package:athletics_app/services/privacy/privacy_geofence_service.dart';
import 'package:athletics_app/services/security/secure_storage_service.dart';
import 'package:athletics_app/services/weather/weather_service.dart';
import 'package:athletics_app/services/equipment/weather_gear_advisor_service.dart';
import 'package:athletics_app/screens/map/shoewise_route_planner_screen.dart';
import 'package:athletics_app/services/haptic_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    SecureStorageService.instance.setMockInitialized();
    PrivacyGeofenceService.instance.resetInMemoryState();
    await HapticService.init();
    WeatherService.instance.setMockWeatherData(
      WeatherData(
        temperature: 15.0,
        windSpeed: 12.0,
        humidity: 55,
        weatherCode: 1,
        condition: 'Polojasno',
        fetchedAt: DateTime.now(),
        isLive: true,
        aqi: 32,
      ),
    );
  });

  group('Feature 3: Weather & Gear Advisor Unit & Service Tests', () {
    final vaporfly = EquipmentItem(
      id: 'shoe_vp3',
      name: 'Nike Vaporfly Next% 3',
      category: EquipmentCategory.runningShoes,
      totalDistance: 150.0,
      addedAt: DateTime(2025, 1, 1),
    );

    final trailShoe = EquipmentItem(
      id: 'shoe_trail',
      name: 'Saucony Peregrine 13 Trail',
      category: EquipmentCategory.runningShoes,
      totalDistance: 210.0,
      addedAt: DateTime(2025, 1, 1),
    );

    test(
      'recommends DWR shell and alerts slip hazard for smooth slicks in rain',
      () {
        final rainyWeather = WeatherData(
          temperature: 9.0,
          windSpeed: 16.0,
          humidity: 92,
          weatherCode: 61, // Rain
          condition: 'Déšť',
          fetchedAt: DateTime.now(),
          isLive: true,
          aqi: 28,
        );

        final plan = WeatherGearAdvisorService.instance.buildPlan(
          weather: rainyWeather,
          shoe: vaporfly,
          targetDistanceKm: 12.0,
        );

        // Verify layers include DWR waterproof jacket
        final hasWaterproofShell = plan.layers.any(
          (l) =>
              l.category == GearLayerCategory.outerShell &&
              l.title.contains('DWR'),
        );
        expect(hasWaterproofShell, isTrue);

        // Verify outsole grip alert
        expect(
          plan.outsoleEvaluation.safetyLevel,
          equals(GripSafetyLevel.slipWarning),
        );
        expect(plan.outsoleEvaluation.headline, contains('MOKRÉM ASFALTU'));
        expect(plan.outsoleEvaluation.alternativeSuggestion, isNotNull);
      },
    );

    test('recommends thermal layers in freezing cold', () {
      final freezingWeather = WeatherData(
        temperature: -3.0,
        windSpeed: 10.0,
        humidity: 65,
        weatherCode: 71, // Snow
        condition: 'Sněžení',
        fetchedAt: DateTime.now(),
        isLive: true,
        aqi: 35,
      );

      final plan = WeatherGearAdvisorService.instance.buildPlan(
        weather: freezingWeather,
        shoe: trailShoe,
        targetDistanceKm: 10.0,
      );

      // Verify thermal base and tights
      final hasThermalBase = plan.layers.any(
        (l) =>
            l.category == GearLayerCategory.baseLayer &&
            l.title.contains('termo'),
      );
      final hasTights = plan.layers.any(
        (l) =>
            l.category == GearLayerCategory.bottoms &&
            l.title.contains('legíny'),
      );
      expect(hasThermalBase, isTrue);
      expect(hasTights, isTrue);

      // Trail shoe in snow is acceptable
      expect(
        plan.outsoleEvaluation.safetyLevel,
        equals(GripSafetyLevel.acceptable),
      );
    });
  });

  group('Widget UI Integration Tests', () {
    testWidgets(
      'renders ShoewiseRoutePlannerScreen with Weather & Gear Advisor card',
      (tester) async {
        tester.view.physicalSize = const Size(1080, 2400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final shoe = EquipmentItem(
          id: 'shoe_vp_test',
          name: 'Nike Vaporfly Next% 3',
          category: EquipmentCategory.runningShoes,
          totalDistance: 120.0,
          addedAt: DateTime(2025, 1, 1),
        );

        final profile = UserProfile(
          name: 'Pavel Runner',
          createdAt: DateTime(2025, 1, 1),
          equipment: [shoe],
        );

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: ShoewiseRoutePlannerScreen(
                profile: profile,
                sessions: const [],
              ),
            ),
          ),
        );

        // Wait for AI route planning delayed future (600ms) and weather fetch
        await tester.pump(const Duration(milliseconds: 700));
        await tester.pump(const Duration(milliseconds: 300));

        // Verify Weather & Gear Advisor card is displayed
        expect(find.text('WEATHER & GEAR ADVISOR'), findsOneWidget);
        expect(find.text('DOPORUČENÉ VRSTVENÍ PRO TENTO BĚH'), findsOneWidget);
        expect(
          find.text('OTEVŘÍT KOMPLETNÍ ŠATNÍK & CHECKLIST'),
          findsOneWidget,
        );
        expect(find.text('WEAR-METER MEZIPODEŠVE'), findsOneWidget);
      },
    );
  });
}
