import 'package:athletics_app/models/training_session.dart';
import 'package:athletics_app/models/user_profile.dart';
import 'package:athletics_app/models/xp_transaction.dart';
import 'package:athletics_app/services/aws/aws_backup_service.dart';
import 'package:athletics_app/services/security/secure_storage_service.dart';
import 'package:athletics_app/services/training/training_service.dart';
import 'package:athletics_app/services/xp_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _DelayedProfileService extends UserProfileService {
  _DelayedProfileService(this._profile, {this.onGet});

  final UserProfile _profile;
  final void Function()? onGet;
  int applyXpBatchCalls = 0;
  int saveCalls = 0;

  @override
  Future<UserProfile> getProfile() async {
    onGet?.call();
    await Future<void>.delayed(Duration.zero);
    return _profile;
  }

  @override
  Future<void> applyXpBatch({
    List<XpTransaction> transactions = const [],
    Iterable<String> unlockedChallenges = const [],
    int? expectedEpoch,
    int? expectedWipeEpoch,
  }) async {
    applyXpBatchCalls++;
    await super.applyXpBatch(
      transactions: transactions,
      unlockedChallenges: unlockedChallenges,
      expectedEpoch: expectedEpoch,
      expectedWipeEpoch: expectedWipeEpoch,
    );
  }

  @override
  Future<void> saveProfile(
    UserProfile profile, {
    int? expectedEpoch,
    int? expectedWipeEpoch,
  }) async {
    saveCalls++;
    await super.saveProfile(
      profile,
      expectedEpoch: expectedEpoch,
      expectedWipeEpoch: expectedWipeEpoch,
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    UserProfileService.clearCache();
    SecureStorageService.instance.setMockInitialized();
  });

  test(
    'Batch 490 UserProfileService.saveProfile and applyXpBatch abort on stale expectedEpoch',
    () async {
      final service = UserProfileService();
      final staleEpoch = UserProfileService.cacheEpoch;
      final profile = UserProfile(
        name: 'Prior User',
        createdAt: DateTime(2026, 1, 1),
        totalXp: 500,
      );

      UserProfileService.clearCache();
      await service.saveProfile(profile, expectedEpoch: staleEpoch);
      await service.applyXpBatch(
        transactions: [
          XpTransaction(
            id: 'tx_stale',
            amount: 100,
            title: 'Stale XP',
            timestamp: DateTime(2026, 12, 20),
            type: XpTransactionType.workout,
          ),
        ],
        expectedEpoch: staleEpoch,
      );

      expect(SecureStorageService.instance.getString('user_profile'), isNull);
    },
  );

  test(
    'Batch 490 UserProfileService.saveProfile and addXpTransaction abort on concurrent clearCache',
    () async {
      final profileService = _DelayedProfileService(
        UserProfile(
          name: 'Prior User',
          createdAt: DateTime(2026, 1, 1),
          totalXp: 100,
        ),
        onGet: UserProfileService.clearCache,
      );

      await profileService.addXpTransaction(
        XpTransaction(
          id: 'tx_midflight',
          amount: 50,
          title: 'Mid-flight XP',
          timestamp: DateTime(2026, 12, 20),
          type: XpTransactionType.workout,
        ),
      );

      expect(profileService.saveCalls, equals(0));
      expect(SecureStorageService.instance.getString('user_profile'), isNull);
    },
  );

  test(
    'Batch 490 XpService.processNewWorkoutsBatch aborts unlock writes on stale epoch',
    () async {
      final profile = UserProfile(
        name: 'Prior User',
        createdAt: DateTime(2026, 1, 1),
        totalXp: 200,
      );
      final staleProfileEpoch = UserProfileService.cacheEpoch;
      final staleWipeEpoch = AwsBackupService.instance.wipeEpoch;
      final profileService = _DelayedProfileService(profile);
      final xpService = XpService(profileService, TrainingService());
      final session = TrainingSession(
        id: 's_1',
        dateTime: DateTime(2026, 12, 20, 9, 0),
        duration: const Duration(minutes: 45),
        distance: 10.0,
        activityType: ActivityType.running,
        heartRateZone: 3,
        paceZone: 3,
        perceivedExertion: 6,
      );

      UserProfileService.clearCache();
      await xpService.processNewWorkoutsBatch(
        [session],
        allSessionsOverride: [session],
        expectedWipeEpoch: staleWipeEpoch,
        expectedProfileEpoch: staleProfileEpoch,
      );

      expect(profileService.applyXpBatchCalls, equals(0));
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('challenge_unlock_day'), isNull);
      expect(prefs.getInt('challenge_unlock_used'), isNull);
    },
  );

  test(
    'Batch 490 XpService.processNewWorkoutsBatch aborts SharedPreferences writes when profile epoch changes mid-flight',
    () async {
      final profile = UserProfile(
        name: 'Prior User',
        createdAt: DateTime(2026, 1, 1),
        totalXp: 200,
      );
      final profileService = _DelayedProfileService(
        profile,
        onGet: UserProfileService.clearCache,
      );
      final xpService = XpService(profileService, TrainingService());
      final session = TrainingSession(
        id: 's_2',
        dateTime: DateTime(2026, 12, 20, 9, 0),
        duration: const Duration(minutes: 90),
        distance: 21.5,
        activityType: ActivityType.running,
        heartRateZone: 2,
        paceZone: 2,
        perceivedExertion: 5,
      );

      await xpService.processNewWorkoutsBatch(
        [session],
        allSessionsOverride: [session],
      );

      expect(profileService.applyXpBatchCalls, equals(0));
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('challenge_unlock_day'), isNull);
      expect(prefs.getInt('challenge_unlock_used'), isNull);
    },
  );
}
