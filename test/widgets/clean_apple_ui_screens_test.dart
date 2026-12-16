import 'package:athletics_app/models/challenge.dart';
import 'package:athletics_app/models/challenge_hub_models.dart';
import 'package:athletics_app/models/social_engagement_models.dart';
import 'package:athletics_app/models/training_session.dart';
import 'package:athletics_app/screens/nutrition/nutrition_tips_screen.dart';
import 'package:athletics_app/screens/profile/habits_command_screen.dart';
import 'package:athletics_app/screens/profile/help_center_screen.dart';
import 'package:athletics_app/screens/profile/privacy_policy_screen.dart';
import 'package:athletics_app/screens/profile/terms_of_service_screen.dart';
import 'package:athletics_app/screens/social/relay_race_screen.dart';
import 'package:athletics_app/screens/social/team_roster_screen.dart';
import 'package:athletics_app/screens/social_hub_screen.dart';
import 'package:athletics_app/screens/training/workout_comparison_screen.dart';
import 'package:athletics_app/services/habits/habit_service.dart';
import 'package:athletics_app/services/haptic_service.dart';
import 'package:athletics_app/services/security/secure_storage_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const appleGroupedBg = Color(0xFFF2F2F7);

  setUpAll(() async {
    await initializeDateFormatting('en', null);
    await initializeDateFormatting('cs', null);
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    SecureStorageService.instance.setMockInitialized();
    HabitService.clearCache();
    await HapticService.init();
  });

  Widget wrapPhoneViewport(Widget child) {
    return MediaQuery(
      data: const MediaQueryData(size: Size(390, 844)),
      child: MaterialApp(home: child),
    );
  }

  testWidgets('PrivacyPolicyScreen renders Clean Apple HIG UI at 390x844', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(wrapPhoneViewport(const PrivacyPolicyScreen()));
    await tester.pumpAndSettle();

    final scaffold = tester.widget<Scaffold>(find.byType(Scaffold).first);
    expect(scaffold.backgroundColor, appleGroupedBg);
    expect(tester.takeException(), isNull);
  });

  testWidgets('TermsOfServiceScreen renders Clean Apple HIG UI at 390x844', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(wrapPhoneViewport(const TermsOfServiceScreen()));
    await tester.pumpAndSettle();

    final scaffold = tester.widget<Scaffold>(find.byType(Scaffold).first);
    expect(scaffold.backgroundColor, appleGroupedBg);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'HelpCenterScreen renders Clean Apple HIG UI at 390x844 with FAQ and support links',
    (WidgetTester tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(wrapPhoneViewport(const HelpCenterScreen()));
      await tester.pumpAndSettle();

      final scaffold = tester.widget<Scaffold>(find.byType(Scaffold).first);
      expect(scaffold.backgroundColor, appleGroupedBg);
      expect(find.text('Help Center'), findsOneWidget);
      expect(find.text('Report a bug'), findsOneWidget);
      expect(find.text('support@runcyra.com'), findsOneWidget);
      expect(find.text('Frequently Asked Questions (FAQ)'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('NutritionTipsScreen renders Clean Apple HIG UI at 390x844', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(wrapPhoneViewport(const NutritionTipsScreen()));
    await tester.pumpAndSettle();

    final scaffold = tester.widget<Scaffold>(find.byType(Scaffold).first);
    expect(scaffold.backgroundColor, appleGroupedBg);
    expect(tester.takeException(), isNull);
  });

  testWidgets('SocialHubScreen renders Clean Apple HIG UI at 390x844', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    const social = SocialEngagementSnapshot(
      rival: SocialRivalSnapshot(
        displayName: 'Lukáš D.',
        focusEvent: '200m',
        rankLabel: '#2',
        overallGap: 4,
        xpGap: 180,
        tensionLabel: 'Těsný duel',
        summary: 'Rozdíl na dráze je menší než 0.2 s.',
      ),
      club: ClubStandingSnapshot(
        clubName: 'AC RunCyra Praha',
        seasonLabel: 'Sezóna 04',
        position: 3,
        members: 28,
        score: 14820,
        gapToNext: 240,
        summary: 'Stabilní týmový objem na tartanu.',
      ),
      weeklyBattle: WeeklyBattleSnapshot(
        title: 'Týdenní souboj',
        progressLabel: '64 %',
        progress: 0.64,
        targetLabel: '250 km',
        summary: 'Klubový sprintový týden.',
      ),
      sharedMission: SharedMissionSnapshot(
        title: 'Pražská štafeta',
        windowLabel: '7 dní',
        membersJoined: 18,
        progressLabel: '12 / 18',
        summary: 'Společný tréninkový cíl klubu.',
      ),
      communityProof: <CommunityProofItem>[
        CommunityProofItem(
          headline: '18 aktivních běžců',
          detail: 'Dnes odběhalo intervalový blok.',
          badge: 'KLUB',
        ),
      ],
      creatorExport: CreatorExportSnapshot(
        headline: 'Týdenní souhrn',
        primaryMetric: '42.4 km',
        secondaryMetric: '4:05 /km',
        shareFormat: '9:16',
        summary: 'Připraveno ke sdílení.',
      ),
      clubRoster: <ClubMemberPulse>[],
      teamChallenges: <TeamChallengePulse>[
        TeamChallengePulse(
          title: 'Klubová stovka',
          progress: 0.72,
          progressLabel: '72 / 100 km',
          rewardLabel: '+150 XP',
          summary: 'Zbývá 28 km do konce týdne.',
        ),
      ],
      communityFeed: <CommunityFeedEntry>[
        CommunityFeedEntry(
          headline: 'Nový klubový rekord na 400m',
          detail: 'Čas 48.12 s na dráze Juliska.',
          contextLabel: 'PR',
          highlighted: true,
        ),
      ],
    );

    const challenges = ChallengeHubSnapshot(
      totalUnlocked: 6,
      totalChallenges: 12,
      momentumScore: 88,
      momentumLabel: 'Silné tempo',
      unlockedDensity: 0.5,
      activeMissions: <ChallengeHubMission>[],
      lanes: <ChallengeHubLane>[],
      pinnedChallenges: <Challenge>[],
      nearUnlocks: <Challenge>[],
      forgeCards: <ChallengeForgeCard>[
        ChallengeForgeCard(
          id: 'forge-1',
          title: '5 dní rychlosti',
          focusArea: 'training_days',
          summary: 'Krátké sprinty a mobilita.',
          windowLabel: '7 dní',
          consistencyRule: 'Min. 20 min denně',
          current: 4,
          target: 5,
          progress: 0.8,
          participants: 14,
          momentumLabel: 'Aktivní',
          accent: Color(0xFF007AFF),
          icon: Icons.directions_run_rounded,
        ),
      ],
      squadBattles: <SquadBattleCard>[
        SquadBattleCard(
          id: 'battle-1',
          title: 'Praha vs Brno',
          focusArea: 'distance',
          leftName: 'Praha',
          leftScore: 420,
          rightName: 'Brno',
          rightScore: 395,
          leadLabel: '+25 b.',
          summary: 'Týmový souboj týdne.',
          progress: 0.58,
          accent: Color(0xFFFF5E3A),
        ),
      ],
    );

    await tester.pumpWidget(
      wrapPhoneViewport(
        SocialHubScreen(
          social: social,
          challenges: challenges,
          onOpenChallengeForge: () {},
          onOpenGame: () {},
          onOpenAthletics: () {},
          onOpenShareCards: () {},
          onForgeMission: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    final scaffold = tester.widget<Scaffold>(find.byType(Scaffold).first);
    expect(scaffold.backgroundColor, appleGroupedBg);
    expect(tester.takeException(), isNull);
  });

  testWidgets('HabitsCommandScreen renders cleanly on Clean Apple UI canvas', (
    tester,
  ) async {
    await tester.pumpWidget(wrapPhoneViewport(const HabitsCommandScreen()));
    await tester.pumpAndSettle();

    final scaffold = tester.widget<Scaffold>(find.byType(Scaffold).first);
    expect(scaffold.backgroundColor, appleGroupedBg);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'WorkoutComparisonScreen renders cleanly on Clean Apple UI canvas',
    (tester) async {
      final sessionA = TrainingSession(
        id: 'session-a',
        dateTime: DateTime(2026, 4, 10, 8, 30),
        distance: 10.4,
        duration: const Duration(minutes: 48, seconds: 20),
        heartRateZone: 3,
        paceZone: 3,
        perceivedExertion: 6,
        averageHeartRate: 154,
        averagePace: 4.65,
      );
      final sessionB = TrainingSession(
        id: 'session-b',
        dateTime: DateTime(2026, 4, 3, 7, 45),
        distance: 9.8,
        duration: const Duration(minutes: 47, seconds: 10),
        heartRateZone: 3,
        paceZone: 2,
        perceivedExertion: 5,
        averageHeartRate: 149,
        averagePace: 4.81,
      );

      await tester.pumpWidget(
        wrapPhoneViewport(
          WorkoutComparisonScreen(
            sessionA: sessionA,
            initialSessionB: sessionB,
            candidates: [sessionA, sessionB],
          ),
        ),
      );
      await tester.pumpAndSettle();

      final scaffold = tester.widget<Scaffold>(find.byType(Scaffold).first);
      expect(scaffold.backgroundColor, appleGroupedBg);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('TeamRosterScreen renders cleanly on Clean Apple UI canvas', (
    tester,
  ) async {
    final members = [
      RosterMember(
        id: 'm1',
        name: 'Pavel Novosad',
        avatar: '🏃',
        level: 14,
        role: 'Captain',
        isRunningLive: false,
        currentHeartRate: 0,
        lastActivityTitle: 'Tempo 10K · Stromovka',
        kudosReceived: 12,
      ),
    ];
    final messages = [
      ChatMessage(
        senderName: 'Pavel Novosad',
        senderRole: 'Captain',
        senderAvatar: '🏃',
        messageText: 'Dnes večer dráha v 18:00.',
        timestamp: DateTime(2026, 4, 10, 14, 0),
      ),
    ];

    await tester.pumpWidget(
      wrapPhoneViewport(
        TeamRosterScreen(initialMembers: members, initialMessages: messages),
      ),
    );
    await tester.pumpAndSettle();

    final scaffold = tester.widget<Scaffold>(find.byType(Scaffold).first);
    expect(scaffold.backgroundColor, appleGroupedBg);
    expect(tester.takeException(), isNull);
  });

  testWidgets('RelayRaceScreen renders cleanly on Clean Apple UI canvas', (
    tester,
  ) async {
    await tester.pumpWidget(wrapPhoneViewport(const RelayRaceScreen()));
    await tester.pump(const Duration(milliseconds: 200));

    final scaffold = tester.widget<Scaffold>(find.byType(Scaffold).first);
    expect(scaffold.backgroundColor, appleGroupedBg);
    expect(tester.takeException(), isNull);
  });
}
