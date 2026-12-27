import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart' as ll;
import 'package:shared_preferences/shared_preferences.dart';

import 'package:athletics_app/models/segment_models.dart';
import 'package:athletics_app/services/map/live_segment_service.dart';
import 'package:athletics_app/widgets/map/live_segment_duel_hud.dart';
import 'package:athletics_app/widgets/map/segment_finish_celebration_dialog.dart';
import 'package:athletics_app/services/wellness/hrv_readiness_diagnostic_service.dart';
import 'package:athletics_app/services/sensors/ble_heart_rate_service.dart';
import 'package:athletics_app/screens/wellness/hrv_readiness_diagnostic_screen.dart';
import 'package:athletics_app/services/haptic_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await HapticService.init();
  });

  group('Feature 2: Strava Live Segments & AI Ghost Pacer Tests', () {
    test('LiveSegmentService contains default catalog segments', () {
      final segments = LiveSegmentService.instance.defaultSegments;
      expect(segments.length, greaterThanOrEqualTo(4));

      final stromovka = segments.firstWhere(
        (s) => s.id == 'seg_stromovka_mile',
      );
      expect(stromovka.name, contains('Stromovecká'));
      expect(stromovka.distanceMeters, closeTo(1609.34, 1.0));
      expect(stromovka.prTime.inMinutes, equals(5));
      expect(stromovka.komAthleteName, contains('Filip Sasínek'));
      expect(stromovka.polyline.isNotEmpty, isTrue);
    });

    test(
      'Proximity detection identifies approaching segment start within 60m',
      () {
        final segments = LiveSegmentService.instance.defaultSegments;
        final stromovka = segments.firstWhere(
          (s) => s.id == 'seg_stromovka_mile',
        );

        // Exact start location
        final detectedExact = LiveSegmentService.instance
            .detectApproachingSegment(
              userPosition: stromovka.startPoint,
              allSegments: segments,
              proximityThresholdMeters: 60.0,
            );
        expect(detectedExact?.id, equals(stromovka.id));

        // Far away position (e.g. Brno)
        final detectedFar = LiveSegmentService.instance
            .detectApproachingSegment(
              userPosition: const ll.LatLng(49.1951, 16.6068),
              allSegments: segments,
              proximityThresholdMeters: 60.0,
            );
        expect(detectedFar, isNull);
      },
    );

    test('Ghost targets create valid pacing benchmarks', () {
      final segment = LiveSegmentService.instance.defaultSegments.first;

      final prGhost = LiveSegmentService.instance.createGhostTarget(
        segment: segment,
        type: GhostPacerType.personalRecordPR,
      );
      expect(prGhost.type, equals(GhostPacerType.personalRecordPR));
      expect(prGhost.targetTime, equals(segment.prTime));
      expect(prGhost.averagePaceMinKm, equals(segment.prPaceMinKm));

      final komGhost = LiveSegmentService.instance.createGhostTarget(
        segment: segment,
        type: GhostPacerType.komLeader,
      );
      expect(komGhost.type, equals(GhostPacerType.komLeader));
      expect(komGhost.targetTime, equals(segment.komTime));
      expect(komGhost.athleteName, equals(segment.komAthleteName));

      final customGhost = LiveSegmentService.instance.createGhostTarget(
        segment: segment,
        type: GhostPacerType.customTargetPace,
        customPaceMinKm: 4.5,
      );
      expect(customGhost.averagePaceMinKm, equals(4.5));
    });

    test(
      'Telemetry calculates progress, lead/lag deltas and finish condition',
      () {
        final segment = LiveSegmentService.instance.defaultSegments.first;
        final ghostTarget = LiveSegmentService.instance.createGhostTarget(
          segment: segment,
          type: GhostPacerType.personalRecordPR,
        );

        // User covers 800m in 140s (PR is 5:24 for 1609m -> ghost covers ~695m in 140s -> user is ahead!)
        final telemetry = LiveSegmentService.instance.updateDuelTelemetry(
          segment: segment,
          ghostTarget: ghostTarget,
          userMetersCovered: 800.0,
          timeElapsed: const Duration(seconds: 140),
          currentSpeedMps: 5.7,
          userLocation: segment.polyline[2],
        );

        expect(
          telemetry.userProgressFraction,
          closeTo(800.0 / segment.distanceMeters, 0.01),
        );
        expect(telemetry.isUserAhead, isTrue);
        expect(telemetry.leadDeltaSeconds, greaterThan(0));
        expect(telemetry.leadDeltaMeters, greaterThan(0));
        expect(telemetry.isFinished, isFalse);

        // Finish condition (faster than 5:24 PR)
        final finishedTelemetry = LiveSegmentService.instance
            .updateDuelTelemetry(
              segment: segment,
              ghostTarget: ghostTarget,
              userMetersCovered: segment.distanceMeters,
              timeElapsed: const Duration(minutes: 5, seconds: 10),
              currentSpeedMps: 5.2,
              userLocation: segment.endPoint,
            );
        expect(finishedTelemetry.isFinished, isTrue);
        expect(finishedTelemetry.isNewPr, isTrue);
      },
    );

    test('SharedPreferences persistence for star toggle and PR', () async {
      final service = LiveSegmentService.instance;
      final segments = await service.getAllSegments();
      final segment = segments.first;

      final initialStarred = segment.isStarred;
      await service.toggleStarred(segment.id);
      final updated = await service.getAllSegments();
      final updatedSegment = updated.firstWhere((s) => s.id == segment.id);
      expect(updatedSegment.isStarred, equals(!initialStarred));

      // Record PR
      final newPr = const Duration(minutes: 4, seconds: 59);
      await service.recordNewPr(segment.id, newPr);
      final prSegments = await service.getAllSegments();
      final prSegment = prSegments.firstWhere((s) => s.id == segment.id);
      expect(prSegment.prTime, equals(newPr));
    });
  });

  group('Feature 3: Smart Rest & HRV Diagnostic Tests', () {
    test('HRV diagnostic computes clinical metrics and readiness tier', () {
      final service = HrvReadinessDiagnosticService.instance;
      // Normal healthy R-R intervals with physiological variability
      final rrIntervals = [
        1120.0,
        1140.0,
        1110.0,
        1160.0,
        1130.0,
        1175.0,
        1145.0,
        1190.0,
        1160.0,
        1140.0,
        1125.0,
        1170.0,
        1135.0,
        1155.0,
        1180.0,
        1150.0,
        1130.0,
        1160.0,
        1140.0,
        1170.0,
        1120.0,
        1150.0,
        1180.0,
        1160.0,
      ];

      final sample = service.evaluateRrIntervals(rrIntervalsMs: rrIntervals);
      expect(sample.rmssdMs, greaterThan(10.0));
      expect(sample.sdnnMs, greaterThan(10.0));
      expect(sample.restingHeartRateBpm, inInclusiveRange(45.0, 65.0));
      expect(sample.readinessScore, inInclusiveRange(0, 100));
      expect(sample.stressIndex, greaterThan(0.0));
      expect(sample.clinicalDiagnosis.isNotEmpty, isTrue);
      expect(sample.smartRestPrescription.isNotEmpty, isTrue);
    });

    test(
      'HRV Diagnostic Service correctly maps readiness tiers and Smart Rest prescriptions',
      () {
        final service = HrvReadinessDiagnosticService.instance;

        // 1. High readiness healthy stream
        final highRr = List.generate(
          40,
          (i) => 1100.0 + (i % 2 == 0 ? 55.0 : -55.0),
        );
        final highSample = service.evaluateRrIntervals(rrIntervalsMs: highRr);
        expect(highSample.readinessScore, greaterThanOrEqualTo(80));
        expect(highSample.tier, equals(ReadinessTier.supercompensation));
        expect(
          highSample.permittedIntensity,
          equals(WorkoutIntensityPermitted.allOutMaxEffort),
        );

        // 2. High fatigue / strained stream (low RR, minimal variability = high stress index)
        final strainedRr = List.generate(
          40,
          (i) => 700.0 + (i % 2 == 0 ? 3.0 : -3.0),
        );
        final strainedSample = service.evaluateRrIntervals(
          rrIntervalsMs: strainedRr,
        );
        expect(strainedSample.readinessScore, lessThan(60));
        expect(
          strainedSample.tier == ReadinessTier.deepStrainSmartRest ||
              strainedSample.tier == ReadinessTier.elevatedFatigue,
          isTrue,
        );
        expect(
          strainedSample.permittedIntensity ==
                  WorkoutIntensityPermitted.completeRestMandatory ||
              strainedSample.permittedIntensity ==
                  WorkoutIntensityPermitted.activeRecoveryOnly,
          isTrue,
        );
      },
    );

    test(
      'generateMorningRrStream creates realistic test dataset and saves history',
      () async {
        final service = HrvReadinessDiagnosticService.instance;
        final stream = service.generateMorningRrStream();
        expect(stream.length, greaterThanOrEqualTo(50));

        final sample = service.evaluateRrIntervals(rrIntervalsMs: stream);
        final history = await service.getDiagnosticHistory();
        expect(history.any((s) => s.timestamp == sample.timestamp), isTrue);
      },
    );
  });

  group('UI & Widget Interaction Tests', () {
    testWidgets(
      'LiveSegmentDuelHud renders dual-avatar metrics and delta banners',
      (tester) async {
        final segment = LiveSegmentService.instance.defaultSegments.first;
        final ghostTarget = LiveSegmentService.instance.createGhostTarget(
          segment: segment,
          type: GhostPacerType.personalRecordPR,
        );

        final duelState = LiveSegmentService.instance.updateDuelTelemetry(
          segment: segment,
          ghostTarget: ghostTarget,
          userMetersCovered: 900.0,
          timeElapsed: const Duration(seconds: 160),
          currentSpeedMps: 5.6,
          userLocation: segment.polyline[2],
        );

        bool switchedGhost = false;
        bool toggledStar = false;
        bool dismissed = false;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: LiveSegmentDuelHud(
                duelState: duelState,
                onSwitchGhost: () => switchedGhost = true,
                onToggleStarred: () => toggledStar = true,
                onDismiss: () => dismissed = true,
              ),
            ),
          ),
        );

        expect(find.text(segment.name), findsOneWidget);
        expect(find.text('VEDEŠ ZÁVOD'), findsOneWidget);
        expect(find.byIcon(Icons.star_rounded), findsOneWidget);

        // Tap ghost switcher
        await tester.tap(find.text(ghostTarget.displayName));
        await tester.pump();
        expect(switchedGhost, isTrue);

        // Tap star
        await tester.tap(find.byIcon(Icons.star_rounded));
        await tester.pump();
        expect(toggledStar, isTrue);

        // Tap close
        await tester.tap(find.byIcon(Icons.close_rounded));
        await tester.pump();
        expect(dismissed, isTrue);
      },
    );

    testWidgets('SegmentFinishCelebrationDialog renders celebratory PR badge', (
      tester,
    ) async {
      final segment = LiveSegmentService.instance.defaultSegments.first;
      final ghostTarget = LiveSegmentService.instance.createGhostTarget(
        segment: segment,
        type: GhostPacerType.personalRecordPR,
      );

      final finishedDuel = LiveSegmentService.instance.updateDuelTelemetry(
        segment: segment,
        ghostTarget: ghostTarget,
        userMetersCovered: segment.distanceMeters,
        timeElapsed: const Duration(minutes: 5, seconds: 12),
        currentSpeedMps: 5.2,
        userLocation: segment.endPoint,
      );

      bool closed = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SegmentFinishCelebrationDialog(
              duelState: finishedDuel,
              onClose: () => closed = true,
            ),
          ),
        ),
      );

      expect(find.textContaining('NOVÝ OSOBNÍ REKORD!'), findsOneWidget);
      expect(find.textContaining('+150'), findsOneWidget);
      expect(find.text('POKRAČOVAT V BĚHU'), findsOneWidget);

      await tester.tap(find.text('POKRAČOVAT V BĚHU'));
      await tester.pump();
      expect(closed, isTrue);
    });

    testWidgets(
      'HrvReadinessDiagnosticScreen renders start button and triggers 60s test',
      (tester) async {
        BleHeartRateService.instance.state.value = const BleHrSensorState();
        addTearDown(
          () => BleHeartRateService.instance.state.value =
              const BleHrSensorState(),
        );

        await tester.pumpWidget(
          const MaterialApp(home: HrvReadinessDiagnosticScreen()),
        );

        // Let initial load complete
        await tester.pump(const Duration(milliseconds: 300));

        expect(find.text('Morning HRV Diagnostic'), findsOneWidget);
        expect(find.text('60s Test variability'), findsOneWidget);

        // Without a real BLE HR sensor connected, do not fabricate a simulated test
        await tester.tap(find.text('60s Test variability'));
        await tester.pump(const Duration(milliseconds: 100));
        expect(
          find.textContaining('Connect a BLE heart rate strap'),
          findsOneWidget,
        );
        expect(
          find.textContaining('MORNING VARIABILITY MEASUREMENT'),
          findsNothing,
        );

        // With a connected BLE HR sensor, tapping starts the live 60s measurement
        BleHeartRateService.instance.state.value = const BleHrSensorState(
          isConnected: true,
          heartRateBpm: 58,
          rrIntervalMs: 1034,
        );
        await tester.tap(find.text('60s Test variability'));
        await tester.pump(const Duration(milliseconds: 100));

        // Live measurement header should appear
        expect(
          find.textContaining('MORNING VARIABILITY MEASUREMENT'),
          findsOneWidget,
        );
      },
    );
  });
}
