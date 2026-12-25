import 'dart:convert';

import 'package:athletics_app/models/game_leaderboard.dart';
import 'package:athletics_app/models/social/athlete_connection_models.dart';
import 'package:athletics_app/services/community/team_challenge_service.dart';
import 'package:athletics_app/services/game_leaderboard_service.dart';
import 'package:athletics_app/services/social/athlete_connection_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    GameLeaderboardService.clearCache();
    TeamChallengeService.instance.clearCache();
    AthleteConnectionService.instance.resetForTesting(withTestData: false);
  });

  test(
    'Batch 491 GameLeaderboardService.cacheSnapshot aborts write on concurrent clearCache',
    () async {
      final service = GameLeaderboardService();
      const entry = GameLeaderboardEntry(
        userId: 'u_1',
        rank: 1,
        displayName: 'Runner',
        level: 5,
        xp: 500,
        regionLabel: 'PRO',
        focusEvent: '10km',
        overall: 80,
        bestByEvent: <String, double>{},
        trend: 0,
        isCurrentUser: true,
        ageGroup: '30-39',
        regionCode: 'CZ',
        performanceTier: 'Elite',
      );
      final snapshot = GameLeaderboardSnapshot(
        hasRemoteData: true,
        isCached: false,
        status: 'synced',
        seasonLabel: 'S1',
        message: 'ok',
        lastUpdated: DateTime(2026, 12, 20),
        windowRadius: 100,
        currentUser: entry,
        top200: const [entry],
        aroundUser: const [entry],
      );

      final future = service.cacheSnapshot(snapshot);
      GameLeaderboardService.clearCache();
      await future;

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('game_mode_leaderboard_cache_v2'), isNull);
    },
  );

  test(
    'Batch 491 TeamChallengeService.fetchActiveChallenges aborts repopulating cache on concurrent clearCache',
    () async {
      final emitted = <int>[];
      final sub = TeamChallengeService.instance.challengeStream.listen(
        (list) => emitted.add(list.length),
      );
      addTearDown(sub.cancel);

      SharedPreferences.setMockInitialValues(<String, Object>{
        'team_challenges_cache': jsonEncode([
          {
            'id': 'c_1',
            'club_id': 'club_1',
            'title': 'Prior User Challenge',
            'description': 'Prior',
            'target_value': 100.0,
            'current_value': 50.0,
            'metric': 'distance_km',
            'starts_at': DateTime(2026, 12, 1).toIso8601String(),
            'ends_at': DateTime(2026, 12, 31).toIso8601String(),
            'created_by': 'u_1',
            'created_at': DateTime(2026, 12, 1).toIso8601String(),
            'contributions': <dynamic>[],
          },
        ]),
      });

      final future = TeamChallengeService.instance.fetchActiveChallenges(
        'club_1',
      );
      TeamChallengeService.instance.clearCache();
      final result = await future;

      expect(result, isEmpty);
      expect(TeamChallengeService.instance.challenges, isEmpty);
    },
  );

  test(
    'Batch 491 AthleteConnectionService.init and followAthlete abort on concurrent clearCache',
    () async {
      const prior = AthleteProfileSummary(
        userId: 'u_prior',
        name: 'Prior Connection',
        handle: '@prior',
        connectionId: 'conn_prior',
        connectionStatus: AthleteConnectionStatus.accepted,
        isFollower: true,
      );
      SharedPreferences.setMockInitialValues(<String, Object>{
        'runcyra_cached_connections_v2': <String>[jsonEncode(prior.toJson())],
      });

      final initFuture = AthleteConnectionService.instance.init('me');
      AthleteConnectionService.instance.clearCache();
      await initFuture;

      expect(AthleteConnectionService.instance.getFollowing('me'), isEmpty);
      expect(AthleteConnectionService.instance.getFollowers('me'), isEmpty);

      final followFuture = AthleteConnectionService.instance.followAthlete(
        'me',
        'u_target',
      );
      AthleteConnectionService.instance.clearCache();
      await followFuture;

      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getStringList('runcyra_cached_connections_v2');
      expect(
        saved == null || !saved.any((s) => s.contains('u_target')),
        isTrue,
      );
    },
  );
}
