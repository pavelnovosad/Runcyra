import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart' as ll;
import 'package:shared_preferences/shared_preferences.dart';

import 'package:athletics_app/models/best_estimated_effort.dart';
import 'package:athletics_app/models/matched_route_cluster.dart';
import 'package:athletics_app/models/privacy_zone.dart';
import 'package:athletics_app/models/training_session.dart';
import 'package:athletics_app/services/privacy/privacy_geofence_service.dart';
import 'package:athletics_app/services/security/secure_storage_service.dart';
import 'package:athletics_app/services/training/best_efforts_calculator.dart';
import 'package:athletics_app/services/training/route_fingerprint_matcher.dart';
import 'package:athletics_app/widgets/privacy/privacy_zone_config_tile.dart';
import 'package:athletics_app/widgets/training/best_efforts_medal_grid.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    SecureStorageService.instance.setMockInitialized();
  });

  group('MODUL 1: Privacy Geofencing (100m Safe Zone)', () {
    test('PrivacyZone distanceTo calculates sub-meter accurate distance', () {
      // Home in Prague
      final home = PrivacyZone.createDefault(
        id: 'home_01',
        latitude: 50.0755,
        longitude: 14.4378,
        radiusMeters: 100.0,
      );

      // Point exactly at home -> 0 meters
      expect(home.distanceTo(50.0755, 14.4378), closeTo(0.0, 0.1));

      // Point ~50 meters away -> inside
      expect(home.containsPoint(50.0758, 14.4378), isTrue);

      // Point ~250 meters away -> outside
      expect(home.containsPoint(50.0780, 14.4378), isFalse);
    });

    test('PrivacyGeofenceService enforces maximum 3 safe zones', () async {
      final service = PrivacyGeofenceService.instance;
      await service.init();

      // Add Zone 1 (Home)
      final z1 = PrivacyZone.createDefault(
        id: 'z1',
        latitude: 50.0755,
        longitude: 14.4378,
        name: 'Domov',
      );
      expect(await service.saveZone(z1), isTrue);

      // Add Zone 2 (Work)
      final z2 = PrivacyZone.createDefault(
        id: 'z2',
        latitude: 50.0870,
        longitude: 14.4200,
        name: 'Práce',
      );
      expect(await service.saveZone(z2), isTrue);

      // Add Zone 3 (School)
      final z3 = PrivacyZone.createDefault(
        id: 'z3',
        latitude: 50.0900,
        longitude: 14.4100,
        name: 'Škola',
      );
      expect(await service.saveZone(z3), isTrue);

      // Attempt to add Zone 4 -> must be rejected
      final z4 = PrivacyZone.createDefault(
        id: 'z4',
        latitude: 50.1000,
        longitude: 14.4000,
        name: 'Chata',
      );
      expect(await service.saveZone(z4), isFalse);
      expect(service.zones.length, equals(3));
    });

    test(
      'PrivacyGeofenceService live geofence state machine and auto-stop',
      () async {
        final service = PrivacyGeofenceService.instance;
        await service.init();

        // Clear & set Home zone at 50.0755, 14.4378 (100m)
        for (final z in List.from(service.zones)) {
          await service.deleteZone(z.id);
        }
        await service.saveZone(
          PrivacyZone.createDefault(
            id: 'home_main',
            latitude: 50.0755,
            longitude: 14.4378,
            radiusMeters: 100.0,
          ),
        );

        // 1. Runner starts inside safe zone (<100m)
        service.resetBroadcastSession(initialLat: 50.0755, initialLng: 14.4378);
        expect(
          service.broadcastStatus,
          equals(PrivacyBroadcastStatus.waitingForExit),
        );

        // Coordinate while still inside home zone -> coordinates NOT sent!
        final checkInside = service.processLiveCoordinate(
          latitude: 50.0756,
          longitude: 14.4378,
        );
        expect(checkInside.canBroadcastCoordinate, isFalse);
        expect(checkInside.shouldAutoStopBroadcast, isFalse);
        expect(
          checkInside.displayMessage,
          contains('čeká se na opuštění bezpečné zóny'),
        );

        // 2. Runner crosses 100m perimeter out into streets (~300m away)
        final checkExited = service.processLiveCoordinate(
          latitude: 50.0785,
          longitude: 14.4378,
        );
        expect(checkExited.canBroadcastCoordinate, isTrue);
        expect(checkExited.shouldAutoStopBroadcast, isFalse);
        expect(
          service.broadcastStatus,
          equals(PrivacyBroadcastStatus.outsideActive),
        );

        // 3. Runner returns home and enters <100m perimeter -> Stream AUTO-STOPS immediately!
        final checkReturned = service.processLiveCoordinate(
          latitude: 50.07552,
          longitude: 14.43781,
        );
        expect(checkReturned.canBroadcastCoordinate, isFalse);
        expect(checkReturned.shouldAutoStopBroadcast, isTrue);
        expect(
          service.broadcastStatus,
          equals(PrivacyBroadcastStatus.returnedInsideSafeZone),
        );
      },
    );

    test('maskPolylineForExport clips initial and final 100m coordinates', () {
      final service = PrivacyGeofenceService.instance;

      // Construct a 2,000m straight line north
      final List<ll.LatLng> route = [];
      const startLat = 50.0000;
      const lon = 14.0000;
      // 0.00001 deg lat is approx 1.11 meters
      for (int i = 0; i <= 200; i++) {
        route.add(ll.LatLng(startLat + (i * 0.00009), lon));
      }

      final trimmed = service.maskPolylineForExport(
        route,
        minBufferMeters: 100.0,
      );

      // Trimmed route must be strictly shorter than original, clipping front & back
      expect(trimmed.length, lessThan(route.length));
      expect(trimmed.first.latitude, isNot(equals(route.first.latitude)));
      expect(trimmed.last.latitude, isNot(equals(route.last.latitude)));
    });

    test(
      'maskPolylineForExport fails closed for <4 points, <=200m tracks, and interior safe zones',
      () {
        final service = PrivacyGeofenceService.instance;

        // Fewer than 4 points must fail closed
        final fewPoints = [
          const ll.LatLng(50.0755, 14.4378),
          const ll.LatLng(50.0760, 14.4378),
          const ll.LatLng(50.0765, 14.4378),
        ];
        expect(service.maskPolylineForExport(fewPoints), isEmpty);

        // 4+ points totaling <= 200m must fail closed
        final shortTrack = [
          const ll.LatLng(50.0000, 14.0000),
          const ll.LatLng(50.0003, 14.0000),
          const ll.LatLng(50.0006, 14.0000),
          const ll.LatLng(50.0009, 14.0000),
        ];
        expect(
          service.maskPolylineForExport(shortTrack, minBufferMeters: 100.0),
          isEmpty,
        );

        // Track wholly inside a configured safe zone (z1 at 50.0755, 14.4378) must fail closed
        final insideZone = [
          const ll.LatLng(50.0755, 14.4378),
          const ll.LatLng(50.0756, 14.4378),
          const ll.LatLng(50.0757, 14.4378),
          const ll.LatLng(50.0758, 14.4378),
        ];
        expect(
          service.maskPolylineForExport(insideZone, minBufferMeters: 20.0),
          isEmpty,
        );
      },
    );
  });

  group('MODUL 2: Atletické rekordy z běhu (Best Estimated Efforts)', () {
    test(
      'Calculates benchmark efforts on athletic sprint and endurance distances',
      () async {
        // Create a 5 km session with realistic per-second distances
        final int totalSeconds = 1200; // 20:00 (4:00/km pace)
        final List<double> distances = [];
        final List<double> elevations = [];

        for (int s = 0; s <= totalSeconds; s++) {
          distances.add((s / totalSeconds) * 5000.0);
          elevations.add(200.0); // Flat terrain
        }

        final session = TrainingSession(
          id: 'test_5k_session',
          dateTime: DateTime.now(),
          distance: 5.0,
          duration: const Duration(seconds: 1200),
          movingTime: const Duration(seconds: 1200),
          heartRateZone: 3,
          paceZone: 3,
          perceivedExertion: 7,
          activityType: ActivityType.running,
          distanceBySecond: distances,
          elevationBySecond: elevations,
        );

        final efforts = await BestEffortsCalculator.calculateEffortsForSession(
          session,
        );

        expect(efforts, isNotEmpty);

        // Must identify 100m, 200m, 400m, 800m, 1k, 1500m, 1 mile, 3k, 5k
        final categories = efforts.map((e) => e.distanceCategory).toSet();
        expect(categories.contains(BestEffortDistance.m100), isTrue);
        expect(categories.contains(BestEffortDistance.m400), isTrue);
        expect(categories.contains(BestEffortDistance.m1000), isTrue);
        expect(categories.contains(BestEffortDistance.k5), isTrue);

        final effort1k = efforts.firstWhere(
          (e) => e.distanceCategory == BestEffortDistance.m1000,
        );
        expect(effort1k.timeSeconds, closeTo(240.0, 2.0)); // ~4:00 (240s)
        expect(effort1k.isDownhillAssisted, isFalse);
      },
    );

    test('Anti-Downhill Cheat Guard flags steep descents (> -1.5%)', () async {
      // 1,000m descent of 30 meters drop -> slope = -3.0% (steeper than -1.5%)
      final List<double> distances = [];
      final List<double> elevations = [];
      const int totalSec = 180; // 3:00 minute km

      for (int s = 0; s <= totalSec; s++) {
        final progress = s / totalSec;
        distances.add(progress * 1000.0);
        elevations.add(250.0 - (progress * 30.0)); // 30m drop
      }

      final session = TrainingSession(
        id: 'downhill_cheat_session',
        dateTime: DateTime.now(),
        distance: 1.0,
        duration: const Duration(seconds: totalSec),
        movingTime: const Duration(seconds: totalSec),
        heartRateZone: 4,
        paceZone: 4,
        perceivedExertion: 8,
        activityType: ActivityType.running,
        distanceBySecond: distances,
        elevationBySecond: elevations,
      );

      final efforts = await BestEffortsCalculator.calculateEffortsForSession(
        session,
      );
      final effort1k = efforts.firstWhere(
        (e) => e.distanceCategory == BestEffortDistance.m1000,
      );

      // Must be flagged as Downhill-Aided and NOT overwrite official PR
      expect(effort1k.gradePercent, lessThan(-1.5));
      expect(effort1k.isDownhillAssisted, isTrue);
      expect(effort1k.isPr, isFalse);
      expect(effort1k.formattedGrade, contains('⚠️'));
    });
  });

  group('MODUL 3: Spárované trasy (Next-Gen Matched Runs)', () {
    test('Automatically detects 400m stadium track after 4 closed laps', () {
      // Create a 400m oval loop (80m straights, 120m semi-circles)
      final List<ll.LatLng> trackRoute = [];
      const centerLat = 50.0800;
      const centerLng = 14.4200;

      // 4 laps of 400m = 1600m
      const pointsPerLap = 40;
      const totalLaps = 4;

      for (int lap = 0; lap < totalLaps; lap++) {
        for (int p = 0; p < pointsPerLap; p++) {
          final angle = (p / pointsPerLap) * 2 * 3.14159265;
          // Scale to standard oval envelope
          final lat =
              centerLat +
              (0.00075 * (angle < 3.14159 ? 1 : -1) * 0.5) +
              (0.0003 * (p % 2 == 0 ? 1 : -1));
          final lng = centerLng + (0.00045 * (p % 2 == 0 ? -1 : 1));
          trackRoute.add(ll.LatLng(lat, lng));
        }
      }

      final trackResult = RouteFingerprintMatcher.detectStadiumTrack(
        trackRoute,
      );
      expect(trackResult.isTrack, isTrue);
      expect(trackResult.lapCount, greaterThanOrEqualTo(3));
      expect(trackResult.label, contains('Trénink na stadionu'));
    });

    test(
      'Generates interactive ghost duel checkpoints and tactical insight',
      () {
        final poly = [
          const ll.LatLng(50.100, 14.400),
          const ll.LatLng(50.105, 14.405),
          const ll.LatLng(50.110, 14.410),
        ];

        final ghost = MatchedRunEffort(
          activityId: 'ghost_01',
          date: DateTime.now().subtract(const Duration(days: 30)),
          durationSeconds: 1200,
          distanceMeters: 3000.0,
          avgPaceSecPerKm: 240.0,
          temperatureCelsius: 28.0,
          weatherCondition: 'horko',
          polyline: poly,
        );

        final today = MatchedRunEffort(
          activityId: 'today_01',
          date: DateTime.now(),
          durationSeconds: 1180, // 20s faster!
          distanceMeters: 3000.0,
          avgPaceSecPerKm: 236.0,
          temperatureCelsius: 14.0,
          weatherCondition: 'ideální',
          polyline: poly,
        );

        final duel = RouteFingerprintMatcher.generateGhostDuelData(
          todayEffort: today,
          ghostEffort: ghost,
          checkpointSteps: 20,
        );

        expect(duel.checkpoints.length, equals(21));
        // Final checkpoint delta must match total duration difference
        expect(duel.checkpoints.last.deltaSeconds, closeTo(-20.0, 1.0));
        expect(duel.narrativeSummary, isNotEmpty);
      },
    );
  });

  group('UI Components Visual & Tactile Tests', () {
    testWidgets(
      'PrivacyZoneConfigTile renders with shield and opens settings',
      (tester) async {
        await tester.pumpWidget(
          const MaterialApp(home: Scaffold(body: PrivacyZoneConfigTile())),
        );

        expect(find.text('Bezpečnostní zóna 100 m'), findsOneWidget);
        expect(find.byIcon(Icons.shield_rounded), findsOneWidget);
      },
    );

    testWidgets('BestEffortsMedalGrid renders distance chips and medals', (
      tester,
    ) async {
      final efforts = [
        const BestEstimatedEffort(
          distanceCategory: BestEffortDistance.m1000,
          distanceMeters: 1000.0,
          timeSeconds: 218.0,
          paceSecPerKm: 218.0,
          gradePercent: 0.2,
          isDownhillAssisted: false,
          isPr: true,
          prRank: 1,
          startIndex: 0,
          endIndex: 200,
        ),
      ];

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: BestEffortsMedalGrid(efforts: efforts)),
        ),
      );

      expect(find.text('1 km'), findsOneWidget);
      expect(find.text('3:38'), findsOneWidget);
      expect(find.text('🥇 All-Time PR'), findsOneWidget);
    });
  });
}
