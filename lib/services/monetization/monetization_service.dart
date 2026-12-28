import 'dart:async';
import '../../widgets/cyra/modal_semantics_scope.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:purchases_flutter/purchases_flutter.dart';
import '../../models/user_profile.dart';
import '../aws/aws_backup_service.dart';
import '../payment/payment_service.dart';
import '../ads/rewarded_ad_service.dart';
import '../ads/interstitial_ad_service.dart';
import 'athlete_wealth_service.dart';
import '../privacy/tracking_transparency_service.dart';
import '../../widgets/premium/pro_paywall_sheet.dart';
import '../../localization/app_strings.dart';

/// Central monetization orchestrator for the Runcyra platform.
/// Handles subscriptions, virtual currency, in-app purchases, and adaptive AdMob ads.
class MonetizationService {
  MonetizationService._internal();
  static final MonetizationService instance = MonetizationService._internal();

  final PaymentService _paymentService = PaymentService.instance;
  final AthleteWealthService _wealthService = AthleteWealthService.instance;
  final RewardedAdService _rewardedAdService = RewardedAdService.instance;
  final InterstitialAdService _interstitialAdService =
      InterstitialAdService.instance;

  final ValueNotifier<SubscriptionTier> subscriptionTierNotifier =
      ValueNotifier<SubscriptionTier>(SubscriptionTier.free);

  SubscriptionTier get currentTier => subscriptionTierNotifier.value;
  bool get isElite => currentTier.isElite;
  bool get isPro => currentTier.isProOrHigher;
  bool get isPlus => currentTier == SubscriptionTier.plus;
  bool get isAdFree => currentTier.isPaid;

  bool _initialized = false;
  int _stateEpoch = 0;
  Future<void>? _inFlightInit;
  Future<void>? _mobileAdsInitFuture;

  /// Resets in-memory subscription tier and initialization flags on sign-out so
  /// a subsequent account cannot inherit paid entitlements.
  void resetInMemoryState() {
    _stateEpoch++;
    _initialized = false;
    _inFlightInit = null;
    _paymentService.resetSessionEpoch();
    subscriptionTierNotifier.value = SubscriptionTier.free;
  }

  Future<void> _initializeMobileAdsOnce() {
    if (kIsWeb ||
        (defaultTargetPlatform != TargetPlatform.android &&
            defaultTargetPlatform != TargetPlatform.iOS)) {
      return Future.value();
    }
    return _mobileAdsInitFuture ??= () async {
      try {
        await TrackingTransparencyService.instance
            .requestAuthorizationIfNeeded();
        await MobileAds.instance.initialize();
      } catch (e) {
        debugPrint('[MonetizationService] MobileAds init ignored: $e');
      }
    }();
  }

  /// Initializes all monetization sub-systems in one place.
  ///
  /// Resolves wealth, payments, and subscription tier in parallel BEFORE
  /// awaiting ATT / AdMob SDK initialization so paying subscribers never see
  /// locked gates on startup and `MobileAds.instance.initialize()` runs once.
  Future<void> initialize() {
    if (_initialized) return Future.value();
    return _inFlightInit ??= _doInitialize();
  }

  Future<void> _doInitialize() async {
    final epoch = _stateEpoch;
    final wipeEpoch = AwsBackupService.instance.wipeEpoch;
    try {
      // 1. Initialize Wealth & RevenueCat Payments in parallel (never blocked by ATT/AdMob)
      await Future.wait([
        _wealthService.initialize(),
        _paymentService.initialize(),
      ]);
      if (epoch != _stateEpoch ||
          wipeEpoch != AwsBackupService.instance.wipeEpoch) {
        return;
      }

      // 2. Resolve active subscription tier immediately & credit recurring sponsor dividend
      final wealthEpoch = _wealthService.stateEpoch;
      final profileEpoch = UserProfileService.cacheEpoch;
      final tier = await _paymentService.checkSubscriptionTier();
      if (epoch != _stateEpoch ||
          wipeEpoch != AwsBackupService.instance.wipeEpoch) {
        return;
      }
      subscriptionTierNotifier.value = tier;
      await _persistProfileTierMirror(
        tier,
        expectedStateEpoch: epoch,
        expectedWipeEpoch: wipeEpoch,
        expectedProfileEpoch: profileEpoch,
      );
      unawaited(
        _wealthService.claimSponsorDividendIfEligible(
          tier,
          expectedEpoch: wealthEpoch,
          expectedWipeEpoch: wipeEpoch,
        ),
      );

      // 3. Kick off single deduplicated ATT + AdMob initialization without blocking tier UI
      unawaited(() async {
        await _initializeMobileAdsOnce();
        if (epoch != _stateEpoch ||
            wipeEpoch != AwsBackupService.instance.wipeEpoch) {
          return;
        }
        if (!isAdFree) {
          unawaited(_rewardedAdService.loadAd());
          unawaited(_interstitialAdService.loadAd());
        }
      }());

      _initialized = true;
      debugPrint(
        '[MonetizationService] Initialized with tier: $tier (Ad-free: $isAdFree)',
      );
    } catch (e) {
      debugPrint('[MonetizationService] Initialization error: $e');
    } finally {
      if (epoch == _stateEpoch) {
        _inFlightInit = null;
      }
    }
  }

