import 'package:athletics_app/models/user_profile.dart';
import 'package:athletics_app/services/monetization/athlete_wealth_service.dart';
import 'package:athletics_app/services/monetization/monetization_service.dart';
import 'package:athletics_app/services/payment/payment_service.dart';
import 'package:athletics_app/services/security/secure_storage_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    UserProfileService.clearCache();
    SecureStorageService.instance.setMockInitialized();
    AthleteWealthService.instance.resetInMemoryState();
    MonetizationService.instance.resetInMemoryState();
  });

  test(
    'Batch 492 AthleteWealthService.grantCurrencyBundle aborts write on stale epoch or concurrent reset',
    () async {
      final staleEpoch = AthleteWealthService.instance.stateEpoch;
      AthleteWealthService.instance.resetInMemoryState();

      await AthleteWealthService.instance.grantCurrencyBundle(
        gems: 500,
        credits: 10000,
        reason: 'stale_iap',
        expectedEpoch: staleEpoch,
      );

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getInt('athlete_wealth_diamond_gems'), isNull);
      expect(prefs.getInt('athlete_wealth_energy_credits'), isNull);
      expect(AthleteWealthService.instance.gems, equals(120));

      final future = AthleteWealthService.instance.grantCurrencyBundle(
        gems: 200,
        credits: 5000,
        reason: 'concurrent_iap',
      );
      AthleteWealthService.instance.resetInMemoryState();
      await future;

      expect(prefs.getInt('athlete_wealth_diamond_gems'), isNull);
      expect(prefs.getInt('athlete_wealth_energy_credits'), isNull);
      expect(AthleteWealthService.instance.gems, equals(120));
    },
  );

  test(
    'Batch 492 AthleteWealthService.claimSponsorDividendIfEligible aborts on concurrent reset',
    () async {
      final future = AthleteWealthService.instance
          .claimSponsorDividendIfEligible(SubscriptionTier.elite);
      AthleteWealthService.instance.resetInMemoryState();
      final claimed = await future;

      expect(claimed, isFalse);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getInt('athlete_wealth_last_dividend_ms'), isNull);
      expect(prefs.getInt('athlete_wealth_diamond_gems'), isNull);
    },
  );

  test(
    'Batch 492 MonetizationService.resetInMemoryState bumps PaymentService.sessionEpoch and resets tier',
    () {
      MonetizationService.instance.subscriptionTierNotifier.value =
          SubscriptionTier.elite;
      final beforeEpoch = PaymentService.instance.sessionEpoch;

      MonetizationService.instance.resetInMemoryState();

      expect(PaymentService.instance.sessionEpoch, greaterThan(beforeEpoch));
      expect(
        MonetizationService.instance.currentTier,
        equals(SubscriptionTier.free),
      );
    },
  );
}
