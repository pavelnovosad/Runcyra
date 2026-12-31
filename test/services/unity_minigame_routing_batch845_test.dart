import 'package:athletics_app/localization/app_locale_controller.dart';
import 'package:athletics_app/models/challenge_hub_models.dart';
import 'package:athletics_app/models/game_mode_athlete.dart';
import 'package:athletics_app/models/social_engagement_models.dart';
import 'package:athletics_app/screens/social/combined_events_screen.dart';
import 'package:athletics_app/screens/social/relay_race_screen.dart';
import 'package:athletics_app/widgets/common/unity_unavailable_fallback_view.dart';
import 'package:athletics_app/screens/social_hub_screen.dart';
import 'package:athletics_app/services/game_mode/unity_bridge.dart';
import 'package:athletics_app/services/game_mode/unity_runtime_availability_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeUnityController extends Fake implements UnityWidgetController {
  @override
  Future<void>? postMessage(
    String gameObject,
    dynamic methodName,
    dynamic message,
  ) => null;

  @override
  Future<void>? pause() => null;
}

SocialEngagementSnapshot _sampleSocial() => const SocialEngagementSnapshot(
  rival: SocialRivalSnapshot(
    displayName: 'Lukáš',
    focusEvent: '200m',
    rankLabel: '#2',
    overallGap: 4,
    xpGap: 100,
    tensionLabel: 'Close',
    summary: 'Gap < 0.2s',
  ),
  club: ClubStandingSnapshot(
    clubName: 'AC Test',
    seasonLabel: 'S1',
    position: 1,
    members: 10,
    score: 1000,
    gapToNext: 0,
    summary: 'Active',
  ),
  weeklyBattle: WeeklyBattleSnapshot(
    title: 'Weekly Battle',
    progressLabel: '50%',
    progress: 0.5,
    targetLabel: '100 km',
    summary: 'Running week',
  ),
  sharedMission: SharedMissionSnapshot(
    title: 'Mission',
    windowLabel: '7d',
    membersJoined: 5,
    progressLabel: '5 / 10',
    summary: 'Keep moving',
  ),
  communityProof: [],
  creatorExport: CreatorExportSnapshot(
    headline: 'Summary',
    primaryMetric: '20 km',
    secondaryMetric: '5:00 /km',
    shareFormat: '9:16',
    summary: 'Ready',
  ),
  clubRoster: [],
  teamChallenges: [],
  communityFeed: [],
);

