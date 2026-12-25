import 'package:athletics_app/models/gamification/weekly_league_models.dart';
import 'package:athletics_app/models/pending_sync_transaction.dart';
import 'package:athletics_app/models/user_profile.dart';
import 'package:athletics_app/models/xp_transaction.dart';
import 'package:athletics_app/services/game_mode/unity_sync_queue_service.dart';
import 'package:athletics_app/services/gamification/streak_wager_service.dart';
import 'package:athletics_app/services/gamification/weekly_league_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _TestProfileService extends UserProfileService {
  _TestProfileService(this._profile);

  UserProfile _profile;

  @override
  Future<UserProfile> getProfile() async => _profile;

  @override
  Future<void> addXpTransaction(
    XpTransaction transaction, {
    int? expectedEpoch,
    int? expectedWipeEpoch,
  }) async {
    _profile = _profile.copyWith(
      totalXp: _profile.totalXp + transaction.amount,
      xpHistory: <XpTransaction>[..._profile.xpHistory, transaction],
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    UnitySyncQueueService.instance.clearCache();
    StreakWagerService.instance.clearCache();
    WeeklyLeagueService.instance.clearCache();
  });

  test(
    'Batch 487 UnitySyncQueueService.addTransaction aborts write on concurrent clearCache',
    () async {
      final tx = PendingSyncTransaction(
        id: 'tx_1',
        workoutId: 'w_1',
        calories: 500,
        distance: 10.0,
        timestamp: DateTime(2026, 12, 20, 8, 0),
        isProcessed: false,
        hmacSignature: 'sig_1',
      );
      final future = UnitySyncQueueService.instance.addTransaction(tx);
      UnitySyncQueueService.instance.clearCache();
      await future;

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getStringList('unity_pending_sync_queue'), isNull);
    },
  );

  test(
    'Batch 487 StreakWagerService.placeWager aborts persistence on concurrent clearCache',
    () async {
      final profileService = _TestProfileService(
        UserProfile(
          name: 'Runner',
          createdAt: DateTime(2026, 1, 1),
          totalXp: 300,
        ),
      );
      final future = StreakWagerService.instance.placeWager(
        amount: 100,
        targetWorkouts: 2,
        profileService: profileService,
      );
      StreakWagerService.instance.clearCache();
      final ok = await future;

      expect(ok, isFalse);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('streak_wager_active_v2'), isNull);
      expect((await profileService.getProfile()).totalXp, equals(300));
    },
  );

  test(
    'Batch 487 WeeklyLeagueService.setCurrentTier aborts write on concurrent clearCache',
    () async {
      final future = WeeklyLeagueService.instance.setCurrentTier(
        LeagueTier.diamond,
      );
      WeeklyLeagueService.instance.clearCache();
      await future;

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getInt('weekly_league_user_tier_v2'), isNull);
    },
  );
}
