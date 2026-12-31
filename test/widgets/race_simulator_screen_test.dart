import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:athletics_app/models/game_mode_athlete.dart';
import 'package:athletics_app/screens/game_mode/equipment_shop_screen.dart';
import 'package:athletics_app/screens/game_world_safe_screen.dart';
import 'package:athletics_app/services/game_mode/unity_bridge.dart';
import 'package:athletics_app/services/haptic_service.dart';
import 'package:athletics_app/widgets/game_mode/race_simulator_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('RaceSimulatorScreen Widget Tests', () {
    late RaceSimulationPlan testPlan;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      await HapticService.init();

      final athlete = GameModeAthlete.defaultFor('Test Athlete');
      testPlan = RaceSimulationPlan(
        athlete: athlete,
        event: '100m',
        strategy: 'aggressive',
        meetName: 'Campus Stadium Invitational',
        meetLocation: 'Athletics World',
        meetSpotlight: 'Diamond Final Stage',
        meetDifficulty: 3,
        prestigeBase: 25,
        fansBase: 120,
      );
    });

    testWidgets('renders arena, header, event selectors, and start button', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(1080, 2160);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(home: RaceSimulatorScreen(plan: testPlan)),
      );
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('Campus Stadium Invitational'), findsOneWidget);
      expect(find.text('100m'), findsWidgets);
      expect(find.text('Start race'), findsWidgets);
      expect(find.text('Time'), findsOneWidget);
      expect(find.text('Energy'), findsOneWidget);
      expect(find.text('Speed'), findsOneWidget);
    });

    testWidgets(
      'launches race and displays interactive alternating stride buttons',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1080, 2160);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          MaterialApp(home: RaceSimulatorScreen(plan: testPlan)),
        );
        await tester.pump(const Duration(milliseconds: 100));

        // Wait for traveling and start sequence (pump until race is running)
        for (int i = 0; i < 240; i++) {
          await tester.pump(const Duration(milliseconds: 50));
          if (find.textContaining('LEFT').evaluate().isNotEmpty) {
            break;
          }
        }

        // Once race is running, alternating L/R stride buttons appear
        expect(find.textContaining('LEFT'), findsOneWidget);
        expect(find.textContaining('RIGHT'), findsOneWidget);

        // Tap Left Foot
        final leftBtn = find.textContaining('LEFT').first;
        await tester.tap(leftBtn, warnIfMissed: false);
        await tester.pump(const Duration(milliseconds: 50));

        // Tap Right Foot
        final rightBtn = find.textContaining('RIGHT').first;
        await tester.tap(rightBtn, warnIfMissed: false);
        await tester.pump(const Duration(milliseconds: 50));

        // Cadence streak increases
        expect(find.textContaining('CADENCE'), findsOneWidget);
      },
    );

    testWidgets('applies equipped wardrobe set and syncs telemetry to UnityBridge', (
      WidgetTester tester,
    ) async {
      UnityBridge.instance.clearPendingMessages();
      tester.view.physicalSize = const Size(1080, 2160);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final gearedPlan = RaceSimulationPlan(
        athlete: testPlan.athlete,
        event: '100m',
        strategy: 'aggressive',
        meetName: 'Diamond League Final',
        meetLocation: 'Zurich',
        meetSpotlight: 'Final Heat',
        meetDifficulty: 3,
        prestigeBase: 30,
        fansBase: 140,
        equippedIds: const {
          'singlet_stratos',
          'shorts_stratos',
          'shoe_stratos',
          'forearm_stratos',
          'coolvest_stratos',
        },
      );

      await tester.pumpWidget(
        MaterialApp(home: RaceSimulatorScreen(plan: gearedPlan)),
      );
      await tester.pump(const Duration(milliseconds: 100));

      for (int i = 0; i < 240; i++) {
        await tester.pump(const Duration(milliseconds: 50));
        if (UnityBridge
                .instance
                .lastSentPayloadByMethod['PhotoFinishDirector.UpdateSplitTelemetry'] !=
            null) {
          break;
        }
      }

      expect(find.textContaining('Set Stratos'), findsOneWidget);
      expect(
        UnityBridge
            .instance
            .lastSentPayloadByMethod['RunnerManager.PlayAthleteAnimation'],
        isNotNull,
      );
      expect(
        UnityBridge
            .instance
            .lastSentPayloadByMethod['PhotoFinishDirector.UpdateSplitTelemetry'],
        isNotNull,
      );
      expect(
        UnityBridge
            .instance
            .lastSentPayloadByMethod['BiometricsDirector.UpdateLiveBiometrics'],
        isNotNull,
      );
      expect(
        UnityBridge
            .instance
            .lastSentPayloadByMethod['AthleteBiomechanicsDirector.ConfigureBiomechanicsAndAudio'],
        isNotNull,
      );
      expect(
        UnityBridge
            .instance
            .lastSentPayloadByMethod['StartSystemDirector.ConfigureStartBlockSensors'],
        isNotNull,
      );
      expect(
        UnityBridge
            .instance
            .lastSentPayloadByMethod['StartSystemDirector.TriggerElectronicGunAndRecall'],
        isNotNull,
      );
    });

    test(
      'GameModeAthlete applies HRV relaxation and Rhythm drill progression',
      () {
        final base = GameModeAthlete.defaultFor('Wave24 Runner').copyWith(
          energy: 68,
          morale: 60,
          mental: 70,
          reaction: 72,
          technique: 74,
        );
        final afterHrv = base.applyHrvSession(hrvIndex: 72.5);
        expect(afterHrv.energy, 78);
        expect(afterHrv.morale, 68);
        expect(afterHrv.mental, 71);

        final afterRhythm = afterHrv.applyRhythmDrillSession(
          score: 900,
          maxCombo: 22,
          completed: true,
        );
        expect(afterRhythm.trainingSessions, base.trainingSessions + 1);
        expect(afterRhythm.reaction, 73);
        expect(afterRhythm.technique, 75);
        expect(afterRhythm.morale, 78);
      },
    );

    test(
      'GameModeAthlete formats 800m m:ss.xx, parses PB, and applies physio recovery',
      () {
        final base = GameModeAthlete.defaultFor(
          'Wave23 Runner',
        ).copyWith(energy: 62);
        expect(base.formatPerformance('800m', 105.42), '1:45.42');

        final first = base.applyRaceOutcome(
          result: GameRaceResult(
            meetName: 'Ostrava',
            event: '800m',
            place: 2,
            performance: '1:46.15',
            summary: 'Heat',
            prestigeChange: 8,
            fansChange: 40,
            timestamp: DateTime(2026, 11, 24),
          ),
          placement: 2,
          energyDelta: -20,
          moraleDelta: 7,
          formDelta: 6,
          prestigeDelta: 8,
          fansDelta: 40,
        );
        final pbRun = first.applyRaceOutcome(
          result: GameRaceResult(
            meetName: 'Final',
            event: '800m',
            place: 1,
            performance: '1:44.08',
            summary: 'Gold',
            prestigeChange: 15,
            fansChange: 80,
            timestamp: DateTime(2026, 11, 24, 1),
          ),
          placement: 1,
          energyDelta: -20,
          moraleDelta: 7,
          formDelta: 6,
          prestigeDelta: 15,
          fansDelta: 80,
        );
        expect(pbRun.bestMetricByEvent()['800m'], closeTo(104.08, 0.001));

        final recovered = pbRun.applyPhysioRecovery(musclesReleased: 1);
        expect(recovered.energy, greaterThan(pbRun.energy));
        expect(recovered.form, greaterThanOrEqualTo(pbRun.form));
      },
    );

    testWidgets(
      'GameWorldSafeScreen cycles atmosphere from DEN through rain without error',
      (WidgetTester tester) async {
        UnityBridge.instance.clearPendingMessages();
        tester.view.physicalSize = const Size(1080, 2160);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData.dark(useMaterial3: true),
            home: GameWorldSafeScreen(
              athlete: GameModeAthlete.defaultFor('Athlete'),
              initialAtmosphereKey: 'day',
              isTab: true,
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 200));

        expect(find.text('DAY'), findsOneWidget);
        await tester.tap(find.text('DAY'));
        await tester.pump(const Duration(milliseconds: 100));
        expect(find.text('DUSK'), findsOneWidget);
        expect(
          UnityBridge
              .instance
              .lastSentPayloadByMethod['WorldEnvironmentManager.SetLightingPreset'],
          contains('golden_hour'),
        );

        await tester.tap(find.text('DUSK'));
        await tester.pump(const Duration(milliseconds: 100));
        expect(find.text('NIGHT'), findsOneWidget);

        await tester.tap(find.text('NIGHT'));
        await tester.pump(const Duration(milliseconds: 100));
        expect(find.text('RAIN'), findsOneWidget);
        expect(
          UnityBridge
              .instance
              .lastSentPayloadByMethod['WorldEnvironmentManager.SetTrackAndWeatherState'],
          contains('0.78'),
        );
        expect(tester.takeException(), isNull);
      },
    );

    test(
      'GameModeAthlete.applyRaceOutcome updates stats, history, and 60m PB ordering',
      () {
        final base = GameModeAthlete.defaultFor('Wave22 Runner');
        final slower = base.applyRaceOutcome(
          result: GameRaceResult(
            meetName: 'Open',
            event: '60m',
            place: 3,
            performance: '7.12 s',
            summary: 'Heat 1',
            prestigeChange: 5,
            fansChange: 20,
            timestamp: DateTime(2026, 11, 24),
          ),
          placement: 3,
          energyDelta: -14,
          moraleDelta: 7,
          formDelta: 6,
          prestigeDelta: 5,
          fansDelta: 20,
        );
        final faster = slower.applyRaceOutcome(
          result: GameRaceResult(
            meetName: 'Final',
            event: '60m',
            place: 1,
            performance: '6.68 s',
            summary: 'Gold',
            prestigeChange: 12,
            fansChange: 60,
            timestamp: DateTime(2026, 11, 24, 1),
          ),
          placement: 1,
          energyDelta: -14,
          moraleDelta: 7,
          formDelta: 6,
          prestigeDelta: 12,
          fansDelta: 60,
        );
        expect(faster.raceCount, 2);
        expect(faster.wins, 1);
        expect(faster.podiums, 2);
        expect(faster.bestMetricByEvent()['60m'], closeTo(6.68, 0.001));
      },
    );

    testWidgets(
      'GameWorldSafeScreen opens real EquipmentShopScreen from boutique zone',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1080, 2160);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData.dark(useMaterial3: true),
            home: GameWorldSafeScreen(
              athlete: GameModeAthlete.defaultFor('Athlete'),
              initialAtmosphereKey: 'day',
              isTab: true,
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 200));

        final shopLabel = find.bySemanticsLabel(
          RegExp(r'^Boutique & Spikes\b'),
        );
        await tester.ensureVisible(shopLabel);
        await tester.tap(shopLabel);
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pump(const Duration(milliseconds: 300));

        expect(find.byType(EquipmentShopScreen), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    test(
      'GameModeAthlete.cycleRaceStrategy, RaceSimulationOutcome.rivalGapSeconds, and CrowdAudioDirector sync work',
      () async {
        final base = GameModeAthlete.defaultFor('Wave25 Athlete');
        expect(base.raceStrategy, 'Balanced');
        final aggressive = base.cycleRaceStrategy();
        expect(aggressive.raceStrategy, 'Aggressive');
        final controlled = aggressive.cycleRaceStrategy();
        expect(controlled.raceStrategy, 'Controlled');
        expect(controlled.cycleRaceStrategy().raceStrategy, 'Balanced');

        final outcome = RaceSimulationOutcome(
          result: GameRaceResult(
            meetName: 'Diamond Final',
            event: '100m',
            place: 1,
            performance: '9.86 s',
            summary: 'Gold',
            prestigeChange: 15,
            fansChange: 90,
            timestamp: DateTime(2026, 11, 24),
          ),
          placement: 1,
          metricValue: 9.86,
          energyDelta: -14,
          moraleDelta: 8,
          formDelta: 6,
          prestigeDelta: 15,
          fansDelta: 90,
          winsDelta: 1,
          podiumsDelta: 1,
          rivalGapSeconds: -0.18,
          finishSpeedMps: 10.35,
          peakCadenceSpm: 254.0,
          maxStrideLengthMeters: 2.38,
        );
        expect(outcome.rivalGapSeconds, closeTo(-0.18, 0.001));
        expect(outcome.finishSpeedMps, closeTo(10.35, 0.001));
        expect(outcome.peakCadenceSpm, closeTo(254.0, 0.001));
        expect(outcome.maxStrideLengthMeters, closeTo(2.38, 0.001));

        final nextEvent = base.cycleFocusEvent();
        expect(nextEvent.focusEvent, '200m');
        expect(nextEvent.focusEvent, isNot(base.focusEvent));

        final warmed = base.applyWarmupActivation();
        expect(warmed.form, greaterThan(base.form));
        expect(warmed.energy, lessThan(base.energy));
        final cryoRecovered = warmed.applyCryoRecoveryBoost();
        expect(cryoRecovered.energy, warmed.energy + 6);
        expect(cryoRecovered.morale, greaterThan(warmed.morale));

        UnityBridge.instance.clearPendingMessages();
        await UnityBridge.instance.updateCrowdExcitementAndChants(
          excitement01: 0.86,
          bellLapActive: true,
          stadiumSection: 'HomeStraight',
        );
        final crowdMsg = UnityBridge
            .instance
            .lastSentPayloadByMethod['CrowdAudioDirector.UpdateCrowdExcitementAndChants'];
        expect(crowdMsg, contains('0.86'));
        expect(crowdMsg, contains('HomeStraight'));

        await UnityBridge.instance.updateAerialBroadcastAndLasers(
          droneTrackingSpeed: 9.8,
          victoryLaserIntensity: 1.0,
          activeShowMode: 'FinalSprint',
        );
        final skyMsg = UnityBridge
            .instance
            .lastSentPayloadByMethod['SkyShowDirector.UpdateAerialBroadcastAndLasers'];
        expect(skyMsg, contains('FinalSprint'));

        await UnityBridge.instance.updateRelayAndFieldTelemetry(
          reactionWindowMs: 145.0,
          takeoffAngleDeg: 21.5,
          releaseVelocityMps: 10.2,
          disciplinePhase: 'PeakDrive',
        );
        final fieldMsg = UnityBridge
            .instance
            .lastSentPayloadByMethod['FieldTelemetryDirector.UpdateRelayAndFieldTelemetry'];
        expect(fieldMsg, contains('PeakDrive'));

        await UnityBridge.instance.updateGiantScoreboardAndLedRibbon(
          leaderName: 'Project Velocity',
          eventCode: '200m',
          liveClockText: '19.52 s',
          splitSpeedKmh: 38.2,
          ribbonMode: 'LiveRace',
        );
        final boardMsg = UnityBridge
            .instance
            .lastSentPayloadByMethod['ScoreboardDirector.UpdateGiantScoreboardAndLedRibbon'];
        expect(boardMsg, contains('19.52 s'));
      },
    );

    testWidgets(
      'GameWorldSafeScreen cycles athlete race strategy, discipline, and warmup form',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1080, 2160);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final startAthlete = GameModeAthlete.defaultFor(
          'Athlete',
        ).copyWith(energy: 80, form: 50);
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData.dark(useMaterial3: true),
            home: GameWorldSafeScreen(
              athlete: startAthlete,
              initialAtmosphereKey: 'day',
              isTab: true,
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 200));

        expect(find.text('100m • Tactic: Balanced'), findsOneWidget);
        await tester.tap(find.text('100m • Tactic: Balanced'));
        await tester.pump(const Duration(milliseconds: 100));

        expect(find.text('100m • Tactic: Aggressive'), findsOneWidget);

        await tester.longPress(find.text('100m • Tactic: Aggressive'));
        await tester.pump(const Duration(milliseconds: 100));
        expect(find.text('200m • Tactic: Aggressive'), findsOneWidget);

        expect(find.text('50%'), findsOneWidget);
        await tester.tap(find.text('Form'));
        await tester.pump(const Duration(milliseconds: 100));
        expect(find.text('55%'), findsOneWidget);
        expect(find.text('77%'), findsOneWidget);
        expect(
          UnityBridge
              .instance
              .lastSentPayloadByMethod['RunnerManager.PlayAthleteAnimation'],
          contains('Anim_WarmupDynamicLegSwing'),
        );

        await tester.tap(find.text('Energy'));
        await tester.pump(const Duration(milliseconds: 100));
        expect(find.text('83%'), findsOneWidget);
        expect(
          UnityBridge
              .instance
              .lastSentPayloadByMethod['RunnerManager.PlayAthleteAnimation'],
          contains('Anim_ExhaustedHandsOnKnees'),
        );
        expect(tester.takeException(), isNull);
      },
    );
  });
}