ChallengeHubSnapshot _sampleChallenges() => const ChallengeHubSnapshot(
  totalUnlocked: 1,
  totalChallenges: 5,
  momentumScore: 50,
  momentumLabel: 'Steady',
  unlockedDensity: 0.2,
  activeMissions: [],
  lanes: [],
  pinnedChallenges: [],
  nearUnlocks: [],
  forgeCards: [],
  squadBattles: [],
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({'app_locale_code': 'en'});
    await AppLocaleController.instance.load();
    UnityRuntimeAvailabilityService.instance.resetForTesting();
    UnityBridge.instance.setController(null);
  });

  tearDown(() {
    UnityRuntimeAvailabilityService.instance.resetForTesting();
    UnityBridge.instance.setController(null);
  });

  test(
    'UnityRuntimeAvailabilityService returns false when 3D background disabled',
    () async {
      SharedPreferences.setMockInitialValues({'enable_3d_background': false});
      final available = await UnityRuntimeAvailabilityService.instance
          .isAvailable(forceRefresh: true);
      expect(available, isFalse);
    },
  );

  test('UnityRuntimeAvailabilityService respects testing override', () async {
    UnityRuntimeAvailabilityService.instance.availabilityOverrideForTesting =
        () async => true;
    expect(
      await UnityRuntimeAvailabilityService.instance.isAvailable(
        forceRefresh: true,
      ),
      isTrue,
    );

    UnityRuntimeAvailabilityService.instance.availabilityOverrideForTesting =
        () async => false;
    expect(
      await UnityRuntimeAvailabilityService.instance.isAvailable(
        forceRefresh: true,
      ),
      isFalse,
    );
  });

  testWidgets(
    'SocialHubScreen gates minigames when Unity runtime unavailable',
    (tester) async {
      UnityRuntimeAvailabilityService.instance.availabilityOverrideForTesting =
          () async => false;

      await tester.pumpWidget(
        MaterialApp(
          home: SocialHubScreen(
            social: _sampleSocial(),
            challenges: _sampleChallenges(),
            onOpenChallengeForge: () {},
            onOpenGame: () {},
            onOpenAthletics: () {},
            onOpenShareCards: () {},
            onForgeMission: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Requires 3D Arena (iOS)'), findsAtLeastNWidgets(2));
      final relayBtn = tester.widget<ElevatedButton>(
        find.widgetWithText(ElevatedButton, 'SPUSTIT ŠTAFETU'),
      );
      expect(relayBtn.onPressed, isNull);
      final combinedBtn = tester.widget<ElevatedButton>(
        find.widgetWithText(ElevatedButton, 'SPUSTIT VÍCEBOJ'),
      );
      expect(combinedBtn.onPressed, isNull);
    },
  );

  testWidgets(
    'RelayRaceScreen recovers from missing controller without hanging',
    (tester) async {
      await tester.pumpWidget(const MaterialApp(home: RelayRaceScreen()));
      await tester.pump();

      await tester.tap(find.text('Start Relay Race'));
      await tester.pump();

      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.text('3D Arena unavailable'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
      expect(find.text('Back'), findsOneWidget);
    },
  );

  testWidgets('RelayRaceScreen recovers after 5s bridge timeout', (
    tester,
  ) async {
    UnityBridge.instance.setController(_FakeUnityController());
    await tester.pumpWidget(const MaterialApp(home: RelayRaceScreen()));
    await tester.pump();

    await tester.tap(find.text('Start Relay Race'));
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    await tester.pump(const Duration(seconds: 5));
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(
      find.text('3D Arena did not respond in time. Please retry or go back.'),
      findsOneWidget,
    );
  });

  testWidgets(
    'CombinedEventsScreen recovers from missing controller and 5s timeout',
    (tester) async {
      final athlete = GameModeAthlete.defaultFor('Runner');
      await tester.pumpWidget(
        MaterialApp(home: CombinedEventsScreen(athlete: athlete)),
      );
      await tester.pump();

      await tester.tap(find.text('Start Combined Event'));
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.text('3D Arena unavailable'), findsOneWidget);

      UnityBridge.instance.setController(_FakeUnityController());
      await tester.tap(find.text('Retry'));
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      await tester.pump(const Duration(seconds: 5));
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(
        find.text('3D Arena did not respond in time. Please retry or go back.'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'UnityUnavailableFallbackView exposes heading, liveRegion, and reflows at 200% scale',
    (tester) async {
      final handle = tester.ensureSemantics();
      var retried = 0;
      var backed = 0;
      for (final size in const [Size(320, 568), Size(568, 320)]) {
        await tester.pumpWidget(
          MaterialApp(
            home: MediaQuery(
              data: MediaQueryData(
                size: size,
                textScaler: const TextScaler.linear(2.0),
              ),
              child: Scaffold(
                body: UnityUnavailableFallbackView(
                  headingLevel: 1,
                  message:
                      '3D Arena connection unavailable. Please retry or go back.',
                  onBack: () => backed++,
                  onRetry: () => retried++,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        final heading = tester.getSemantics(find.text('3D Arena unavailable'));
        expect(heading.headingLevel, 1);
        final liveRegion = find.byWidgetPredicate(
          (w) => w is Semantics && w.properties.liveRegion == true,
        );
        expect(liveRegion, findsOneWidget);
        await tester.ensureVisible(find.text('Retry'));
        await tester.tap(find.text('Retry'));
        await tester.ensureVisible(find.text('Back'));
        await tester.tap(find.text('Back'));
      }
      expect(retried, 2);
      expect(backed, 2);
      handle.dispose();
    },
  );
}
