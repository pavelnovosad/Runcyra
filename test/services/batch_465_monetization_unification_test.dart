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

  test(
    'PaymentService, MonetizationService, SettingsScreen, and PremiumFeatureGate keep unified tier boundaries (Batch 762)',
    () {
      final paymentSrc = File(
        'lib/services/payment/payment_service.dart',
      ).readAsStringSync();
      final monetizationSrc = File(
        'lib/services/monetization/monetization_service.dart',
      ).readAsStringSync();
      final settingsSrc = File(
        'lib/screens/profile/settings_screen.dart',
      ).readAsStringSync();
      final gateSrc = File(
        'lib/widgets/premium/premium_feature_gate.dart',
      ).readAsStringSync();

      expect(paymentSrc.contains('purchasePro('), isFalse);
      expect(paymentSrc.contains('saveProfile('), isFalse);
      expect(paymentSrc.contains('_tierFromCustomerInfo('), isTrue);
      expect(
        paymentSrc.contains('Future<PaymentRestoreResult> restorePurchases()'),
        isTrue,
      );

      final restoreStart = monetizationSrc.indexOf(
        'Future<bool> restorePurchases()',
      );
      final restoreEnd = monetizationSrc.indexOf(
        '_persistProfileTierMirror(',
        restoreStart,
      );
      final restoreBody = monetizationSrc.substring(restoreStart, restoreEnd);
      expect(restoreBody.contains('checkSubscriptionTier()'), isFalse);

      expect(settingsSrc.contains('if (isPlus || isPro)'), isFalse);
      expect(
        settingsSrc.contains('if (isPlus || tier == SubscriptionTier.pro)'),
        isTrue,
      );
      expect(settingsSrc.contains('if (isElite || isPro || isPlus)'), isFalse);
      expect(settingsSrc.contains('if (tier.isPaid)'), isTrue);

      expect(
        gateSrc.contains(
          'final isUnlocked = requirePro ? tier.isProOrHigher : tier.isPaid;',
        ),
        isTrue,
      );
      expect(gateSrc.contains('tier == SubscriptionTier.'), isFalse);
      expect(gateSrc.contains('tier != SubscriptionTier.'), isFalse);
    },
  );
}
