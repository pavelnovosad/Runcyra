import 'package:athletics_app/models/user_profile.dart';
import 'package:athletics_app/services/aws/aws_backup_service.dart';
import 'package:athletics_app/services/gamification/streak_wager_service.dart';
import 'package:athletics_app/services/gamification/weekly_league_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    StreakWagerService.instance.clearCache();
    WeeklyLeagueService.instance.clearCache();
  });

  group('Batch 199 Cyra Arena caching (525dc571)', () {
    test(
      'StreakWagerService validates cache against raw SharedPreferences resets',
      () async {
        final service = StreakWagerService.instance;
        final profileService = UserProfileService();
        await profileService.saveProfile(
          UserProfile(
            name: 'Tester',
            createdAt: DateTime(2026, 1, 1),
            totalXp: 500,
          ),
        );

        final placed = await service.placeWager(
          amount: 100,
          targetWorkouts: 3,
          profileService: profileService,
        );
        expect(placed, isTrue);
        expect(await service.getActiveWager(), isNotNull);

        // Reset backing store without invoking clearCache()
        SharedPreferences.setMockInitialValues(<String, Object>{});
        expect(await service.getActiveWager(), isNull);
      },
    );

    test(
      'AwsBackupService.clearLocalData clears wager and league caches',
      () async {
        final profileService = UserProfileService();
        await profileService.saveProfile(
          UserProfile(
            name: 'Tester',
            createdAt: DateTime(2026, 1, 1),
            totalXp: 500,
          ),
        );
        await StreakWagerService.instance.placeWager(
          amount: 50,
          targetWorkouts: 2,
          profileService: profileService,
        );
        await AwsBackupService.instance.clearLocalData();
        expect(await StreakWagerService.instance.getActiveWager(), isNull);
      },
    );
  });
}
