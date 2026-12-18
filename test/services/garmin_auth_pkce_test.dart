import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:athletics_app/services/aws/aws_auth_service.dart';
import 'package:athletics_app/services/garmin/garmin_auth_service.dart';
import 'package:athletics_app/services/strava/strava_auth_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final memoryStorage = <String, String>{};
  const channel = MethodChannel('plugins.it_nomads.com/flutter_secure_storage');

  setUp(() {
    memoryStorage.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          final args = (call.arguments as Map?)?.cast<String, dynamic>() ?? {};
          final key = args['key']?.toString();
          switch (call.method) {
            case 'write':
              if (key != null) {
                memoryStorage[key] = args['value']?.toString() ?? '';
              }
              return null;
            case 'read':
              return key == null ? null : memoryStorage[key];
            case 'delete':
              if (key != null) {
                memoryStorage.remove(key);
              }
              return null;
            case 'readAll':
              return Map<String, String>.from(memoryStorage);
            default:
              return null;
          }
        });
  });

  tearDown(() {
    GarminAuthService.instance.clientIdOverride = null;
    StravaAuthService.instance.clientIdOverride = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  test(
    'GarminAuthService uses verified HTTPS redirect and S256 PKCE',
    () async {
      expect(
        GarminAuthService.oauthRedirectUri,
        'https://runcyra.com/auth/garmin/callback',
      );
      expect(
        AwsAuthService.oauthRedirectUri,
        'https://runcyra.com/auth/aws/callback',
      );

      GarminAuthService.instance.clientIdOverride = 'garmin-test-client';
      final url = await GarminAuthService.instance.getConnectUrl();
      final parsed = Uri.parse(url);

      expect(
        parsed.queryParameters['redirect_uri'],
        'https://runcyra.com/auth/garmin/callback',
      );
      expect(parsed.queryParameters['code_challenge_method'], 'S256');
      expect(parsed.queryParameters['code_challenge'], isNotNull);
      expect(
        parsed.queryParameters['code_challenge']!.length,
        greaterThanOrEqualTo(43),
      );
      expect(memoryStorage['garmin_pkce_code_verifier'], isNotEmpty);
    },
  );

  test(
    'StravaAuthService getConnectUrl attaches S256 PKCE challenge',
    () async {
      StravaAuthService.instance.clientIdOverride = 'strava-test-client';
      final url = await StravaAuthService.instance.getConnectUrl();
      final parsed = Uri.parse(url);

      expect(parsed.queryParameters['code_challenge_method'], 'S256');
      expect(parsed.queryParameters['code_challenge'], isNotNull);
      expect(
        parsed.queryParameters['code_challenge']!.length,
        greaterThanOrEqualTo(43),
      );
      expect(memoryStorage['strava_pkce_code_verifier'], isNotEmpty);
    },
  );
}