  /// Refreshes user subscription entitlement from the payment gateway.
  Future<SubscriptionTier> refreshSubscriptionStatus() async {
    final epoch = _stateEpoch;
    final wipeEpoch = AwsBackupService.instance.wipeEpoch;
    final wealthEpoch = _wealthService.stateEpoch;
    final profileEpoch = UserProfileService.cacheEpoch;
    try {
      final tier = await _paymentService.checkSubscriptionTier();
      if (epoch != _stateEpoch ||
          wipeEpoch != AwsBackupService.instance.wipeEpoch) {
        return currentTier;
      }
      subscriptionTierNotifier.value = tier;
      await _persistProfileTierMirror(
        tier,
        expectedStateEpoch: epoch,
        expectedWipeEpoch: wipeEpoch,
        expectedProfileEpoch: profileEpoch,
      );
      unawaited(
        _wealthService.claimSponsorDividendIfEligible(
          tier,
          expectedEpoch: wealthEpoch,
          expectedWipeEpoch: wipeEpoch,
        ),
      );
      return tier;
    } catch (e) {
      debugPrint('[MonetizationService] Refresh subscription error: $e');
      return currentTier;
    }
  }

  /// Reason recorded for the most recent failed purchase or restore attempt.
  PaymentFailureReason get lastFailureReason =>
      _paymentService.lastFailureReason;

  /// Fetches RevenueCat offerings safely without exposing [PaymentService] directly.
  Future<Offerings?> getOfferingsSafely() =>
      _paymentService.getOfferingsSafely();

  /// Identifies the signed-in user in RevenueCat and refreshes the active
  /// subscription tier so [subscriptionTierNotifier] stays synchronized.
  Future<void> identifyUser({required String userId, String? email}) async {
    final epoch = _stateEpoch;
    await _paymentService.identifyUser(userId: userId, email: email);
    if (epoch != _stateEpoch) return;
    await refreshSubscriptionStatus();
  }

  /// Clears in-memory subscription state and logs out of RevenueCat.
  Future<void> logOutUser() async {
    resetInMemoryState();
    await _paymentService.logOutUser();
  }

  /// Launches the purchase flow for a subscription tier.
  Future<bool> purchaseTier(
    SubscriptionTier tier, {
    bool yearly = false,
  }) async {
    final epoch = _stateEpoch;
    final wipeEpoch = AwsBackupService.instance.wipeEpoch;
    final profileEpoch = UserProfileService.cacheEpoch;
    final success = await _paymentService.purchaseTier(tier, yearly: yearly);
    if (success &&
        epoch == _stateEpoch &&
        wipeEpoch == AwsBackupService.instance.wipeEpoch) {
      subscriptionTierNotifier.value = tier;
      await _persistProfileTierMirror(
        tier,
        expectedStateEpoch: epoch,
        expectedWipeEpoch: wipeEpoch,
        expectedProfileEpoch: profileEpoch,
      );
    }
    return success;
  }

  /// Purchases a consumable Diamond Gem pack.
  Future<bool> purchaseGemPack({
    required String packId,
    required int gems,
    int bonusCredits = 0,
  }) async {
    return _paymentService.purchaseGemPack(
      packIdentifier: packId,
      gems: gems,
      bonusCredits: bonusCredits,
    );
  }

  /// Purchases the limited-time Starter Pack (39 Kč).
  Future<bool> purchaseStarterPack() async {
    return _paymentService.purchaseStarterPack();
  }

  /// Checks if the athlete has already claimed the one-time Starter Pack.
  bool get isStarterPackClaimed => _wealthService.isStarterPackClaimed;

  /// Returns current count of Streak Shields (Mrazáky sérií).
  int get streakShields => _wealthService.streakShields;

  /// Purchases 1 Streak Shield for 25 Diamond Gems.
  Future<bool> buyStreakShieldWithGems() async {
    return _wealthService.buyStreakShieldWithGems();
  }

  /// Opens the native subscription portal in App Store or Google Play.
  Future<void> openSubscriptionManagement() async {
    return _paymentService.openSubscriptionManagement();
  }

  /// Restores past purchases and synchronizes entitlements in a single call.
  Future<bool> restorePurchases() async {
    final epoch = _stateEpoch;
    final wipeEpoch = AwsBackupService.instance.wipeEpoch;
    final profileEpoch = UserProfileService.cacheEpoch;
    final result = await _paymentService.restorePurchases();
    if (epoch != _stateEpoch ||
        wipeEpoch != AwsBackupService.instance.wipeEpoch) {
      return false;
    }
    subscriptionTierNotifier.value = result.tier;
    await _persistProfileTierMirror(
      result.tier,
      expectedStateEpoch: epoch,
      expectedWipeEpoch: wipeEpoch,
      expectedProfileEpoch: profileEpoch,
    );
    return result.hasActiveSubscription &&
        epoch == _stateEpoch &&
        wipeEpoch == AwsBackupService.instance.wipeEpoch;
  }

