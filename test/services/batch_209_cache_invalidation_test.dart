import 'package:athletics_app/models/user_profile.dart';
import 'package:athletics_app/services/app_refresh_service.dart';
import 'package:athletics_app/services/command_deck_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    CommandDeckService.clearCache();
  });

  test(
    'AppRefreshService.bump invalidates CommandDeckService cached snapshot',
    () async {
      final profile = UserProfile(
        name: 'Tester',
        createdAt: DateTime(2026, 1, 1),
      );
      final service = CommandDeckService();
      final first = await service.build(profile: profile);
      final cached = await service.build(profile: profile);
      expect(identical(first, cached), isTrue);

      final beforeRev = AppRefreshService.instance.revision.value;
      AppRefreshService.instance.bump();
      expect(AppRefreshService.instance.revision.value, beforeRev + 1);

      final afterBump = await service.build(profile: profile);
      expect(identical(first, afterBump), isFalse);
    },
  );
}
