import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart' hide ActivityType;
import 'package:shared_preferences/shared_preferences.dart';

import 'package:athletics_app/localization/app_locale_controller.dart';
import 'package:athletics_app/models/training_session.dart';
import 'package:athletics_app/screens/training/activity_recording_screen.dart';
import 'package:athletics_app/services/training/activity_recording_service.dart';
import 'package:athletics_app/services/training/live_interval_controller.dart';

Position _pos({
  required double lat,
  required double lon,
  required DateTime timestamp,
  required double speedMs,
}) {
  return Position(
    longitude: lon,
    latitude: lat,
    timestamp: timestamp,
    accuracy: 4.0,
    altitude: 210.0,
    altitudeAccuracy: 1.0,
    heading: 0.0,
    headingAccuracy: 1.0,
    speed: speedMs,
    speedAccuracy: 0.3,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('ActivityRecordingService Auto-Pause & Manual Laps', () {
    late ActivityRecordingService service;

    setUp(() {
      service = ActivityRecordingService();
    });

    tearDown(() async {
      await service.discard();
    });

    test(
      'triggers running Auto-Pause after 4s slow speed and resumes on run',
      () {
        final events = <bool>[];
        service.onAutoPauseStateChanged = events.add;

        final t0 = DateTime(2026, 6, 1, 7, 0, 0);
        service.startForTesting(ActivityType.running, customStart: t0);

        // Moving at 12 km/h for 5 seconds
        service.evaluateAutoPauseForTesting(
          speedKmh: 12.0,
          timestamp: t0.add(const Duration(seconds: 5)),
        );
        expect(service.isAutoPaused, isFalse);

        // Slow below 1.8 km/h at t=10s (not yet 4s)
        service.evaluateAutoPauseForTesting(
          speedKmh: 0.5,
          timestamp: t0.add(const Duration(seconds: 10)),
        );
        expect(service.isAutoPaused, isFalse);

        // Still below 1.8 km/h at t=14s -> enters Auto-Pause and freezes at 14s
        service.evaluateAutoPauseForTesting(
          speedKmh: 0.3,
          timestamp: t0.add(const Duration(seconds: 14)),
        );
        expect(service.isAutoPaused, isTrue);
        expect(service.isPaused, isTrue);
        expect(service.movingTime, const Duration(seconds: 14));
        expect(events, [true]);

        // Resumes once speed >= 2.5 km/h
        service.evaluateAutoPauseForTesting(
          speedKmh: 8.5,
          timestamp: t0.add(const Duration(seconds: 30)),
        );
        expect(service.isAutoPaused, isFalse);
        expect(service.isPaused, isFalse);
        expect(events, [true, false]);
      },
    );

    test('uses cycling thresholds and exits Auto-Pause when disabled', () {
      final t0 = DateTime(2026, 6, 1, 8, 0, 0);
      service.startForTesting(ActivityType.cycling, customStart: t0);

      // 2.8 km/h is below cycling threshold (3.5 km/h)
      service.evaluateAutoPauseForTesting(
        speedKmh: 2.8,
        timestamp: t0.add(const Duration(seconds: 2)),
      );
      service.evaluateAutoPauseForTesting(
        speedKmh: 2.8,
        timestamp: t0.add(const Duration(seconds: 7)),
      );
      expect(service.isAutoPaused, isTrue);

      // Disabling Auto-Pause immediately resumes recording
      service.setAutoPauseEnabled(false);
      expect(service.autoPauseEnabled, isFalse);
      expect(service.isAutoPaused, isFalse);
      expect(service.isPaused, isFalse);

      // Zero speed does not auto-pause while disabled
      service.evaluateAutoPauseForTesting(
        speedKmh: 0.0,
        timestamp: t0.add(const Duration(seconds: 20)),
      );
      expect(service.isAutoPaused, isFalse);
    });

    test(
      'recordManualLap creates labeled split without breaking 1km auto-split',
      () {
        final t0 = DateTime(2026, 6, 1, 9, 0, 0);
        service.startForTesting(ActivityType.running, customStart: t0);

        service.handlePositionForTesting(
          _pos(lat: 50.0755, lon: 14.4378, timestamp: t0, speedMs: 3.5),
        );
        // ~555 meters north
        service.handlePositionForTesting(
          _pos(
            lat: 50.0805,
            lon: 14.4378,
            timestamp: t0.add(const Duration(seconds: 150)),
            speedMs: 3.7,
          ),
        );

        final manualLap = service.recordManualLap(
          timestamp: t0.add(const Duration(seconds: 150)),
        );
        expect(manualLap, isNotNull);
        expect(manualLap!.label, 'Kolo 1');
        expect(manualLap.distance, greaterThan(0.5));
        expect(service.splits.length, 1);

        // Continue to ~1.11 km north -> automatic 1 km split must still trigger!
        service.handlePositionForTesting(
          _pos(
            lat: 50.0855,
            lon: 14.4378,
            timestamp: t0.add(const Duration(seconds: 300)),
            speedMs: 3.7,
          ),
        );

        expect(service.splits.length, 2);
        expect(service.splits.last.label, '1 km');
      },
    );
  });

  group('LiveIntervalController', () {
    test(
      'tracks 8 x 400 m distance intervals, freezes on pause, and finishes',
      () {
        final controller = LiveIntervalController();
        addTearDown(controller.dispose);

        final preset = IntervalWorkoutPreset.builtInPresets.firstWhere(
          (p) => p.id == '8x400',
        );
        controller.selectPreset(preset);
        controller.start(initialDistanceKm: 0.0, initialElapsed: Duration.zero);

        expect(controller.phase, IntervalPhase.work);
        expect(controller.phaseTitle, 'ÚSEK');
        expect(controller.phaseCounterLabel, '1 / 8');
        expect(controller.remainingLabel, '400 m');

        // Run 250 m
        var event = controller.updateProgress(
          totalDistanceKm: 0.25,
          movingElapsed: const Duration(seconds: 50),
          isPaused: false,
        );
        expect(event, isNull);
        expect(controller.remainingLabel, '150 m');

        // While paused, distance/time jumps are frozen cleanly
        event = controller.updateProgress(
          totalDistanceKm: 0.35,
          movingElapsed: const Duration(seconds: 70),
          isPaused: true,
        );
        expect(event, isNull);
        expect(controller.remainingLabel, '150 m');

        // Complete remaining 150 m (cumulative +0.15 km from unpaused delta baseline)
        event = controller.updateProgress(
          totalDistanceKm: 0.50,
          movingElapsed: const Duration(seconds: 100),
          isPaused: false,
        );
        expect(event, isNotNull);
        expect(event!.previousPhase, IntervalPhase.work);
        expect(event.newPhase, IntervalPhase.recovery);
        expect(event.shouldMarkLap, isTrue);
        expect(controller.phase, IntervalPhase.recovery);
        expect(controller.phaseTitle, 'MEZIKLUS');
        expect(controller.remainingLabel, '01:30');
      },
    );

    test('tracks time-based 10 x 1 min workout and manual skip', () {
      final controller = LiveIntervalController();
      addTearDown(controller.dispose);

      final preset = IntervalWorkoutPreset.builtInPresets.firstWhere(
        (p) => p.id == '10x1min',
      );
      controller.selectPreset(preset);
      controller.start(initialDistanceKm: 0.0, initialElapsed: Duration.zero);

      expect(controller.remainingLabel, '01:00');
      final mid = controller.updateProgress(
        totalDistanceKm: 0.12,
        movingElapsed: const Duration(seconds: 35),
        isPaused: false,
      );
      expect(mid, isNull);
      expect(controller.remainingLabel, '00:25');

      final transition = controller.updateProgress(
        totalDistanceKm: 0.24,
        movingElapsed: const Duration(seconds: 60),
        isPaused: false,
      );
      expect(transition, isNotNull);
      expect(transition!.newPhase, IntervalPhase.recovery);
      expect(transition.announcementText, contains('Meziklus'));

      final skipToRep2 = controller.skipToNextPhase(
        totalDistanceKm: 0.30,
        movingElapsed: const Duration(seconds: 75),
      );
      expect(skipToRep2, isNotNull);
      expect(skipToRep2!.newPhase, IntervalPhase.work);
      expect(controller.currentRepetition, 2);
    });

    test(
      'emits 3-2-1 countdown ticks once per second and 50m distance warning',
      () {
        final controller = LiveIntervalController();
        addTearDown(controller.dispose);

        final countdownTicks = <(int, IntervalPhase)>[];
        final distanceWarnings = <int>[];
        controller.onCountdownTick = (sec, next) =>
            countdownTicks.add((sec, next));
        controller.onDistanceWarning = distanceWarnings.add;

        // 1. Timed phase 3-2-1 ticks
        final timed = IntervalWorkoutPreset.builtInPresets.firstWhere(
          (p) => p.id == '10x1min',
        );
        controller.selectPreset(timed);
        controller.start();

        for (var sec = 56; sec <= 59; sec++) {
          controller.updateProgress(
            totalDistanceKm: sec * 0.004,
            movingElapsed: Duration(seconds: sec),
            isPaused: false,
          );
        }
        // Repeat at 59s -> must NOT emit second tick for 1s!
        controller.updateProgress(
          totalDistanceKm: 59 * 0.004,
          movingElapsed: const Duration(seconds: 59),
          isPaused: false,
        );
        expect(countdownTicks, [
          (3, IntervalPhase.recovery),
          (2, IntervalPhase.recovery),
          (1, IntervalPhase.recovery),
        ]);

        // 2. Distance phase <= 50 m warning once per phase
        final distPreset = IntervalWorkoutPreset.builtInPresets.firstWhere(
          (p) => p.id == '8x400',
        );
        controller.selectPreset(distPreset);
        controller.start();
        controller.updateProgress(
          totalDistanceKm: 0.32,
          movingElapsed: const Duration(seconds: 70),
          isPaused: false,
        );
        expect(distanceWarnings, isEmpty);

        controller.updateProgress(
          totalDistanceKm: 0.36,
          movingElapsed: const Duration(seconds: 80),
          isPaused: false,
        );
        controller.updateProgress(
          totalDistanceKm: 0.38,
          movingElapsed: const Duration(seconds: 85),
          isPaused: false,
        );
        expect(distanceWarnings, [40]);
      },
    );
  });

  group('ActivityRecordingScreen Live Running Controls UI', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            const MethodChannel('flutter_tts'),
            (_) async => null,
          );
    });

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(const MethodChannel('flutter_tts'), null);
    });

    testWidgets(
      'renders Czech title, dark map toggle, Auto-Pause & Intervaly at 1.35x',
      (tester) async {
        tester.view.physicalSize = const Size(393, 852);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final errors = <FlutterErrorDetails>[];
        final prevOnError = FlutterError.onError;
        FlutterError.onError = (details) {
          errors.add(details);
          prevOnError?.call(details);
        };
        addTearDown(() => FlutterError.onError = prevOnError);

        await AppLocaleController.instance.setLocaleCode('cs');
        addTearDown(
          () async => AppLocaleController.instance.setLocaleCode('en'),
        );

        await tester.pumpWidget(
          MaterialApp(
            locale: const Locale('cs'),
            supportedLocales: AppLocaleController.supportedLocales,
            localizationsDelegates: const [
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: const TextScaler.linear(1.35)),
              child: child!,
            ),
            home: const ActivityRecordingScreen(),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));

        expect(find.text('Běh'), findsWidgets);
        expect(find.text('Auto-Pause'), findsOneWidget);
        expect(find.text('Zap'), findsOneWidget);
        expect(find.text('Intervaly'), findsOneWidget);
        expect(
          find.bySemanticsLabel('Přepnout mapu na světlý režim'),
          findsOneWidget,
        );

        // Toggle Auto-Pause to Vyp
        await tester.tap(find.text('Auto-Pause'));
        await tester.pump();
        expect(find.text('Vyp'), findsOneWidget);

        // Pick 8 x 400 m interval preset
        await tester.tap(find.text('Intervaly'));
        await tester.pumpAndSettle();
        expect(find.text('Intervalový průvodce'), findsOneWidget);

        await tester.tap(find.text('8 × 400 m'));
        await tester.pumpAndSettle();
        expect(find.text('8 × 400 m'), findsWidgets);

        final overflowErrors = errors.where(
          (e) => e.exceptionAsString().contains('overflowed'),
        );
        expect(overflowErrors, isEmpty);
      },
    );
  });
}
