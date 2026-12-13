import 'package:athletics_app/models/athlete_identity_profile.dart';
import 'package:athletics_app/models/challenge_hub_models.dart';
import 'package:athletics_app/models/game_leaderboard.dart';
import 'package:athletics_app/models/game_mode_athlete.dart';
import 'package:athletics_app/models/training_session.dart';
import 'package:athletics_app/models/user_profile.dart';
import 'package:athletics_app/services/social/social_engagement_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('builds rival, club season and creator export signals', () {
    final service = SocialEngagementService();
    final profile = UserProfile(name: 'Pavel', createdAt: DateTime(2024, 1, 1));
    final athlete = GameModeAthlete.defaultFor(
      'Pavel',
    ).copyWith(focusEvent: '100m', prestige: 120, fans: 44, podiums: 1);
    final leaderboard = GameLeaderboardSnapshot(
      hasRemoteData: true,
      isCached: false,
      status: 'live',
      seasonLabel: 'Season 2026.5',
      message: '',
      lastUpdated: DateTime.now(),
      windowRadius: 20,
      currentUser: const GameLeaderboardEntry(
        userId: 'self',
        rank: 14,
        displayName: 'Pavel',
        level: 8,
        xp: 820,
        regionLabel: 'Local profile',
        focusEvent: '100m',
        overall: 71,
        bestByEvent: <String, double>{'100m': 11.12},
        trend: 0,
        isCurrentUser: true,
      ),
      top200: const <GameLeaderboardEntry>[
        GameLeaderboardEntry(
          userId: 'rival',
          rank: 12,
          displayName: 'Nova Blaze',
          level: 9,
          xp: 940,
          regionLabel: 'Berlin',
          focusEvent: '100m',
          overall: 75,
          bestByEvent: <String, double>{'100m': 10.98},
          trend: 2,
          isCurrentUser: false,
        ),
      ],
      aroundUser: const <GameLeaderboardEntry>[],
    );
    final snapshot = service.build(
      identity: AthleteIdentityProfile.defaults(
        athleteName: 'Pavel',
      ).copyWith(primaryGoal: 'Prepare for racing', socialMode: 'Team battle'),
      profile: profile,
      athlete: athlete,
      leaderboard: leaderboard,
      sessions: <TrainingSession>[
        TrainingSession(
          id: 'race',
          dateTime: DateTime.now(),
          distance: 16.4,
          duration: const Duration(hours: 1, minutes: 14),
          heartRateZone: 3,
          paceZone: 3,
          perceivedExertion: 7,
        ),
      ],
      challenges: const ChallengeHubSnapshot(
        totalUnlocked: 6,
        totalChallenges: 16,
        momentumScore: 74,
        momentumLabel: 'Hot',
        unlockedDensity: 0.4,
        activeMissions: <ChallengeHubMission>[],
        lanes: <ChallengeHubLane>[],
        pinnedChallenges: <Challenge>[],
        nearUnlocks: <Challenge>[],
        forgeCards: <ChallengeForgeCard>[],
        squadBattles: <SquadBattleCard>[],
      ),
      streakDays: 9,
    );

    expect(snapshot.rival, isNotNull);
    expect(snapshot.rival!.displayName, 'Nova Blaze');
    expect(snapshot.club.clubName, contains('Club'));
    expect(snapshot.weeklyBattle.progress, greaterThan(0));
    expect(snapshot.creatorExport.shareFormat, isNotEmpty);
    expect(snapshot.communityProof, isNotEmpty);
    expect(snapshot.clubRoster, isNotEmpty);
    expect(snapshot.clubRoster.first.isUser, isTrue);
    expect(snapshot.teamChallenges, hasLength(3));
    expect(snapshot.communityFeed, isNotEmpty);
  });
}
