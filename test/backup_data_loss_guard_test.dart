import 'package:athletics_app/services/security/secure_storage_service.dart';
import 'package:flutter_test/flutter_test.dart';

/// A cloud backup REPLACES the remote record rather than merging into it, so
/// anything that makes local state look empty is a data-loss path, not a
/// no-op. Two ways that used to happen silently:
///
///  1. the encrypted Hive box fails to open (keychain unreadable on a cold
///     boot, key lost in a device-to-device restore, corrupt box) — every
///     secure key then reads back empty and the upload erased the diary,
///     the coach plans and the personal records;
///  2. the read of the existing cloud record fails and is indistinguishable
///     from "no backup exists", so a fresh install uploads over a good one.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('secure storage health', () {
    test('reports unhealthy when the encrypted box is not open', () {
      // setMockInitialized is exactly the broken-box shape: initialised, but
      // with no box behind it.
      SecureStorageService.instance.setMockInitialized();

      expect(SecureStorageService.instance.isHealthy, isFalse);
    });

    test('an unhealthy store still reads without throwing', () {
      SecureStorageService.instance.setMockInitialized();

      // Callers must be able to degrade gracefully on screen; what they must
      // not do is treat this emptiness as the athlete's real data.
      expect(
        () => SecureStorageService.instance.get('nutrition_meals'),
        returnsNormally,
      );
      expect(SecureStorageService.instance.get('nutrition_meals'), isNull);
    });

    test('the secure key set still covers the athlete record', () {
      // If a key ever leaves this set it stops being protected by the health
      // check above, so the list itself is part of the guarantee.
      final keys = SecureStorageService.instance.secureKeys;

      expect(keys, contains('nutrition_meals'));
      expect(keys, contains('glucose_readings_v1'));
      expect(keys, contains('hydration_entries'));
      expect(keys, contains('weekly_plans'));
    });

    test('isSecureKey and secureKeys agree', () {
      for (final key in SecureStorageService.instance.secureKeys) {
        expect(
          SecureStorageService.instance.isSecureKey(key),
          isTrue,
          reason: '$key is in secureKeys but not recognised as secure',
        );
      }
    });
  });
}
