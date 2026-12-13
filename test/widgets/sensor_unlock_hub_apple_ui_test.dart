import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:athletics_app/models/sensor_unlock_models.dart';
import 'package:athletics_app/models/user_profile.dart';
import 'package:athletics_app/screens/profile/sensor_unlock_hub_screen.dart';
import 'package:athletics_app/services/haptic_service.dart';
import 'package:athletics_app/services/sync/sensor_unlock_service.dart';

class _FakeSensorUnlockService extends SensorUnlockService {
  @override
  Future<SensorUnlockSnapshot> buildSnapshot(UserProfile profile) async {
    const features = [
      TelemetryUnlockFeature(
        id: 'vo2_max_calibrated',
        title: 'Kalibrace VO2 Max & VDOT',
        category: 'Kardio & Výkon',
        description:
            'Přesný výpočet maximální aerobní kapacity a závodních predikcí.',
        status: SensorUnlockStatus.unlocked,
        progress: 1.0,
        progressLabel: '2 ze 2 běhů zaznamenány',
        requirementExplanation:
            'Zaznamenej alespoň 2 venkovní běhy delší než 2 km.',
        hardwareNote: 'Kompatibilní s Apple Watch, Garmin.',
        icon: Icons.speed_rounded,
        accentColor: Color(0xFF00D1FA),
        actionButtonLabel: 'Zahájit běh',
      ),
      TelemetryUnlockFeature(
        id: 'night_hrv_baseline',
        title: 'Noční HRV & Spánkový rytmus',
        category: 'Spánek & Regenerace',
        description:
            'Monitorování variability srdečního tepu (rMSSD) během spánku.',
        status: SensorUnlockStatus.pendingData,
        progress: 0.66,
        progressLabel: '2 ze 3 nocí zaznamenány',
        requirementExplanation:
            'Měj nasazené hodinky během spánku alespoň 3 noci.',
        hardwareNote: 'Vyžaduje chytré hodinky nebo prsten.',
        icon: Icons.nights_stay_rounded,
        accentColor: Color(0xFFA855F7),
        actionButtonLabel: 'Spánkové centrum',
      ),
    ];

    const devices = [
      ConnectedDeviceSignal(
        id: 'apple_health_bridge',
        deviceName: 'Apple Watch & HealthKit',
        brand: 'Apple',
        quality: DeviceSignalQuality.connected,
        lastSyncTimeFormatted: 'Před 2 minutami',
        providedSignals: ['GPS Trasa', 'Tepová frekvence'],
        icon: Icons.watch_rounded,
      ),
    ];

    return const SensorUnlockSnapshot(
      features: features,
      devices: devices,
      unlockedCount: 1,
      totalCount: 2,
      unlockedRatio: 0.5,
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await initializeDateFormatting('en', null);
    await initializeDateFormatting('cs', null);
  });

  setUp(() async {
    await HapticService.init();
  });

  group('SensorUnlockHubScreen Minimalist Modern Apple UI Tests', () {
    final testProfile = UserProfile(
      name: 'Pavel Runner',
      createdAt: DateTime(2025, 1, 1),
      equipment: [],
    );

    testWidgets('renders Sensors & Telemetry with clean Apple Minimalist UI', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          home: SensorUnlockHubScreen(
            profile: testProfile,
            service: _FakeSensorUnlockService(),
          ),
        ),
      );

      await tester.pumpAndSettle();

      // 1. Verify clean Apple AppBar title and typography
      expect(find.text('Sensors & Telemetry'), findsOneWidget);
      expect(find.text('TELEMETRIE A SENZORY'), findsOneWidget);

      // 2. Verify Telemetry status card and metrics overview
      expect(find.text('STAV TELEMETRIE'), findsOneWidget);
      expect(find.text('Biometric Signals Overview'), findsOneWidget);
      expect(find.text('Kalibrováno'), findsWidgets);
      expect(find.text('Čeká na data'), findsWidgets);
      expect(find.text('Zdroje'), findsOneWidget);

      // 3. Verify Connected Telemetry Sources card
      expect(find.text('PŘIPOJENÉ ZDROJE SENZORŮ'), findsOneWidget);
      expect(find.text('Apple Watch & HealthKit'), findsOneWidget);

      // 4. Verify segmented filter controls
      expect(find.textContaining('Vše'), findsWidgets);
      expect(find.textContaining('Čeká na data'), findsWidgets);
      expect(find.textContaining('Kalibrováno'), findsWidgets);

      // 5. Verify action button
      expect(find.text('Ověřit a synchronizovat signály'), findsOneWidget);

      // 6. Verify zero AI sci-fi elements (no wireframes, no fake cockpit text)
      expect(find.text('HoloWireframeSkeleton'), findsNothing);
      expect(find.text('Sensor Diagnostics'), findsNothing);
    });

    testWidgets('filters features when tapping segmented control', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          home: SensorUnlockHubScreen(
            profile: testProfile,
            service: _FakeSensorUnlockService(),
          ),
        ),
      );

      await tester.pumpAndSettle();

      // Tap "Čeká na data" filter
      await tester.tap(find.byKey(const Key('segment_filter_1')));
      await tester.pumpAndSettle();

      // Should show pending features and hide calibrated in the list
      expect(find.text('Noční HRV & Spánkový rytmus'), findsWidgets);
      expect(find.text('Kalibrace VO2 Max & VDOT'), findsNothing);

      // Tap "Kalibrováno" filter
      await tester.tap(find.byKey(const Key('segment_filter_2')));
      await tester.pumpAndSettle();

      // Should show calibrated feature in list
      expect(find.text('Kalibrace VO2 Max & VDOT'), findsOneWidget);

      // Tap "Vše" filter
      await tester.tap(find.byKey(const Key('segment_filter_0')));
      await tester.pumpAndSettle();

      expect(find.text('Kalibrace VO2 Max & VDOT'), findsOneWidget);
      expect(find.text('Noční HRV & Spánkový rytmus'), findsWidgets);
    });
  });
}
