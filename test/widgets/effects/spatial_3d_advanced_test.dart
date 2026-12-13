import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:athletics_app/localization/app_locale_controller.dart';
import 'package:athletics_app/models/game_mode_athlete.dart';
import 'package:athletics_app/screens/game_mode/decathlon_hub_screen.dart';
import 'package:athletics_app/screens/game_mode/meet_lobby_screen.dart';
import 'package:athletics_app/screens/game_mode/shoe_lab_screen.dart';
import 'package:athletics_app/screens/game_mode/training_screen.dart';
import 'package:athletics_app/screens/training/cardio_drift_screen.dart';
import 'package:athletics_app/screens/wellness/special_3d_effects_showcase_screen.dart';
import 'package:athletics_app/widgets/effects/effects.dart';
import 'package:athletics_app/widgets/rankings/race_result_dialog.dart';
import 'package:athletics_app/widgets/today/today_activity_card.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({'app_locale_code': 'cs'});
    await AppLocaleController.instance.setLocaleCode('cs');
  });

  tearDown(() async {
    await AppLocaleController.instance.setLocaleCode('en');
  });

  group('Spatial3DFootStrikeMap Tests', () {
    testWidgets('renders 3D foot strike map with telemetry badges', (
      tester,
    ) async {
      FootStrikeType? selectedStrike;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: Spatial3DFootStrikeMap(
                height: 340,
                strikeType: FootStrikeType.midfootStrike,
                pronationAngleDeg: -2.0,
                cadenceBpm: 184,
                contactTimeMs: 205,
                onStrikeTypeChanged: (type) => selectedStrike = type,
              ),
            ),
          ),
        ),
      );

      expect(find.byType(Spatial3DFootStrikeMap), findsOneWidget);
      expect(find.text('184 spm'), findsOneWidget);
      expect(find.text('205 ms'), findsOneWidget);
      expect(find.textContaining('Neutral Gait'), findsOneWidget);

      // Tap HEEL STRIKE chip
      await tester.tap(find.text('HEEL STRIKE'));
      await tester.pump(const Duration(milliseconds: 100));
      expect(selectedStrike, FootStrikeType.heelStrike);

      // Tap FOREFOOT chip
      await tester.tap(find.text('FOREFOOT'));
      await tester.pump(const Duration(milliseconds: 100));
      expect(selectedStrike, FootStrikeType.forefootStrike);

      // Tap Reset 3D View button
      await tester.tap(find.byTooltip('Reset 3D View'));
      await tester.pump(const Duration(milliseconds: 100));
    });

    testWidgets('displays pronation categories accurately', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Spatial3DFootStrikeMap(
              pronationAngleDeg: 9.5, // Severe overpronation
            ),
          ),
        ),
      );

      expect(find.textContaining('High Overpronation (+9.5°)'), findsOneWidget);
    });
  });

  group('Spatial3DTrophyShowcase Tests', () {
    testWidgets(
      'renders 3D trophy room and responds to material/design switches',
      (tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: Center(
                child: Spatial3DTrophyShowcase(
                  design: TrophyDesign.championshipCup,
                  material: TrophyMaterial.gold24K,
                  athleteName: 'PAVEL NOVOSAD',
                  eventTitle: '100M FINAL',
                  achievement: '9.82s (PB)',
                ),
              ),
            ),
          ),
        );

        expect(find.byType(Spatial3DTrophyShowcase), findsOneWidget);
        expect(find.text('PAVEL NOVOSAD'), findsOneWidget);
        expect(find.text('100M FINAL'), findsOneWidget);
        expect(find.text('9.82s (PB)'), findsOneWidget);

        // Switch to PLATINUM material
        await tester.tap(find.text('PLATINUM'));
        await tester.pump(const Duration(milliseconds: 100));

        // Switch to STAR medal design
        await tester.tap(find.text('STAR'));
        await tester.pump(const Duration(milliseconds: 100));

        // Switch to CRYSTAL design
        await tester.tap(find.text('CRYSTAL'));
        await tester.pump(const Duration(milliseconds: 100));

        // Switch to SHIELD design
        await tester.tap(find.text('SHIELD'));
        await tester.pump(const Duration(milliseconds: 100));

        // Reset orbit button
        await tester.tap(find.byTooltip('Reset Orbit'));
        await tester.pump(const Duration(milliseconds: 100));
      },
    );
  });

  group('Spatial3DElevationRibbon Tests', () {
    testWidgets('renders 3D route elevation ribbon and scrubber', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Center(
              child: Spatial3DElevationRibbon(
                courseTitle: 'TEST TRAIL 10K',
                totalDistanceKm: 10.0,
                totalGainMeters: 345.0,
              ),
            ),
          ),
        ),
      );

      expect(find.byType(Spatial3DElevationRibbon), findsOneWidget);
      expect(find.text('TEST TRAIL 10K'), findsOneWidget);
      expect(find.textContaining('10.0 KM'), findsOneWidget);

      // Find scrubber slider and adjust progress
      final sliderFinder = find.byType(Slider);
      expect(sliderFinder, findsOneWidget);
      await tester.drag(sliderFinder, const Offset(60, 0));
      await tester.pump(const Duration(milliseconds: 100));

      // Resume auto tour button should appear when scrubbed
      final resumeBtn = find.text('Resume Auto Tour');
      if (resumeBtn.evaluate().isNotEmpty) {
        await tester.tap(resumeBtn);
        await tester.pump(const Duration(milliseconds: 100));
      }

      // Reset camera
      await tester.tap(find.byTooltip('Reset Camera'));
      await tester.pump(const Duration(milliseconds: 100));
    });
  });

  group('RaceResultDialog 3D Integration Tests', () {
    testWidgets(
      'shows 3D podium ceremony button and opens celebration bottom sheet',
      (tester) async {
        final mockResult = GameRaceResult(
          meetName: 'Diamond League Monaco',
          event: '100m Men',
          place: 1,
          performance: '9.81s',
          prestigeChange: 15,
          fansChange: 500,
          summary: 'Phenomenal victory with world lead time!',
          timestamp: DateTime(2026, 8, 10),
        );

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Center(
                child: RaceResultDialog(result: mockResult, placement: 1),
              ),
            ),
          ),
        );

        expect(find.text('3D Podium Ceremony'), findsOneWidget);

        // Tap 3D Podium Ceremony
        await tester.tap(find.text('3D Podium Ceremony'));
        await tester.pump(const Duration(milliseconds: 200));

        expect(find.text('3D PODIUM CEREMONY'), findsOneWidget);
        expect(find.byType(Spatial3DPodium), findsOneWidget);
      },
    );
  });

  group('TodayActivityCard 3D Integration Tests', () {
    testWidgets('renders TodayActivityCard with enable3DTilt', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Center(
              child: TodayActivityCard(
                activityName: 'Morning Sprint Intervals',
                activityType: 'run',
                distanceKm: 8.4,
                durationMinutes: 45,
                trainingLoad: 120.0,
                avgHeartRate: 165,
                enable3DTilt: true,
              ),
            ),
          ),
        ),
      );

      expect(find.byType(TodayActivityCard), findsOneWidget);
      expect(find.byType(Spatial3DTiltCard), findsOneWidget);
      expect(find.text('Morning Sprint Intervals'), findsOneWidget);
    });
  });

  group('ShoeLabScreen 3D Integration Tests', () {
    testWidgets('toggles 3D outsole strike biomechanics visualizer', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(800, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(const MaterialApp(home: ShoeLabScreen()));

      // Verify ZOBRAZIT 3D button exists
      final view3dBtn = find.text('ZOBRAZIT 3D');
      await tester.ensureVisible(view3dBtn);
      expect(view3dBtn, findsOneWidget);

      // Tap ZOBRAZIT 3D
      await tester.tap(view3dBtn);
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('SKRÝT 3D'), findsOneWidget);
      expect(find.byType(Spatial3DFootStrikeMap), findsOneWidget);

      // Switch to 3D Exploded Model
      final explodedChip = find.text('3D EXPLODOVANÝ MODEL');
      expect(explodedChip, findsOneWidget);
      await tester.tap(explodedChip);
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.byType(Spatial3DExplodedShoe), findsOneWidget);
    });
  });

  group('Special3DEffectsShowcaseScreen New Tabs Tests', () {
    testWidgets(
      'navigates to 3D Foot Strike, Trophy Room, and Elevation tabs',
      (tester) async {
        tester.view.physicalSize = const Size(1200, 1000);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        await tester.pumpWidget(
          const MaterialApp(home: Special3DEffectsShowcaseScreen()),
        );

        // 1. Switch to 3D Foot Strike tab
        final footStrikeTab = find.text('3D Foot Strike');
        await tester.ensureVisible(footStrikeTab);
        await tester.tap(footStrikeTab);
        await tester.pump(const Duration(milliseconds: 150));
        expect(find.byType(Spatial3DFootStrikeMap), findsOneWidget);

        // 2. Switch to 3D Trophy Room tab
        final trophyTab = find.text('3D Trophy Room');
        await tester.ensureVisible(trophyTab);
        await tester.tap(trophyTab);
        await tester.pump(const Duration(milliseconds: 150));
        expect(find.byType(Spatial3DTrophyShowcase), findsOneWidget);

        // 3. Switch to 3D Elevation tab
        final elevTab = find.text('3D Elevation');
        await tester.ensureVisible(elevTab);
        await tester.tap(elevTab);
        await tester.pump(const Duration(milliseconds: 150));
        expect(find.byType(Spatial3DElevationRibbon), findsOneWidget);

        // 4. Switch to 3D Muscle Anatomy tab
        final muscleTab = find.text('3D Muscle Anatomy');
        await tester.ensureVisible(muscleTab);
        await tester.tap(muscleTab);
        await tester.pump(const Duration(milliseconds: 150));
        expect(find.byType(Spatial3DMuscleAnatomy), findsOneWidget);

        // 5. Switch to 3D Slipstream tab
        final slipstreamTab = find.text('3D Slipstream');
        await tester.ensureVisible(slipstreamTab);
        await tester.tap(slipstreamTab);
        await tester.pump(const Duration(milliseconds: 150));
        expect(find.byType(Spatial3DSlipstreamTunnel), findsOneWidget);

        // 6. Switch to 3D Start Blocks tab
        final blocksTab = find.text('3D Start Blocks');
        await tester.ensureVisible(blocksTab);
        await tester.tap(blocksTab);
        await tester.pump(const Duration(milliseconds: 150));
        expect(find.byType(Spatial3DStartBlockRig), findsOneWidget);

        // 7. Switch to 3D Stadium Track tab
        final trackTab = find.text('3D Stadium Track');
        await tester.ensureVisible(trackTab);
        await tester.tap(trackTab);
        await tester.pump(const Duration(milliseconds: 150));
        expect(find.byType(Spatial3DStadiumTrack), findsOneWidget);

        // 8. Switch to 3D Cardio Matrix tab
        final cardioTab = find.text('3D Cardio Matrix');
        await tester.ensureVisible(cardioTab);
        await tester.tap(cardioTab);
        await tester.pump(const Duration(milliseconds: 150));
        expect(find.byType(Spatial3DCardioMatrix), findsOneWidget);

        // 9. Switch to 3D Exploded Shoe tab
        final shoeTab = find.text('3D Exploded Shoe');
        await tester.ensureVisible(shoeTab);
        await tester.tap(shoeTab);
        await tester.pump(const Duration(milliseconds: 150));
        expect(find.byType(Spatial3DExplodedShoe), findsOneWidget);

        // 10. Switch to 3D Jump Arc tab
        final jumpTab = find.text('3D Jump Arc');
        await tester.ensureVisible(jumpTab);
        await tester.tap(jumpTab);
        await tester.pump(const Duration(milliseconds: 150));
        expect(find.byType(Spatial3DJumpTrajectory), findsOneWidget);

        // 11. Switch to 3D Implement Aero tab
        final aeroTab = find.text('3D Implement Aero');
        await tester.ensureVisible(aeroTab);
        await tester.tap(aeroTab);
        await tester.pump(const Duration(milliseconds: 150));
        expect(find.byType(Spatial3DJavelinAero), findsOneWidget);

        // 12. Switch to 3D Hurdle Trajectory tab
        final hurdleTab = find.text('3D Hurdle Trajectory');
        await tester.ensureVisible(hurdleTab);
        await tester.tap(hurdleTab);
        await tester.pump(const Duration(milliseconds: 150));
        expect(find.byType(Spatial3DHurdleKinematics), findsOneWidget);

        // 13. Switch to 3D Relay Handover tab
        final relayTab = find.text('3D Relay Handover');
        await tester.ensureVisible(relayTab);
        await tester.tap(relayTab);
        await tester.pump(const Duration(milliseconds: 150));
        expect(find.byType(Spatial3DRelayExchange), findsOneWidget);

        // 14. Switch to 3D Pole Vault Dynamics tab
        final pvTab = find.text('3D Pole Vault Dynamics');
        await tester.ensureVisible(pvTab);
        await tester.tap(pvTab);
        await tester.pump(const Duration(milliseconds: 150));
        expect(find.byType(Spatial3DPoleVaultMechanics), findsOneWidget);

        // 15. Switch to 3D Discus Vortex tab
        final discusTab = find.text('3D Discus Vortex');
        await tester.ensureVisible(discusTab);
        await tester.tap(discusTab);
        await tester.pump(const Duration(milliseconds: 150));
        expect(find.byType(Spatial3DDiscusThrowVortex), findsOneWidget);
      },
    );
  });

  group('Spatial3DMuscleAnatomy Tests', () {
    testWidgets(
      'renders muscle anatomy, flips anterior/posterior, and inspects muscles',
      (tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: Center(child: Spatial3DMuscleAnatomy(height: 380)),
            ),
          ),
        );

        expect(find.byType(Spatial3DMuscleAnatomy), findsOneWidget);
        expect(find.textContaining('READINESS:'), findsOneWidget);
        expect(find.text('ANTERIOR (FRONT)'), findsOneWidget);

        // Flip to Posterior view
        await tester.tap(find.text('ANTERIOR (FRONT)'));
        await tester.pump(const Duration(milliseconds: 100));
        expect(find.text('POSTERIOR (BACK)'), findsOneWidget);

        // Flip back to Anterior view
        await tester.tap(find.text('POSTERIOR (BACK)'));
        await tester.pump(const Duration(milliseconds: 100));
        expect(find.text('ANTERIOR (FRONT)'), findsOneWidget);

        // Tap on a muscle quick selector chip (e.g. QUADRICEPS)
        final quadsChip = find.text('QUADRICEPS');
        expect(quadsChip, findsOneWidget);
        await tester.tap(quadsChip);
        await tester.pump(const Duration(milliseconds: 150));

        // Inspector card should now show Quads data
        expect(find.textContaining('Quadriceps Femoris'), findsOneWidget);
        expect(find.textContaining('DOMS'), findsOneWidget);
      },
    );
  });

  group('Spatial3DSlipstreamTunnel Tests', () {
    testWidgets(
      'renders aerodynamic tunnel and responds to wind type / speed changes',
      (tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: Center(
                child: Spatial3DSlipstreamTunnel(
                  runnerSpeedMs: 5.8,
                  windSpeedMs: 2.5,
                  windType: SlipstreamWindType.headwind,
                  height: 380,
                ),
              ),
            ),
          ),
        );

        expect(find.byType(Spatial3DSlipstreamTunnel), findsOneWidget);
        expect(find.text('AIR VELOCITY'), findsOneWidget);
        expect(find.text('DRAG POWER'), findsOneWidget);
        expect(find.text('DRAFT SAVINGS'), findsOneWidget);

        // Switch wind mode to TAILWIND
        await tester.tap(find.text('TAILWIND'));
        await tester.pump(const Duration(milliseconds: 100));

        // Switch wind mode to CROSSWIND
        await tester.tap(find.text('CROSSWIND'));
        await tester.pump(const Duration(milliseconds: 100));

        // Drag wind velocity slider
        final sliderFinder = find.byType(Slider);
        expect(sliderFinder, findsOneWidget);
        await tester.drag(sliderFinder, const Offset(30, 0));
        await tester.pump(const Duration(milliseconds: 100));
      },
    );
  });

  group('Spatial3DStartBlockRig Tests', () {
    testWidgets(
      'renders starting block rig, adjusts pedal angles, and simulates launch',
      (tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: Center(
                child: Spatial3DStartBlockRig(
                  frontAngleDeg: 50.0,
                  rearAngleDeg: 65.0,
                  height: 380,
                ),
              ),
            ),
          ),
        );

        expect(find.byType(Spatial3DStartBlockRig), findsOneWidget);
        expect(find.text('REACTION TIME'), findsOneWidget);
        expect(find.text('LOAD CELLS (F / R)'), findsOneWidget);
        expect(find.text('EXIT ANGLE'), findsOneWidget);
        expect(find.text('TEST SPRINT LAUNCH (SIMULATION)'), findsOneWidget);

        // Adjust pedal sliders
        final sliders = find.byType(Slider);
        expect(sliders, findsNWidgets(2));
        await tester.drag(sliders.first, const Offset(20, 0));
        await tester.pump(const Duration(milliseconds: 100));

        // Tap TEST SPRINT LAUNCH button
        await tester.tap(find.text('TEST SPRINT LAUNCH (SIMULATION)'));
        await tester.pump(const Duration(milliseconds: 950));
        await tester.pump(const Duration(milliseconds: 1500));
        await tester.pump(const Duration(milliseconds: 1900));
      },
    );
  });

  group('TrainingScreen 3D Integration Tests', () {
    testWidgets(
      'displays 3D Start Block banner and opens modal with Spatial3DStartBlockRig',
      (tester) async {
        tester.view.physicalSize = const Size(800, 1400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        await tester.pumpWidget(
          const MaterialApp(
            home: TrainingScreen(
              energy: 90,
              morale: 85,
              coins: 350,
              trainingLoad: 40,
              injuryStatus: 'Fit',
            ),
          ),
        );

        final bannerText = find.text('3D START BLOKY & REAKČNÍ ČAS');
        await tester.ensureVisible(bannerText);
        expect(bannerText, findsOneWidget);

        // Tap to open 3D start block modal
        await tester.tap(bannerText);
        await tester.pump(const Duration(milliseconds: 250));

        expect(find.byType(Spatial3DStartBlockRig), findsOneWidget);
        expect(
          find.text('3D OLYMPIJSKÉ START BLOKY & REAKČNÍ RIG'),
          findsOneWidget,
        );
      },
    );
  });

  group('Spatial3DStadiumTrack Tests', () {
    testWidgets(
      'renders 3D stadium track, switches lanes, and changes event preset',
      (tester) async {
        int? selectedLane;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Center(
                child: Spatial3DStadiumTrack(
                  initialLane: 4,
                  eventPreset: TrackEventPreset.sprint200m,
                  height: 380,
                  onLaneChanged: (lane) => selectedLane = lane,
                ),
              ),
            ),
          ),
        );

        expect(find.byType(Spatial3DStadiumTrack), findsOneWidget);
        expect(find.text('ACTIVE LANE'), findsOneWidget);
        expect(find.text('LANE 4 / 8'), findsOneWidget);
        expect(find.text('CURVE / STAGGER'), findsOneWidget);
        expect(find.text('LATERAL G-FORCE'), findsOneWidget);

        // Tap Lane 7
        final lane7Btn = find.text('7');
        expect(lane7Btn, findsOneWidget);
        await tester.tap(lane7Btn);
        await tester.pump(const Duration(milliseconds: 100));

        expect(selectedLane, 7);
        expect(find.text('LANE 7 / 8'), findsOneWidget);

        // Switch to 400m Long Sprint preset chip
        final sprint400mChip = find.text('400m Long Sprint');
        expect(sprint400mChip, findsOneWidget);
        await tester.tap(sprint400mChip);
        await tester.pump(const Duration(milliseconds: 100));

        // Tap Reset camera button
        await tester.tap(find.byIcon(Icons.refresh));
        await tester.pump(const Duration(milliseconds: 100));
      },
    );
  });

  group('Spatial3DCardioMatrix Tests', () {
    testWidgets(
      'renders 3D cardio matrix, switches training zones, and adjusts BPM',
      (tester) async {
        int? reportedBpm;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Center(
                child: Spatial3DCardioMatrix(
                  initialBpm: 145,
                  height: 380,
                  onBpmChanged: (bpm) => reportedBpm = bpm,
                ),
              ),
            ),
          ),
        );

        expect(find.byType(Spatial3DCardioMatrix), findsOneWidget);
        expect(find.text('HEART RATE'), findsOneWidget);
        expect(find.text('CARDIAC OUTPUT'), findsOneWidget);
        expect(find.text('EST. LACTATE'), findsOneWidget);

        // Switch to Z4 THRESHOLD zone
        final z4Chip = find.text('Z4 THRESHOLD');
        expect(z4Chip, findsOneWidget);
        await tester.tap(z4Chip);
        await tester.pump(const Duration(milliseconds: 100));
        expect(reportedBpm, 172);

        // Adjust BPM slider
        final slider = find.byType(Slider);
        expect(slider, findsOneWidget);
        await tester.drag(slider, const Offset(30, 0));
        await tester.pump(const Duration(milliseconds: 100));

        // Reset camera
        await tester.tap(find.byIcon(Icons.refresh));
        await tester.pump(const Duration(milliseconds: 100));
      },
    );
  });

  group('CardioDriftScreen 3D Integration Tests', () {
    testWidgets('toggles 3D cardio chamber & myocardial matrix', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(800, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(const MaterialApp(home: CardioDriftScreen()));

      final toggleBtn = find.text('ZOBRAZIT 3D');
      await tester.ensureVisible(toggleBtn);
      expect(toggleBtn, findsOneWidget);

      // Tap ZOBRAZIT 3D
      await tester.tap(toggleBtn);
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('SKRÝT 3D'), findsOneWidget);
      expect(find.byType(Spatial3DCardioMatrix), findsOneWidget);
    });
  });

  group('MeetLobbyScreen 3D Integration Tests', () {
    testWidgets('opens 3D stadium & track tactics modal from lane card', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(800, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      const mockData = MeetLobbyData(
        meetId: 'm-monaco-2026',
        meetName: 'Herculis EBS Monaco',
        tier: 'diamond',
        round: 'final',
        heat: 1,
        week: 12,
        eventName: '200m Sprint',
        lane: 5,
        stadiumName: 'Stade Louis II',
        weather: 'clear',
        windSpeed: 0.8,
        energy: 95,
        morale: 90,
        trainingLoad: 45,
        injuryStatus: 'healthy',
        startList: [
          StartListEntry(lane: 4, name: 'Noah Lyles', personalBestMs: 1931),
          StartListEntry(
            lane: 5,
            name: 'You',
            personalBestMs: 1945,
            isPlayer: true,
          ),
        ],
      );

      await tester.pumpWidget(
        const MaterialApp(home: MeetLobbyScreen(data: mockData)),
      );

      final trackBtn = find.text('3D STADION & TAKTIKA DRÁHY (DRÁHA 5)');
      await tester.ensureVisible(trackBtn);
      expect(trackBtn, findsOneWidget);

      // Tap button to open 3D modal
      await tester.tap(trackBtn);
      await tester.pump(const Duration(milliseconds: 250));

      expect(find.byType(Spatial3DStadiumTrack), findsOneWidget);
      expect(
        find.text('3D OLYMPIJSKÝ STADION & TAKTIKA DRÁHY 5'),
        findsOneWidget,
      );
    });
  });

  group('Spatial3DExplodedShoe Tests', () {
    testWidgets('renders 3D exploded shoe and responds to pin changes', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Center(
              child: Spatial3DExplodedShoe(height: 400, initialExplosion: 0.5),
            ),
          ),
        ),
      );

      expect(find.byType(Spatial3DExplodedShoe), findsOneWidget);
      expect(find.text('ENERGY RETURN'), findsOneWidget);
      expect(find.text('PLATE RIGIDITY'), findsOneWidget);
      expect(find.text('SPIKE PINS'), findsOneWidget);
      expect(find.text('3D EXPLODED VIEW'), findsOneWidget);

      // Tap Ceramic Pin selector
      final ceramicPinBtn = find.text('Ceramic Pyramid (6mm)');
      expect(ceramicPinBtn, findsOneWidget);
      await tester.tap(ceramicPinBtn);
      await tester.pump(const Duration(milliseconds: 100));

      // Tap Titanium Shark Pin selector
      final sharkPinBtn = find.text('Titanium OmniShark (7mm)');
      expect(sharkPinBtn, findsOneWidget);
      await tester.tap(sharkPinBtn);
      await tester.pump(const Duration(milliseconds: 100));
    });
  });

  group('Spatial3DJumpTrajectory Tests', () {
    testWidgets('renders 3D jump trajectory and switches events', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Center(
              child: Spatial3DJumpTrajectory(
                height: 400,
                initialDiscipline: JumpDiscipline.highJump,
                barHeightMeters: 2.15,
              ),
            ),
          ),
        ),
      );

      expect(find.byType(Spatial3DJumpTrajectory), findsOneWidget);
      expect(find.text('APEX HEIGHT'), findsOneWidget);
      expect(find.text('BAR CLEARANCE'), findsOneWidget);
      expect(find.text('TAKEOFF SPEED'), findsOneWidget);

      // Switch to Pole Vault
      final pvChip = find.text('Pole Vault');
      expect(pvChip, findsOneWidget);
      await tester.tap(pvChip);
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('Pole Vault'), findsOneWidget);

      // Switch to Long Jump
      final ljChip = find.text('Long Jump');
      expect(ljChip, findsOneWidget);
      await tester.tap(ljChip);
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('Long Jump'), findsOneWidget);
    });
  });

  group('Spatial3DJavelinAero Tests', () {
    testWidgets('renders 3D wind tunnel aerodynamic implement simulator', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Center(child: Spatial3DJavelinAero(height: 420)),
          ),
        ),
      );

      expect(find.byType(Spatial3DJavelinAero), findsOneWidget);
      expect(find.text('OŠTĚP (800G)'), findsOneWidget);
      expect(find.text('DOLET (PREDIKCE)'), findsOneWidget);
      expect(find.text('VZTLAK (L)'), findsOneWidget);
      expect(find.text('ODPOR (D)'), findsOneWidget);

      // Switch to Discus
      final discusChip = find.text('Disk');
      expect(discusChip, findsOneWidget);
      await tester.tap(discusChip);
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('DISK (2.0KG)'), findsOneWidget);

      // Switch to Shot Put
      final shotPutChip = find.text('Vrh');
      expect(shotPutChip, findsOneWidget);
      await tester.tap(shotPutChip);
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('VRH KOULÍ (7.26KG)'), findsOneWidget);
    });
  });

  group('DecathlonHubScreen 3D Integration Tests', () {
    testWidgets(
      'renders 3D jump kinematics banner and opens 3D trajectory modal',
      (tester) async {
        tester.view.physicalSize = const Size(800, 1400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        await tester.pumpWidget(const MaterialApp(home: DecathlonHubScreen()));

        final banner = find.text('3D KINEMATIKA & BALISTIKA SKOKŮ');
        await tester.ensureVisible(banner);
        expect(banner, findsOneWidget);

        // Tap banner to open 3D trajectory modal
        await tester.tap(banner);
        await tester.pump(const Duration(milliseconds: 250));

        expect(find.byType(Spatial3DJumpTrajectory), findsOneWidget);
      },
    );
  });

  group('Spatial3DHurdleKinematics Tests', () {
    testWidgets(
      'renders 3D hurdle kinematics and responds to discipline & camera switches',
      (tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: Center(child: Spatial3DHurdleKinematics(height: 420)),
            ),
          ),
        );

        expect(find.byType(Spatial3DHurdleKinematics), findsOneWidget);
        expect(find.text('110m Hurdles (Men)'), findsOneWidget);
        expect(find.textContaining('CLEARANCE:'), findsOneWidget);
        expect(find.text('Bar Height: '), findsOneWidget);
        expect(find.text('Takeoff Distance: '), findsOneWidget);

        // Switch to 100mH
        final chip100H = find.text('100mH');
        expect(chip100H, findsOneWidget);
        await tester.tap(chip100H);
        await tester.pump(const Duration(milliseconds: 100));

        expect(find.text('100m Hurdles (Women)'), findsOneWidget);

        // Switch to 400mH (M)
        final chip400HM = find.text('400mH (M)');
        expect(chip400HM, findsOneWidget);
        await tester.tap(chip400HM);
        await tester.pump(const Duration(milliseconds: 100));

        expect(find.text('400m Hurdles (Men)'), findsOneWidget);

        // Toggle Play / Pause button
        final playPauseBtn = find.byIcon(Icons.pause_circle_filled);
        expect(playPauseBtn, findsOneWidget);
        await tester.tap(playPauseBtn);
        await tester.pump(const Duration(milliseconds: 100));
        expect(find.byIcon(Icons.play_circle_filled), findsOneWidget);

        // Adjust phase slider
        final slider = find.byType(Slider);
        expect(slider, findsOneWidget);
        await tester.drag(slider, const Offset(20, 0));
        await tester.pump(const Duration(milliseconds: 100));

        // Switch camera preset
        final sideElevationPreset = find.text('Side Elevation');
        expect(sideElevationPreset, findsOneWidget);
        await tester.tap(sideElevationPreset);
        await tester.pump(const Duration(milliseconds: 100));
      },
    );
  });

  group('Spatial3DRelayExchange Tests', () {
    testWidgets(
      'renders 3D relay exchange and responds to event, technique & camera switches',
      (tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: Center(child: Spatial3DRelayExchange(height: 420)),
            ),
          ),
        );

        expect(find.byType(Spatial3DRelayExchange), findsOneWidget);
        expect(find.text('4x100m Men'), findsWidgets);
        expect(find.textContaining('PASS:'), findsOneWidget);
        expect(find.text('Check Mark: '), findsOneWidget);
        expect(find.text('Transfer Point: '), findsOneWidget);
        expect(find.text('Incoming Speed: '), findsOneWidget);

        // Switch event to 4x100m Women
        final chipWomen = find.text('4x100m Women');
        expect(chipWomen, findsOneWidget);
        await tester.tap(chipWomen);
        await tester.pump(const Duration(milliseconds: 100));

        expect(find.text('4x100m Women'), findsWidgets);

        // Switch technique to Upsweep
        final chipUpsweep = find.text('Upsweep');
        expect(chipUpsweep, findsOneWidget);
        await tester.tap(chipUpsweep);
        await tester.pump(const Duration(milliseconds: 100));

        expect(find.text('Upsweep'), findsWidgets);

        // Toggle Play / Pause button
        final playPauseBtn = find.byIcon(Icons.pause_circle_filled);
        expect(playPauseBtn, findsOneWidget);
        await tester.tap(playPauseBtn);
        await tester.pump(const Duration(milliseconds: 100));
        expect(find.byIcon(Icons.play_circle_filled), findsOneWidget);

        // Adjust phase slider
        final slider = find.byType(Slider);
        expect(slider, findsOneWidget);
        await tester.drag(slider, const Offset(20, 0));
        await tester.pump(const Duration(milliseconds: 100));

        // Switch camera preset
        final sidePreset = find.text('Side Velocity View');
        expect(sidePreset, findsOneWidget);
        await tester.tap(sidePreset);
        await tester.pump(const Duration(milliseconds: 100));
      },
    );
  });

  group('Spatial3DPoleVaultMechanics Tests', () {
    testWidgets(
      'renders 3D pole vault mechanics and responds to controls and camera switches',
      (tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: Center(child: Spatial3DPoleVaultMechanics(height: 420)),
            ),
          ),
        );

        expect(find.byType(Spatial3DPoleVaultMechanics), findsOneWidget);
        expect(find.text('3D BIOMECHANIKA SKOKU O TYČI'), findsOneWidget);
        expect(find.textContaining('Mondo Duplantis'), findsOneWidget);
        expect(find.textContaining('6.26 m'), findsOneWidget);

        // Verify camera preset pills
        expect(find.text('3D Stadion'), findsOneWidget);
        expect(find.text('Boční Kinematika'), findsOneWidget);
        expect(find.text('Pohled ze Šuplíku'), findsOneWidget);
        expect(find.text('Půdorys Laťky'), findsOneWidget);

        // Switch camera to Boční Kinematika
        await tester.tap(find.text('Boční Kinematika'));
        await tester.pump(const Duration(milliseconds: 100));

        // Toggle Play / Pause
        final playPauseBtn = find.byIcon(Icons.pause_circle_filled);
        expect(playPauseBtn, findsOneWidget);
        await tester.tap(playPauseBtn);
        await tester.pump(const Duration(milliseconds: 100));
        expect(find.byIcon(Icons.play_circle_fill), findsOneWidget);

        // Drag scrubber
        final slider = find.byType(Slider);
        expect(slider, findsOneWidget);
        await tester.drag(slider, const Offset(30, 0));
        await tester.pump(const Duration(milliseconds: 100));
      },
    );
  });

  group('Spatial3DDiscusThrowVortex Tests', () {
    testWidgets(
      'renders 3D discus throw vortex and responds to camera and scrubber',
      (tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: Center(child: Spatial3DDiscusThrowVortex(height: 420)),
            ),
          ),
        );

        expect(find.byType(Spatial3DDiscusThrowVortex), findsOneWidget);
        expect(find.text('3D KINEMATIKA HODU DISKEM & VÍR'), findsOneWidget);
        expect(find.textContaining('Mykolas Alekna'), findsOneWidget);
        expect(find.textContaining('74.35 m'), findsOneWidget);

        // Verify camera preset pills
        expect(find.text('3D Klec & Výseč'), findsOneWidget);
        expect(find.text('Detail Kruhu'), findsOneWidget);
        expect(find.text('Boční Let'), findsOneWidget);
        expect(find.text('Půdorys Sektoru'), findsOneWidget);

        // Switch camera to Detail Kruhu
        await tester.tap(find.text('Detail Kruhu'));
        await tester.pump(const Duration(milliseconds: 100));

        // Toggle Play / Pause
        final playPauseBtn = find.byIcon(Icons.pause_circle_filled);
        expect(playPauseBtn, findsOneWidget);
        await tester.tap(playPauseBtn);
        await tester.pump(const Duration(milliseconds: 100));
        expect(find.byIcon(Icons.play_circle_fill), findsOneWidget);

        // Drag scrubber
        final slider = find.byType(Slider);
        expect(slider, findsOneWidget);
        await tester.drag(slider, const Offset(25, 0));
        await tester.pump(const Duration(milliseconds: 100));
      },
    );
  });
}
