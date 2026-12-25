import 'package:athletics_app/services/security/app_security_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Map<String, String> storage;
  final security = AppSecurityService.instance;

  setUp(() {
    storage = <String, String>{};
    security.secureReadOverride = (key) async => storage[key];
    security.secureWriteOverride = (key, value) async => storage[key] = value;
    security.secureDeleteOverride = (key) async => storage.remove(key);
    security.resetStateForTesting();
  });

  tearDown(() {
    security.secureReadOverride = null;
    security.secureWriteOverride = null;
    security.secureDeleteOverride = null;
    security.resetStateForTesting();
  });

  test(
    'fresh persisted session does not require unlock on cold start',
    () async {
      final recent = DateTime.now().subtract(const Duration(minutes: 5));
      storage['security_last_activity'] = recent.toIso8601String();

      expect(await security.isSessionExpired(), isFalse);
      expect(await security.requiresSessionUnlock(), isFalse);
      expect(security.isLockedOut, isFalse);
    },
  );

  test('expired persisted session requires unlock on cold start', () async {
    final stale = DateTime.now().subtract(const Duration(minutes: 31));
    storage['security_last_activity'] = stale.toIso8601String();

    expect(await security.isSessionExpired(), isTrue);
    expect(await security.requiresSessionUnlock(), isTrue);
  });

  test(
    'active persisted biometric lockout enforces lock on cold start even with fresh session',
    () async {
      final recent = DateTime.now().subtract(const Duration(minutes: 2));
      final futureLockout = DateTime.now()
          .add(const Duration(minutes: 2))
          .millisecondsSinceEpoch;
      storage['security_last_activity'] = recent.toIso8601String();
      storage['__security_failed_auth_attempts__'] = '5';
      storage['__security_lockout_until_ms__'] = '$futureLockout';

      // Cold start: in-memory state is cleared before checking storage.
      security.resetStateForTesting();
      expect(security.isLockedOut, isFalse);

      expect(await security.requiresSessionUnlock(), isTrue);
      expect(security.isLockedOut, isTrue);
      expect(security.failedAuthAttempts, 5);
    },
  );

  test('expired persisted biometric lockout clears cleanly on load', () async {
    final pastLockout = DateTime.now()
        .subtract(const Duration(minutes: 1))
        .millisecondsSinceEpoch;
    storage['__security_failed_auth_attempts__'] = '6';
    storage['__security_lockout_until_ms__'] = '$pastLockout';

    expect(await security.loadLockoutState(), isTrue);
    expect(security.isLockedOut, isFalse);
    expect(security.failedAuthAttempts, 0);
    expect(storage.containsKey('__security_failed_auth_attempts__'), isFalse);
    expect(storage.containsKey('__security_lockout_until_ms__'), isFalse);
  });
}
