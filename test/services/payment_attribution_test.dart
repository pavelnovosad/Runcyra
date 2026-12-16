import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:athletics_app/localization/app_strings.dart';
import 'package:athletics_app/services/aws/aws_auth_service.dart';
import 'package:athletics_app/services/offline/offline_mode_service.dart';
import 'package:athletics_app/services/payment/payment_service.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    OfflineModeService.instance.resetForTesting();
    PaymentService.instance.setFailureReasonForTesting(
      PaymentFailureReason.none,
    );
  });

  test('PaymentFailureReason tracks actionable recovery states', () {
    expect(
      PaymentFailureReason.values,
      containsAll(<PaymentFailureReason>[
        PaymentFailureReason.none,
        PaymentFailureReason.offlineMode,
        PaymentFailureReason.accountSyncRequired,
        PaymentFailureReason.cancelled,
        PaymentFailureReason.storeUnavailable,
        PaymentFailureReason.unknown,
      ]),
    );

    expect(
      PaymentService.instance.lastFailureReason,
      PaymentFailureReason.none,
    );
    PaymentService.instance.setFailureReasonForTesting(
      PaymentFailureReason.offlineMode,
    );
    expect(
      PaymentService.instance.lastFailureReason,
      PaymentFailureReason.offlineMode,
    );
    PaymentService.instance.setFailureReasonForTesting(
      PaymentFailureReason.accountSyncRequired,
    );
    expect(
      PaymentService.instance.lastFailureReason,
      PaymentFailureReason.accountSyncRequired,
    );
  });

  test(
    'OfflineModeService persists toggle for paywall Go Online retry',
    () async {
      await OfflineModeService.instance.init();
      expect(OfflineModeService.instance.isOfflineMode, isTrue);

      await OfflineModeService.instance.setOfflineMode(false);
      expect(OfflineModeService.instance.isOfflineMode, isFalse);

      final uuid = await AwsAuthService.instance.ensureBackendUserUuid(
        allowOfflineOverride: true,
      );
      expect(uuid, isNull);
    },
  );

  test(
    'PaymentService, AwsAuthService, and ProPaywallSheet wire attribution and localized recovery copy',
    () {
      final paymentSrc = File(
        'lib/services/payment/payment_service.dart',
      ).readAsStringSync();
      final authSrc = File(
        'lib/services/aws/aws_auth_service.dart',
      ).readAsStringSync();
      final paywallSrc = File(
        'lib/widgets/premium/pro_paywall_sheet.dart',
      ).readAsStringSync();

      expect(authSrc.contains('bool allowOfflineOverride = false'), isTrue);
      expect(
        authSrc.contains('(!allowOfflineOverride && ApiConfig.isOfflineMode)'),
        isTrue,
      );
      expect(
        paymentSrc.contains('Future<bool> _ensureRevenueCatAttribution()'),
        isTrue,
      );
      expect(paymentSrc.contains('allowOfflineOverride: true'), isTrue);
      expect(
        paymentSrc.indexOf(
              '_ensureRevenueCatAttribution()',
              paymentSrc.indexOf('restorePurchases()'),
            ) !=
            -1,
        isTrue,
      );
      expect(paywallSrc.contains('_showPaymentFailureSnackBar'), isTrue);
      expect(paywallSrc.contains("'Go Online & Retry'"), isTrue);
      expect(paywallSrc.contains("'Re-verify'"), isTrue);

      for (final lang in ['cs', 'de', 'es']) {
        final keys = AppStrings.debugTranslatedSources(lang).toSet();
        expect(keys.contains('Go Online & Retry'), isTrue);
        expect(keys.contains('Re-verify'), isTrue);
        expect(keys.contains('Purchase was cancelled.'), isTrue);
        expect(
          keys.contains(
            'Disable Offline Mode to verify your account before subscribing.',
          ),
          isTrue,
        );
        expect(
          keys.contains(
            'Account verification expired. Re-verify your sign-in to restore purchases.',
          ),
          isTrue,
        );
      }
    },
  );
}
