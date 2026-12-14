import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:athletics_app/models/user_profile.dart';
import 'package:athletics_app/services/monetization/athlete_wealth_service.dart';
import 'package:athletics_app/services/monetization/monetization_service.dart';
import 'package:athletics_app/widgets/premium/premium_feature_gate.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AthleteWealthService.instance.initialize();
  });

  group('AthleteWealthService Unit Tests', () {
    test('initializes with default starting balances', () async {
      final wealth = AthleteWealthService.instance;
      expect(wealth.gems, equals(120));
      expect(wealth.energyCredits, equals(48500));
      expect(wealth.remainingFreeAiQuestions, equals(999));
    });

    test('adds and spends diamond gems correctly', () async {
      final wealth = AthleteWealthService.instance;
      final initialGems = wealth.gems;

      await wealth.addGems(50, reason: 'Test add');
      expect(wealth.gems, equals(initialGems + 50));

      final spendSuccess = await wealth.spendGems(20);
      expect(spendSuccess, isTrue);
      expect(wealth.gems, equals(initialGems + 30));

      // Overspending should fail and keep balance intact
      final overspend = await wealth.spendGems(99999);
      expect(overspend, isFalse);
      expect(wealth.gems, equals(initialGems + 30));
    });

    test('adds and spends energy credits accurately', () async {
      final wealth = AthleteWealthService.instance;
      final initialCredits = wealth.energyCredits;

      await wealth.addEnergyCredits(5000, reason: 'Test credits');
      expect(wealth.energyCredits, equals(initialCredits + 5000));

      final spent = await wealth.spendEnergyCredits(2000);
      expect(spent, isTrue);
      expect(wealth.energyCredits, equals(initialCredits + 3000));

      final overspend = await wealth.spendEnergyCredits(9999999);
      expect(overspend, isFalse);
      expect(wealth.energyCredits, equals(initialCredits + 3000));
    });

    test(
      'converts diamond gems to energy credits at 1:1500 exchange rate',
      () async {
        final wealth = AthleteWealthService.instance;
        final initialGems = wealth.gems;
        final initialCredits = wealth.energyCredits;

        final success = await wealth.convertGemsToCredits(10);
        expect(success, isTrue);
        expect(wealth.gems, equals(initialGems - 10));
        expect(wealth.energyCredits, equals(initialCredits + 15000));
      },
    );

    test('confirms AI Coach is free and unlimited for all athletes', () async {
      final wealth = AthleteWealthService.instance;
      expect(wealth.remainingFreeAiQuestions, equals(999));

      // Free user can ask unlimited questions
      var allowed = await wealth.consumeAiQuestion(isPro: false);
      expect(allowed, isTrue);

      allowed = await wealth.consumeAiQuestion(isPro: false);
      expect(allowed, isTrue);

      allowed = await wealth.consumeAiQuestion(isPro: false);
      expect(allowed, isTrue);

      // PRO athlete is also always allowed
      final proAllowed = await wealth.consumeAiQuestion(isPro: true);
      expect(proAllowed, isTrue);
    });

    test('grants rewarded ad bonuses properly', () async {
      final wealth = AthleteWealthService.instance;
      final initialGems = wealth.gems;
      final initialCredits = wealth.energyCredits;

      // Rewarded ad for gems
      await wealth.grantRewardedAdBonus('gems');
      expect(wealth.gems, equals(initialGems + 5));

      // Rewarded ad for credits
      await wealth.grantRewardedAdBonus('credits');
      expect(wealth.energyCredits, equals(initialCredits + 2500));
    });
  });

  group('MonetizationService Entitlement Tests', () {
    test('correctly evaluates isAdFree and tier flags', () {
      final mon = MonetizationService.instance;

      mon.subscriptionTierNotifier.value = SubscriptionTier.free;
      expect(mon.currentTier, equals(SubscriptionTier.free));
      expect(mon.isPro, isFalse);
      expect(mon.isPlus, isFalse);
      expect(mon.isAdFree, isFalse);

      mon.subscriptionTierNotifier.value = SubscriptionTier.plus;
      expect(mon.currentTier, equals(SubscriptionTier.plus));
      expect(mon.isPro, isFalse);
      expect(mon.isPlus, isTrue);
      expect(mon.isAdFree, isTrue);

      mon.subscriptionTierNotifier.value = SubscriptionTier.pro;
      expect(mon.currentTier, equals(SubscriptionTier.pro));
      expect(mon.isPro, isTrue);
      expect(mon.isPlus, isFalse);
      expect(mon.isAdFree, isTrue);
    });

    test('purchasing consumable gem pack credits wallet correctly', () async {
      final mon = MonetizationService.instance;
      final wealth = AthleteWealthService.instance;
      final initialGems = wealth.gems;
      final initialCredits = wealth.energyCredits;

      final success = await mon.purchaseGemPack(
        packId: 'gem_pack_150',
        gems: 170,
        bonusCredits: 15000,
      );

      expect(success, isTrue);
      expect(wealth.gems, equals(initialGems + 170));
      expect(wealth.energyCredits, equals(initialCredits + 15000));
    });

    test(
      'purchasing starter pack adds bundle rewards and marks claimed',
      () async {
        final mon = MonetizationService.instance;
        final wealth = AthleteWealthService.instance;
        expect(wealth.isStarterPackClaimed, isFalse);

        final initialGems = wealth.gems;
        final initialCredits = wealth.energyCredits;
        final initialShields = wealth.streakShields;

        final success = await mon.purchaseStarterPack();
        expect(success, isTrue);
        expect(wealth.isStarterPackClaimed, isTrue);
        expect(wealth.gems, equals(initialGems + 150));
        expect(wealth.energyCredits, equals(initialCredits + 35000));
        expect(wealth.streakShields, equals(initialShields + 1));

        // Attempting to purchase a second time must fail
        final secondTry = await mon.purchaseStarterPack();
        expect(secondTry, isFalse);
      },
    );

    test('buying streak shield with gems consumes 25 gems', () async {
      final wealth = AthleteWealthService.instance;
      final initialGems = wealth.gems;
      final initialShields = wealth.streakShields;

      final success = await wealth.buyStreakShieldWithGems();
      expect(success, isTrue);
      expect(wealth.gems, equals(initialGems - 25));
      expect(wealth.streakShields, equals(initialShields + 1));
    });

    test('claimSponsorDividendIfEligible credits PRO/ELITE on cadence', () async {
      final wealth = AthleteWealthService.instance;
      final t0 = DateTime(2026, 12, 1, 10);

      expect(
        await wealth.claimSponsorDividendIfEligible(
          SubscriptionTier.free,
          now: t0,
        ),
        isFalse,
      );
      expect(
        await wealth.claimSponsorDividendIfEligible(
          SubscriptionTier.plus,
          now: t0,
        ),
        isFalse,
      );

      final gemsBeforePro = wealth.gems;
      final ecBeforePro = wealth.energyCredits;
      expect(
        await wealth.claimSponsorDividendIfEligible(
          SubscriptionTier.pro,
          now: t0,
        ),
        isTrue,
      );
      expect(wealth.gems, equals(gemsBeforePro + 50));
      expect(wealth.energyCredits, equals(ecBeforePro + 25000));

      // Immediate repeat within 7 days must not double-credit.
      expect(
        await wealth.claimSponsorDividendIfEligible(
          SubscriptionTier.pro,
          now: t0.add(const Duration(days: 3)),
        ),
        isFalse,
      );

      // After 30 days on ELITE, monthly dividend credits +500 gems and +50,000 EC.
      expect(
        await wealth.claimSponsorDividendIfEligible(
          SubscriptionTier.elite,
          now: t0.add(const Duration(days: 30)),
        ),
        isTrue,
      );
      expect(wealth.gems, equals(gemsBeforePro + 550));
      expect(wealth.energyCredits, equals(ecBeforePro + 75000));
    });
  });

  group('PremiumFeatureGate Widget Tests', () {
    testWidgets('displays lock overlay and CTA for Free athletes', (
      tester,
    ) async {
      MonetizationService.instance.subscriptionTierNotifier.value =
          SubscriptionTier.free;

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: PremiumFeatureGate(
              featureTitle: 'WADA LC-HRMS Passport',
              featureDescription: 'High resolution mass spectrometry screening',
              requirePro: true,
              child: Text('Secret Pro Data'),
            ),
          ),
        ),
      );

      expect(find.text('WADA LC-HRMS Passport'), findsOneWidget);
      expect(find.text('UNLOCK IN PRO'), findsOneWidget);
      expect(find.byIcon(Icons.lock_rounded), findsOneWidget);
    });

    testWidgets('unblocks content directly for PRO athletes', (tester) async {
      MonetizationService.instance.subscriptionTierNotifier.value =
          SubscriptionTier.pro;

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: PremiumFeatureGate(
              featureTitle: 'WADA LC-HRMS Passport',
              requirePro: true,
              child: Text('Secret Pro Data'),
            ),
          ),
        ),
      );

      expect(find.text('Secret Pro Data'), findsOneWidget);
      expect(find.text('UNLOCK IN PRO'), findsNothing);
    });
  });
}
