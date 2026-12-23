import 'package:athletics_app/services/aws/aws_backup_service.dart';
import 'package:athletics_app/services/privacy/privacy_consent_service.dart';
import 'package:athletics_app/services/security/app_security_service.dart';
import 'package:athletics_app/services/security/secure_storage_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Map<String, String> vault;

  setUp(() async {
    vault = <String, String>{};
    const channel = MethodChannel(
      'plugins.it_nomads.com/flutter_secure_storage',
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          final args = (call.arguments as Map?) ?? const {};
          final key = args['key'] as String?;
          switch (call.method) {
            case 'write':
              if (key != null) vault[key] = args['value'] as String? ?? '';
              return null;
            case 'read':
              return key != null ? vault[key] : null;
            case 'delete':
              if (key != null) vault.remove(key);
              return null;
            case 'readAll':
              return Map<String, String>.from(vault);
            case 'deleteAll':
              vault.clear();
              return null;
            default:
              return null;
          }
        });
    SharedPreferences.setMockInitialValues({});
    SecureStorageService.instance.setMockInitialized();
    AwsBackupService.instance.disableSyncForTesting = true;
  });

  test(
    'AwsBackupService.clearLocalData wipes GDPR consents and security_last_activity',
    () async {
      for (final cat in DataCategory.values) {
        await PrivacyConsentService.instance.setConsent(cat, granted: true);
      }
      vault['security_last_activity'] = DateTime.now().toIso8601String();
      expect(vault.keys.any((k) => k.contains('consent')), isTrue);
      expect(vault.containsKey('security_last_activity'), isTrue);

      await AwsBackupService.instance.clearLocalData();

      expect(
        vault.keys.where((k) => k.contains('consent')),
        isEmpty,
        reason:
            'All GDPR consent keys and timestamps must be wiped on sign-out',
      );
      expect(
        vault.containsKey('security_last_activity'),
        isFalse,
        reason:
            'AppSecurityService session timestamp must be wiped on sign-out',
      );

      // Confirm clearSession() is also directly invocable and idempotent
      await AppSecurityService.instance.clearSession();
    },
  );
}
