import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:athletics_app/screens/map/shoewise_route_planner_screen.dart';
import 'package:athletics_app/models/user_profile.dart';
import 'package:athletics_app/services/privacy/privacy_geofence_service.dart';
import 'package:athletics_app/services/security/secure_storage_service.dart';
import 'package:athletics_app/services/weather/weather_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group(
    'Option 3: Shoewise Locker Wear-Meter & Shoe Life Degradation Tests',
    () {
      setUp(() {
        SharedPreferences.setMockInitialValues({});
        SecureStorageService.instance.setMockInitialized();
        PrivacyGeofenceService.instance.resetInMemoryState();
        WeatherService.instance.setMockWeatherData(
          WeatherData(
            temperature: 15.0,
            windSpeed: 10.0,
            humidity: 50,
            weatherCode: 1,
            condition: 'Jasno',
            fetchedAt: DateTime.now(),
            isLive: true,
            aqi: 30,
          ),
        );
      });

      testWidgets(
        'renders foam wear-meter and displays injury warning when shoe > 800 km',
        (tester) async {
          tester.view.physicalSize = const Size(1080, 2400);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          final wornShoe = EquipmentItem(
            id: 'worn_shoe_001',
            name: 'Pegasus 40 (Old Veteran)',
            category: EquipmentCategory.runningShoes,
            totalDistance: 840.0, // > 800 km
            addedAt: DateTime(2025, 1, 1),
          );

          final freshShoe = EquipmentItem(
            id: 'fresh_shoe_002',
            name: 'Vaporfly 3 (Fresh Racer)',
            category: EquipmentCategory.runningShoes,
            totalDistance: 120.0,
            addedAt: DateTime(2025, 3, 1),
          );

          final profile = UserProfile(
            name: 'Pavel Runner',
            createdAt: DateTime(2025, 1, 1),
            equipment: [wornShoe, freshShoe],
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
          await tester.pump(const Duration(milliseconds: 700));
          await tester.pump(const Duration(milliseconds: 300));

          // Verify wear-meter is displayed
          expect(find.text('MIDSOLE WEAR-METER'), findsOneWidget);
          expect(find.text('UNTIL FOAM DEPLETION'), findsOneWidget);
          expect(find.text('CUSHIONING INTEGRITY'), findsOneWidget);

          // Verify > 800 km critical injury warning
          expect(
            find.text('CRITICAL WARNING: EXHAUSTED FOAM CUSHIONING (>800 KM)'),
            findsOneWidget,
          );
          expect(
            find.textContaining(
              'Compressed midsole lost its ability to absorb',
            ),
            findsOneWidget,
          );
        },
      );
    },
  );
}
