import 'package:athletics_app/localization/app_strings.dart';
import 'package:athletics_app/models/user_profile.dart';
import 'package:athletics_app/services/monetization/monetization_service.dart';
import 'package:athletics_app/widgets/premium/pro_paywall_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  group('MonetizationService.resolveInitialPaywallTier', () {
    test('respects explicit tier override', () {
      expect(
        MonetizationService.resolveInitialPaywallTier(
          sourceFeature: 'banner_ad_cta',
          explicitTier: SubscriptionTier.elite,
        ),
        SubscriptionTier.elite,
      );
    });

    test('infers PLUS for ad banner / remove-ads contexts', () {
      expect(
        MonetizationService.resolveInitialPaywallTier(
          sourceFeature: 'banner_ad_cta',
        ),
        SubscriptionTier.plus,
      );
      expect(
        MonetizationService.resolveInitialPaywallTier(
          sourceFeature: 'remove_ads_prompt',
        ),
        SubscriptionTier.plus,
      );
    });

    test('infers ELITE for lactate / bioenergetic contexts', () {
      expect(
        MonetizationService.resolveInitialPaywallTier(
          sourceFeature: 'lactate_curve_gate',
        ),
        SubscriptionTier.elite,
      );
    });

    test('upsells active PLUS -> PRO and PRO -> ELITE', () {
      expect(
        MonetizationService.resolveInitialPaywallTier(
          currentTier: SubscriptionTier.plus,
        ),
        SubscriptionTier.pro,
      );
      expect(
        MonetizationService.resolveInitialPaywallTier(
          currentTier: SubscriptionTier.pro,
        ),
        SubscriptionTier.elite,
      );
    });
  });

  testWidgets(
    'ProPaywallSheet honors initialTier PLUS, shows Retry when offerings fail, and disables checkout CTA',
    (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ProPaywallSheet(
              sourceFeature: 'banner_ad_cta',
              initialTier: SubscriptionTier.plus,
              onPurchaseCompleted: () {},
            ),
          ),
        ),
      );
      // Allow offerings future to finish failing in test env (RevenueCat not configured).
      await tester.pumpAndSettle();

      expect(find.text('ACTIVATE RUNCYRA PLUS'.tr()), findsOneWidget);
      expect(find.text('Could not load store prices.'.tr()), findsOneWidget);
      expect(find.text('Retry'.tr()), findsOneWidget);

      final ctaSemantics = tester.getSemantics(
        find.bySemanticsLabel('ACTIVATE RUNCYRA PLUS'.tr()),
      );
      expect(ctaSemantics.flagsCollection.isEnabled.name, 'isFalse');
    },
  );
}
