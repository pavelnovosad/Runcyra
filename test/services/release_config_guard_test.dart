import 'package:flutter_test/flutter_test.dart';
import 'package:athletics_app/services/monetization/release_config_guard.dart';

void main() {
  group('ReleaseConfigGuard', () {
    test('detects placeholder RevenueCat keys in release mode only', () {
      const placeholder = 'appl_your_revenuecat_apple_api_key';
      expect(
        ReleaseConfigGuard.isPlaceholderRevenueCatKey(placeholder),
        isTrue,
      );
      expect(
        ReleaseConfigGuard.resolveRevenueCatKey(
          key: placeholder,
          isReleaseMode: true,
        ),
        isNull,
      );
      expect(
        ReleaseConfigGuard.resolveRevenueCatKey(
          key: placeholder,
          isReleaseMode: false,
        ),
        equals(placeholder),
      );

      const prodKey = 'appl_LiveProductionKey12345';
      expect(ReleaseConfigGuard.isPlaceholderRevenueCatKey(prodKey), isFalse);
      expect(
        ReleaseConfigGuard.resolveRevenueCatKey(
          key: prodKey,
          isReleaseMode: true,
        ),
        equals(prodKey),
      );
    });

    test('blocks Google sample AdMob unit IDs in release mode', () {
      const sampleIosBanner = 'ca-app-pub-3940256099942544/2934735716';
      expect(ReleaseConfigGuard.isGoogleTestAdUnit(sampleIosBanner), isTrue);
      expect(
        ReleaseConfigGuard.resolveAdUnitId(
          unitId: sampleIosBanner,
          isReleaseMode: true,
        ),
        isNull,
      );
      expect(
        ReleaseConfigGuard.resolveAdUnitId(
          unitId: sampleIosBanner,
          isReleaseMode: false,
        ),
        equals(sampleIosBanner),
      );

      const prodBanner = 'ca-app-pub-3989333508078532/1234567890';
      expect(ReleaseConfigGuard.isGoogleTestAdUnit(prodBanner), isFalse);
      expect(
        ReleaseConfigGuard.resolveAdUnitId(
          unitId: prodBanner,
          isReleaseMode: true,
        ),
        equals(prodBanner),
      );
    });

    test(
      'blocks local, plain-http, and redacted API base URLs in release mode',
      () {
        expect(
          ReleaseConfigGuard.isLocalOrUnsafeApiUrl('http://localhost:3000'),
          isTrue,
        );
        expect(
          ReleaseConfigGuard.isLocalOrUnsafeApiUrl('http://127.0.0.1:8080'),
          isTrue,
        );
        expect(
          ReleaseConfigGuard.isLocalOrUnsafeApiUrl('https://REDACTED_HOST'),
          isTrue,
        );
        expect(
          ReleaseConfigGuard.isLocalOrUnsafeApiUrl('http://api.runcyra.com'),
          isTrue,
        );
        expect(
          ReleaseConfigGuard.isLocalOrUnsafeApiUrl('https://api.runcyra.com'),
          isFalse,
        );

        expect(
          ReleaseConfigGuard.resolveApiBaseUrl(
            baseUrl: 'http://localhost:3000',
            isReleaseMode: true,
          ),
          isNull,
        );
        expect(
          ReleaseConfigGuard.resolveApiBaseUrl(
            baseUrl: 'http://localhost:3000',
            isReleaseMode: false,
          ),
          equals('http://localhost:3000'),
        );
        expect(
          ReleaseConfigGuard.resolveApiBaseUrl(
            baseUrl: 'https://api.runcyra.com',
            isReleaseMode: true,
          ),
          equals('https://api.runcyra.com'),
        );
      },
    );
  });
}
