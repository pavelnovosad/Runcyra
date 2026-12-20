import 'package:athletics_app/services/aws/aws_backup_service.dart';
import 'package:athletics_app/services/game_mode/shop_preferences.dart';
import 'package:athletics_app/services/security/secure_storage_service.dart';
import 'package:athletics_app/services/streak_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    SecureStorageService.instance.setMockInitialized();
    StreakService.clearCache();
    ShopPreferences.clearCache();
  });

  group('Batch 188 StreakService & ShopPreferences caching', () {
    test(
      'StreakService caches counts and clears on AwsBackupService.clearLocalData',
      () async {
        final service = StreakService();
        expect(await service.getCurrentStreak(), 0);
        await service.incrementStreak();
        expect(await service.getCurrentStreak(), 1);
        expect(await service.getLongestStreak(), 1);

        await AwsBackupService.instance.clearLocalData();
        expect(await service.getCurrentStreak(), 0);
        expect(await service.getLongestStreak(), 0);
      },
    );

    test(
      'ShopPreferences caches all fields and clears on AwsBackupService.clearLocalData',
      () async {
        await ShopPreferences.saveEquippedIds({'shoe_1', 'watch_1'});
        await ShopPreferences.saveWishlist({'shoe_2'});
        await ShopPreferences.saveSection(2);
        await ShopPreferences.saveSort('price_asc');
        await ShopPreferences.saveFocus('marathon');
        await ShopPreferences.savePresets([
          const LoadoutPreset(name: 'Race Day', itemIds: {'shoe_1'}),
        ]);

        expect(await ShopPreferences.loadEquippedIds(), {'shoe_1', 'watch_1'});
        expect(await ShopPreferences.loadWishlist(), {'shoe_2'});
        expect(await ShopPreferences.loadSection(), 2);
        expect(await ShopPreferences.loadSort(), 'price_asc');
        expect(await ShopPreferences.loadFocus(), 'marathon');
        expect((await ShopPreferences.loadPresets()).single.name, 'Race Day');

        await AwsBackupService.instance.clearLocalData();
        expect(await ShopPreferences.loadEquippedIds(), isEmpty);
        expect(await ShopPreferences.loadWishlist(), isEmpty);
        expect(await ShopPreferences.loadSection(), 0);
        expect(await ShopPreferences.loadSort(), isNull);
        expect(await ShopPreferences.loadFocus(), isNull);
        expect(await ShopPreferences.loadPresets(), isEmpty);
      },
    );
  });
}
