import 'package:athletics_app/services/security/app_security_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final store = <String, String>{};
    final security = AppSecurityService.instance;
    security.secureReadOverride = (key) async => store[key];
    security.secureWriteOverride = (key, value) async => store[key] = value;
    security.secureDeleteOverride = (key) async => store.remove(key);
    await security.setSessionTimeoutMinutes(
      AppSecurityService.defaultSessionTimeoutMinutes,
    );
  });

  tearDown(() {
    final security = AppSecurityService.instance;
    security.secureReadOverride = null;
    security.secureWriteOverride = null;
    security.secureDeleteOverride = null;
    security.sessionTimeoutMinutesNotifier.value =
        AppSecurityService.defaultSessionTimeoutMinutes;
  });

  test('session timeout can be turned off and persisted', () async {
    final security = AppSecurityService.instance;
    expect(security.effectiveSessionTimeout, const Duration(minutes: 30));

    await security.setSessionTimeoutMinutes(null);
    expect(security.effectiveSessionTimeout, isNull);
    expect(await security.isSessionExpired(), isFalse);
    expect(await security.remainingBeforeTimeout(), isNull);

    await security.loadSessionTimeoutPreference();
    expect(security.effectiveSessionTimeout, isNull);

    await security.clearSession();
    expect(
      security.effectiveSessionTimeout,
      const Duration(minutes: AppSecurityService.defaultSessionTimeoutMinutes),
    );
  });

  test('session timeout can be adjusted and extended', () async {
    final security = AppSecurityService.instance;
    await security.setSessionTimeoutMinutes(60);
    expect(security.effectiveSessionTimeout, const Duration(minutes: 60));

    final beforeExtend = await security.remainingBeforeTimeout();
    expect(beforeExtend, isNotNull);
    expect(beforeExtend!.inMinutes, greaterThanOrEqualTo(59));

    await security.extendSession();
    final afterExtend = await security.remainingBeforeTimeout();
    expect(afterExtend, isNotNull);
    expect(afterExtend!.inMinutes, greaterThanOrEqualTo(59));
  });
}
