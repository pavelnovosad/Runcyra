import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:athletics_app/localization/app_locale_controller.dart';
import 'package:athletics_app/models/user_profile.dart';
import 'package:athletics_app/services/monetization/athlete_wealth_service.dart';
import 'package:athletics_app/services/monetization/monetization_service.dart';
import 'package:athletics_app/screens/game_mode/currency_vault_screen.dart';
import 'package:athletics_app/widgets/ads/ad_banner_widget.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({'app_locale_code': 'cs'});
    await AppLocaleController.instance.setLocaleCode('cs');
    await AthleteWealthService.instance.initialize();
  });

  tearDown(() async {
    await AppLocaleController.instance.setLocaleCode('en');
  });

  group('AdBannerWidget Tests', () {
    testWidgets('collapses to SizedBox.shrink when user is PRO or PLUS', (
      tester,
    ) async {
      MonetizationService.instance.subscriptionTierNotifier.value =
          SubscriptionTier.pro;

      await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: AdBannerWidget())),
      );

      expect(find.byType(SizedBox), findsWidgets);
      expect(find.text('ODSTRANIT REKLAMY S PLUS ⚡'), findsNothing);

      // Now set to PLUS
      MonetizationService.instance.subscriptionTierNotifier.value =
          SubscriptionTier.plus;
      await tester.pump();
      expect(find.text('ODSTRANIT REKLAMY S PLUS ⚡'), findsNothing);
    });

    testWidgets(
      'collapses to SizedBox.shrink on Free tier when no AdMob ad is loaded',
      (tester) async {
        MonetizationService.instance.subscriptionTierNotifier.value =
            SubscriptionTier.free;

        await tester.pumpWidget(
          const MaterialApp(home: Scaffold(body: AdBannerWidget())),
        );

        expect(
          find.text('Garmin Forerunner 965 • Trénuj chytřeji s přesnou GPS'),
          findsNothing,
        );
        expect(find.text('PARTNER'), findsNothing);
        expect(find.byType(SizedBox), findsOneWidget);
      },
    );
  });

  group('CurrencyVaultScreen Widget Tests', () {
    testWidgets('renders athlete wealth, gem packs, and exchange booth', (
      tester,
    ) async {
      MonetizationService.instance.subscriptionTierNotifier.value =
          SubscriptionTier.free;

      await tester.pumpWidget(const MaterialApp(home: CurrencyVaultScreen()));
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.text('SPORTOVNÍ TREZOR & OBCHOD'), findsOneWidget);
      expect(find.text('ENERGY KREDITY'), findsOneWidget);
      expect(find.text('DIAMANTOVÉ DRAHOKAMY'), findsOneWidget);
      expect(find.text('Olympijský Starter Pack ⚡️'), findsOneWidget);
      expect(find.text('Odemknout v obchodě'), findsOneWidget);
      expect(find.text('Cena dle obchodu'), findsWidgets);
      expect(find.text('MRAZÁK SÉRIE (STREAK SHIELD) 🛡️'), findsOneWidget);
      expect(find.text('TREZOR DIAMANTŮ: BALÍČKY 💎'), findsOneWidget);
      expect(find.text('Váček diamantů'), findsOneWidget);
      expect(find.text('Měšec diamantů'), findsOneWidget);
      expect(find.text('Truhla diamantů'), findsOneWidget);
      expect(find.text('Olympijský sejf'), findsOneWidget);
      expect(find.text('SMĚNÁRNA: DIAMANTY NA ENERGII'), findsOneWidget);
    });
  });
}
