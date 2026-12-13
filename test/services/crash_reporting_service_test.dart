import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:athletics_app/services/crash_reporting_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('CrashReportingService PII & Sensitive Data Scrubbing', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
      CrashReportingService.instance.resetForTesting();
    });

    test('scrubs JWT and Bearer tokens', () {
      const raw =
          'Error with Bearer abc123SecretToken and standalone jwt: eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiIxMjM0NTY3ODkwIn0.dozG6h6j78_secret';
      final scrubbed = CrashReportingService.scrubSensitiveData(raw);

      expect(scrubbed.contains('eyJhbGciOi'), isFalse);
      expect(scrubbed, contains('[REDACTED_JWT]'));
      expect(scrubbed, contains('Bearer [REDACTED_TOKEN]'));
    });

    test('scrubs email addresses and credit card numbers', () {
      const raw =
          'User athlete.runner@olympics.org card 4532-1234-5678-9012 failed';
      final scrubbed = CrashReportingService.scrubSensitiveData(raw);

      expect(scrubbed, contains('[REDACTED_EMAIL]'));
      expect(scrubbed.contains('athlete.runner@olympics.org'), isFalse);
      expect(scrubbed, contains('[REDACTED_CARD]'));
      expect(scrubbed.contains('4532-1234-5678-9012'), isFalse);
    });

    test('scrubs passwords, API keys and secrets', () {
      const raw =
          'Failed query: password="superSecretPassword123" and api_key: secretKey456';
      final scrubbed = CrashReportingService.scrubSensitiveData(raw);

      expect(scrubbed, contains('password: [REDACTED]'));
      expect(scrubbed.contains('superSecretPassword123'), isFalse);
      expect(scrubbed, contains('api_key: [REDACTED]'));
      expect(scrubbed.contains('secretKey456'), isFalse);
    });

    test('scrubs sensitive context dictionaries recursively', () {
      final context = {
        'athleteId': 'ATH-001',
        'password': 'PlainTextPassword!',
        'auth_token': 'TokenSecret999',
        'location': {
          'latitude': 50.0755,
          'longitude': 14.4378,
          'message': 'User at athlete@test.com',
        },
      };

      final scrubbed = CrashReportingService.scrubContext(context);

      expect(scrubbed['athleteId'], 'ATH-001');
      expect(scrubbed['password'], '[REDACTED]');
      expect(scrubbed['auth_token'], '[REDACTED]');
      final loc = scrubbed['location'] as Map<String, dynamic>;
      expect(loc['latitude'], '[REDACTED]');
      expect(loc['longitude'], '[REDACTED]');
      expect(loc['message'], contains('[REDACTED_EMAIL]'));
    });

    test(
      'recordError redacts message, reason, stackTrace and context in saved report',
      () async {
        await CrashReportingService.instance.init();

        final report = await CrashReportingService.instance.recordError(
          'Database connection failed for user test@runcyra.com with password: mySecretPassword',
          StackTrace.fromString('at login (Bearer secretToken123456)'),
          reason: 'Auth check for api_key="secretKey111"',
          customContext: {'user_email': 'test@runcyra.com', 'safe_field': 'ok'},
        );

        expect(report, isNotNull);
        expect(report!.message, contains('[REDACTED_EMAIL]'));
        expect(report.message, contains('password: [REDACTED]'));
        expect(report.reason, contains('api_key: [REDACTED]'));
        expect(report.stackTrace, contains('Bearer [REDACTED_TOKEN]'));
        expect(report.customContext['user_email'], '[REDACTED]');
        expect(report.customContext['safe_field'], 'ok');
      },
    );

    test('breadcrumbs are scrubbed before storage', () {
      CrashReportingService.instance.addBreadcrumb(
        'Clicked button with token: secretToken777',
      );
      final bc = CrashReportingService.instance.breadcrumbs.first;

      expect(bc, contains('token: [REDACTED]'));
      expect(bc.contains('secretToken777'), isFalse);
    });
  });
}