  /// Compatibility mirror writer keeping `UserProfile.tier` synchronized from
  /// [MonetizationService] as the single writer.
  Future<void> _persistProfileTierMirror(
    SubscriptionTier tier, {
    required int expectedStateEpoch,
    required int expectedWipeEpoch,
    required int expectedProfileEpoch,
  }) async {
    if (expectedStateEpoch != _stateEpoch ||
        expectedWipeEpoch != AwsBackupService.instance.wipeEpoch ||
        expectedProfileEpoch != UserProfileService.cacheEpoch) {
      return;
    }
    try {
      final userProfileService = UserProfileService();
      final profile = await userProfileService.getProfile();
      if (expectedStateEpoch != _stateEpoch ||
          expectedWipeEpoch != AwsBackupService.instance.wipeEpoch ||
          expectedProfileEpoch != UserProfileService.cacheEpoch) {
        return;
      }
      if (profile.tier == tier) return;
      await userProfileService.saveProfile(
        profile.copyWith(tier: tier),
        expectedEpoch: expectedProfileEpoch,
        expectedWipeEpoch: expectedWipeEpoch,
      );
      if (expectedStateEpoch != _stateEpoch ||
          expectedWipeEpoch != AwsBackupService.instance.wipeEpoch ||
          expectedProfileEpoch != UserProfileService.cacheEpoch) {
        return;
      }
      AwsBackupService.instance.scheduleSync(
        expectedWipeEpoch: expectedWipeEpoch,
      );
      debugPrint('[MonetizationService] Synced profile tier mirror: $tier');
    } catch (e) {
      debugPrint('[MonetizationService] Profile tier mirror update failed: $e');
    }
  }

  /// Resolves the initial paywall tier from explicit caller intent, feature
  /// source context, or the athlete's current active tier (upselling one step).
  static SubscriptionTier resolveInitialPaywallTier({
    String? sourceFeature,
    SubscriptionTier? explicitTier,
    SubscriptionTier currentTier = SubscriptionTier.free,
  }) {
    if (explicitTier != null && explicitTier != SubscriptionTier.free) {
      return explicitTier;
    }
    final normalized = (sourceFeature ?? '').toLowerCase();
    if (normalized.contains('elite') ||
        normalized.contains('lactate') ||
        normalized.contains('bioenergetic')) {
      return SubscriptionTier.elite;
    }
    if (normalized.contains('banner_ad') ||
        normalized.contains('ad_banner') ||
        normalized.contains('remove_ads') ||
        normalized.contains('plus')) {
      return SubscriptionTier.plus;
    }
    if (currentTier == SubscriptionTier.plus) {
      return SubscriptionTier.pro;
    }
    if (currentTier == SubscriptionTier.pro) {
      return SubscriptionTier.elite;
    }
    return SubscriptionTier.pro;
  }

  /// Presents the conversion-optimized Pro Paywall bottom sheet modal.
  Future<void> showPaywall(
    BuildContext context, {
    String? sourceFeature,
    SubscriptionTier? initialTier,
    VoidCallback? onPurchased,
  }) async {
    final resolvedTier = resolveInitialPaywallTier(
      sourceFeature: sourceFeature,
      explicitTier: initialTier,
      currentTier: currentTier,
    );
    debugPrint(
      '[MonetizationService] Showing paywall for: $sourceFeature (tier: ${resolvedTier.name})',
    );
    await showCyraModalBottomSheet<void>(
      context: context,
      semanticLabel: 'Subscription'.tr(context),
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => ProPaywallSheet(
        sourceFeature: sourceFeature,
        initialTier: resolvedTier,
        onPurchaseCompleted: () {
          if (onPurchased != null) onPurchased();
        },
      ),
    );
  }

  /// Attempts to display an interstitial ad after finishing a workout, race, or milestone.
  /// Automatically suppressed for PLUS, PRO, and ELITE subscribers.
  Future<bool> maybeShowInterstitialAd({
    required String eventName,
    BuildContext? context,
  }) async {
    if (isAdFree) return false;
    return _interstitialAdService.showIfEligible(
      triggerName: eventName,
      context: context,
    );
  }

  /// Plays a rewarded video ad to grant the athlete a bonus (gems, credits, extra AI coach question).
  Future<bool> showRewardedAdForBonus({
    required BuildContext context,
    required String rewardType,
    required VoidCallback onRewardEarned,
  }) async {
    final success = await _rewardedAdService.showRewardedAd(
      onRewardEarned: () async {
        await _wealthService.grantRewardedAdBonus(rewardType);
        onRewardEarned();
      },
    );

    return success;
  }
}
