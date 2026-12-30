import 'package:flutter_test/flutter_test.dart';

import 'package:athletics_app/models/game_mode_athlete.dart';
import 'package:athletics_app/models/user_profile.dart';

void main() {
  group('Batch 830 isPro mirror removal (2cd508eb)', () {
    test(
      'GameModeAthlete ignores legacy isPro on fromJson and omits it on toJson',
      () {
        final legacy = GameModeAthlete.defaultFor('Runner').toJson()
          ..['isPro'] = true;
        final parsed = GameModeAthlete.fromJson(legacy);
        final encoded = parsed.toJson();

        expect(encoded.containsKey('isPro'), isFalse);
        expect(
          parsed.dailyMeetLimitReachedFor(
            parsed.focusEvent,
            tier: SubscriptionTier.pro,
          ),
          isFalse,
        );
        expect(
          parsed.dailyMeetLimitReachedFor(
            parsed.focusEvent,
            tier: SubscriptionTier.elite,
          ),
          isFalse,
        );
      },
    );

    test(
      'UserProfile.toJson omits isPro while fromJson migrates legacy isPro: true',
      () {
        final profile = UserProfile(
          name: 'Runner',
          createdAt: DateTime.utc(2026, 1, 1),
          tier: SubscriptionTier.free,
        );
        final json = profile.toJson();
        expect(json.containsKey('isPro'), isFalse);
        expect(json['tier'], SubscriptionTier.free.index);

        final legacy = Map<String, dynamic>.from(json)
          ..remove('tier')
          ..['isPro'] = true;
        final migrated = UserProfile.fromJson(legacy);
        expect(migrated.tier, SubscriptionTier.pro);
        expect(migrated.isPro, isTrue);

        final explicitFree = Map<String, dynamic>.from(json)
          ..['tier'] = SubscriptionTier.free.index
          ..['isPro'] = true;
        expect(UserProfile.fromJson(explicitFree).tier, SubscriptionTier.free);
      },
    );
  });
}
