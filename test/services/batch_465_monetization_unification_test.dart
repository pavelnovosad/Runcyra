import 'dart:io';

import 'package:athletics_app/services/monetization/monetization_service.dart';
import 'package:athletics_app/services/payment/payment_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'MonetizationService delegates lastFailureReason from PaymentService',
    () {
      PaymentService.instance.setFailureReasonForTesting(
        PaymentFailureReason.storeUnavailable,
      );
      expect(
        MonetizationService.instance.lastFailureReason,
        PaymentFailureReason.storeUnavailable,
      );

      PaymentService.instance.setFailureReasonForTesting(
        PaymentFailureReason.none,
      );
      expect(
        MonetizationService.instance.lastFailureReason,
        PaymentFailureReason.none,
      );
    },
  );

  test(
    'no direct PaymentService.instance bypasses remain in unified callers',
    () {
      const callers = [
        'lib/widgets/premium/pro_paywall_sheet.dart',
        'lib/screens/profile/settings_screen.dart',
        'lib/services/ads/interstitial_ad_service.dart',
        'lib/services/aws/aws_auth_service.dart',
        'lib/services/strava/strava_auth_service.dart',
        'lib/screens/game_mode/currency_vault_screen.dart',
      ];
      for (final path in callers) {
        final src = File(path).readAsStringSync();
        expect(
          src.contains('PaymentService.instance.'),
          isFalse,
          reason: '$path should route through MonetizationService.instance',
        );
      }
    },
  );
}
