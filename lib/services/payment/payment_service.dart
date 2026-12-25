import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:purchases_flutter/purchases_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../models/user_profile.dart';
import '../aws/aws_auth_service.dart';
import '../aws/aws_backup_service.dart';
import '../crash_reporting_service.dart';
import '../monetization/athlete_wealth_service.dart';
import '../monetization/release_config_guard.dart';
import '../offline/offline_mode_service.dart';

/// Actionable classification for why a subscription purchase or restore did not complete.
enum PaymentFailureReason {
  none,
  offlineMode,
  accountSyncRequired,
  cancelled,
  storeUnavailable,
  unknown,
}

class PaymentService {
  PaymentService._();
  static final PaymentService instance = PaymentService._();

  // API keys from RevenueCat dashboard (supports secure environment injection at build-time)
  static const String _publicSdkKeyApple = String.fromEnvironment(
    'REVENUECAT_APPLE_KEY',
    defaultValue: "appl_your_revenuecat_apple_api_key",
  );
  static const String _publicSdkKeyGoogle = String.fromEnvironment(
    'REVENUECAT_GOOGLE_KEY',
    defaultValue: "goog_your_revenuecat_google_api_key",
  );

  // Entitlement IDs mapped in RevenueCat dashboard
  static const String _entitlementPlusId = "plus";
  static const String _entitlementProId = "pro";
  static const String _entitlementEliteId = "elite";

  bool _isInitialized = false;
  int _sessionEpoch = 0;
  int get sessionEpoch => _sessionEpoch;

  /// Invalidates any in-flight RevenueCat/StoreKit calls across sign-out or
  /// account deletion so prior-account entitlements cannot persist after wipe.
  void resetSessionEpoch() {
    _sessionEpoch++;
  }

  bool _isEpochCurrent({
    required int sessionEpoch,
    required int wipeEpoch,
    required int profileEpoch,
  }) =>
      _sessionEpoch == sessionEpoch &&
      AwsBackupService.instance.wipeEpoch == wipeEpoch &&
      UserProfileService.cacheEpoch == profileEpoch;

  PaymentFailureReason _lastFailureReason = PaymentFailureReason.none;

  /// Reason recorded for the most recent failed purchase or restore attempt.
  PaymentFailureReason get lastFailureReason => _lastFailureReason;

  @visibleForTesting
  void setFailureReasonForTesting(PaymentFailureReason reason) {
    _lastFailureReason = reason;
  }

  /// Ensures RevenueCat is attributed to the user's canonical PostgreSQL UUID.
  Future<bool> _ensureRevenueCatAttribution() async {
    if (!AwsAuthService.instance.isSignedIn) {
      return true;
    }
    final canonicalUuid = await AwsAuthService.instance.ensureBackendUserUuid(
      allowOfflineOverride: true,
    );
    if (canonicalUuid == null) {
      _lastFailureReason = OfflineModeService.instance.isOfflineMode
          ? PaymentFailureReason.offlineMode
          : PaymentFailureReason.accountSyncRequired;
      debugPrint(
        '[PaymentService] Attribution blocked (${_lastFailureReason.name}): missing canonical backend UUID.',
      );
      return false;
    }
    try {
      if (await Purchases.isAnonymous) {
        await identifyUser(
          userId: canonicalUuid,
          email: AwsAuthService.instance.email,
        );
      }
    } catch (e) {
      debugPrint('[PaymentService] identifyUser check failed: $e');
    }
    return true;
  }

  /// Returns `true` when RevenueCat native SDK is configured with a non-placeholder key.
  Future<bool> ensureConfigured() async {
    if (!_isInitialized) {
      await initialize();
    }
    if (!_isInitialized) {
      return false;
    }
    try {
      return await Purchases.isConfigured;
    } catch (_) {
      return false;
    }
  }

  /// Fetches RevenueCat offerings only when the native SDK singleton is configured.
  Future<Offerings?> getOfferingsSafely() async {
    if (!await ensureConfigured()) {
      return null;
    }
    try {
      return await Purchases.getOfferings();
    } catch (e) {
      debugPrint('[PaymentService] getOfferingsSafely failed: $e');
      return null;
    }
  }

  /// Initializes the payment service SDK.
  Future<void> initialize() async {
    if (_isInitialized) return;

    try {
      String? resolvedKey;
      if (Platform.isIOS) {
        resolvedKey = ReleaseConfigGuard.resolveRevenueCatKey(
          key: _publicSdkKeyApple,
          isReleaseMode: true,
        );
      } else if (Platform.isAndroid) {
        resolvedKey = ReleaseConfigGuard.resolveRevenueCatKey(
          key: _publicSdkKeyGoogle,
          isReleaseMode: true,
        );
      }

      if (resolvedKey == null) {
        if (kDebugMode) {
          debugPrint(
            '[PaymentService] Skipping Purchases.configure (missing or placeholder RevenueCat key).',
          );
        }
        return;
      }

      // Configure logs only when a real SDK key is supplied.
      await Purchases.setLogLevel(kDebugMode ? LogLevel.debug : LogLevel.error);

      final configuration = PurchasesConfiguration(resolvedKey);
      await Purchases.configure(configuration);
      _isInitialized = await Purchases.isConfigured;
      if (kDebugMode) {
        debugPrint('[PaymentService] RevenueCat initialized: $_isInitialized');
      }
    } catch (e, st) {
      _isInitialized = false;
      debugPrint('[PaymentService] Initialization failed: $e');
      CrashReportingService.instance.recordError(
        e,
        st,
        reason: 'PaymentService initialization failed',
      );
    }
  }

  /// Associates RevenueCat SDK purchases and webhooks with the authenticated backend user ID.
  Future<void> identifyUser({required String userId, String? email}) async {
    final trimmedId = userId.trim();
    if (trimmedId.isEmpty || !(await ensureConfigured())) {
      return;
    }
    try {
      await Purchases.logIn(trimmedId);
      final trimmedEmail = email?.trim() ?? '';
      if (trimmedEmail.isNotEmpty) {
        await Purchases.setEmail(trimmedEmail);
      }
    } catch (e) {
      debugPrint('[PaymentService] identifyUser failed: $e');
    }
  }

  /// Resets the RevenueCat subscriber to anonymous on sign-out or account deletion.
  Future<void> logOutUser() async {
    resetSessionEpoch();
    if (!(await ensureConfigured())) {
      return;
    }
    try {
      if (!(await Purchases.isAnonymous)) {
        await Purchases.logOut();
      }
    } catch (e) {
      debugPrint('[PaymentService] logOutUser failed: $e');
    }
  }

  /// Verifies if the active user profile has a valid, active PRO or ELITE membership status.
  Future<bool> checkProStatus() async {
    final tier = await checkSubscriptionTier();
    return tier.isProOrHigher;
  }

  /// Verifies the active subscription tier from RevenueCat and synchronizes it with the local UserProfile.
  Future<SubscriptionTier> checkSubscriptionTier() async {
    final sessionEpoch = _sessionEpoch;
    final wipeEpoch = AwsBackupService.instance.wipeEpoch;
    final profileEpoch = UserProfileService.cacheEpoch;
    try {
      if (!await ensureConfigured()) {
        if (!_isEpochCurrent(
          sessionEpoch: sessionEpoch,
          wipeEpoch: wipeEpoch,
          profileEpoch: profileEpoch,
        )) {
          return SubscriptionTier.free;
        }
        final profile = await UserProfileService().getProfile();
        if (!_isEpochCurrent(
          sessionEpoch: sessionEpoch,
          wipeEpoch: wipeEpoch,
          profileEpoch: profileEpoch,
        )) {
          return SubscriptionTier.free;
        }
        return profile.tier;
      }

      final CustomerInfo customerInfo = await Purchases.getCustomerInfo();
      if (!_isEpochCurrent(
        sessionEpoch: sessionEpoch,
        wipeEpoch: wipeEpoch,
        profileEpoch: profileEpoch,
      )) {
        return SubscriptionTier.free;
      }

      SubscriptionTier tier = SubscriptionTier.free;
      if (customerInfo.entitlements.all[_entitlementEliteId]?.isActive ??
          false) {
        tier = SubscriptionTier.elite;
      } else if (customerInfo.entitlements.all[_entitlementProId]?.isActive ??
          false) {
        tier = SubscriptionTier.pro;
      } else if (customerInfo.entitlements.all[_entitlementPlusId]?.isActive ??
          false) {
        tier = SubscriptionTier.plus;
      }

      // Auto synchronize with user profile database service
      final userProfileService = UserProfileService();
      final profile = await userProfileService.getProfile();
      if (!_isEpochCurrent(
        sessionEpoch: sessionEpoch,
        wipeEpoch: wipeEpoch,
        profileEpoch: profileEpoch,
      )) {
        return SubscriptionTier.free;
      }
      if (profile.tier != tier) {
        await userProfileService.saveProfile(
          profile.copyWith(tier: tier),
          expectedEpoch: profileEpoch,
          expectedWipeEpoch: wipeEpoch,
        );
        if (!_isEpochCurrent(
          sessionEpoch: sessionEpoch,
          wipeEpoch: wipeEpoch,
          profileEpoch: profileEpoch,
        )) {
          return SubscriptionTier.free;
        }
        AwsBackupService.instance.scheduleSync(expectedWipeEpoch: wipeEpoch);
        debugPrint('[PaymentService] Synced subscription tier: $tier');
      }

      return tier;
    } catch (e) {
      debugPrint('[PaymentService] Error checking subscription tier: $e');
      if (!_isEpochCurrent(
        sessionEpoch: sessionEpoch,
        wipeEpoch: wipeEpoch,
        profileEpoch: profileEpoch,
      )) {
        return SubscriptionTier.free;
      }
      // Secure local database fallback in offline states
      try {
        final profile = await UserProfileService().getProfile();
        if (!_isEpochCurrent(
          sessionEpoch: sessionEpoch,
          wipeEpoch: wipeEpoch,
          profileEpoch: profileEpoch,
        )) {
          return SubscriptionTier.free;
        }
        return profile.tier;
      } catch (_) {
        return SubscriptionTier.free;
      }
    }
  }

  /// Purchases the subscription package for the given tier (monthly or yearly).
  Future<bool> purchaseTier(
    SubscriptionTier tier, {
    bool yearly = false,
  }) async {
    _lastFailureReason = PaymentFailureReason.none;
    final sessionEpoch = _sessionEpoch;
    final wipeEpoch = AwsBackupService.instance.wipeEpoch;
    final profileEpoch = UserProfileService.cacheEpoch;
    try {
      final configured = await ensureConfigured();
      if (!_isEpochCurrent(
        sessionEpoch: sessionEpoch,
        wipeEpoch: wipeEpoch,
        profileEpoch: profileEpoch,
      )) {
        return false;
      }

      if (configured && AwsAuthService.instance.isSignedIn) {
        if (!await _ensureRevenueCatAttribution()) {
          return false;
        }
        if (!_isEpochCurrent(
          sessionEpoch: sessionEpoch,
          wipeEpoch: wipeEpoch,
          profileEpoch: profileEpoch,
        )) {
          return false;
        }
      }

      String packageId;
      if (tier == SubscriptionTier.elite) {
        packageId = yearly ? 'elite_yearly' : 'elite_monthly';
      } else if (tier == SubscriptionTier.pro) {
        packageId = yearly ? 'pro_yearly' : 'pro_monthly';
      } else {
        packageId = yearly ? 'plus_yearly' : 'plus_monthly';
      }

      debugPrint('[PaymentService] Launching purchase flow for: $packageId');

      bool purchaseSucceeded = false;

      if (configured) {
        try {
          final Offerings offerings = await Purchases.getOfferings();
          if (offerings.current != null) {
            Package? package;

            // Find matching package identifier in offerings
            for (final pkg in offerings.current!.availablePackages) {
              if (pkg.identifier.toLowerCase().contains(packageId) ||
                  (yearly &&
                      pkg.packageType == PackageType.annual &&
                      pkg.identifier.toLowerCase().contains(tier.name)) ||
                  (!yearly &&
                      pkg.packageType == PackageType.monthly &&
                      pkg.identifier.toLowerCase().contains(tier.name))) {
                package = pkg;
                break;
              }
            }

            if (package != null) {
              final CustomerInfo customerInfo = await Purchases.purchasePackage(
                package,
              );
              final entitlementId = tier == SubscriptionTier.elite
                  ? _entitlementEliteId
                  : (tier == SubscriptionTier.pro
                        ? _entitlementProId
                        : _entitlementPlusId);
              final isActive =
                  customerInfo.entitlements.all[entitlementId]?.isActive ??
                  false;

              if (isActive) {
                purchaseSucceeded = true;
              }
            } else {
              debugPrint(
                '[PaymentService] Requested tier $packageId package not found.',
              );
            }
          } else {
            debugPrint('[PaymentService] Current offerings not active.');
          }
        } on PlatformException {
          rethrow;
        } catch (e) {
          debugPrint('[PaymentService] StoreKit/PlayBilling exception: $e');
        }
      }

      // Sandbox fallback for local developer testing when store products are not yet published
      if (!purchaseSucceeded && kDebugMode) {
        debugPrint(
          '[PaymentService] Sandbox simulated purchase activated for tier: $tier',
        );
        purchaseSucceeded = true;
      }

      if (purchaseSucceeded) {
        if (!_isEpochCurrent(
          sessionEpoch: sessionEpoch,
          wipeEpoch: wipeEpoch,
          profileEpoch: profileEpoch,
        )) {
          return false;
        }
        _lastFailureReason = PaymentFailureReason.none;
        debugPrint('[PaymentService] Purchase completed successfully: $tier');
        await _updateLocalUserSubscriptionTier(
          tier,
          expectedSessionEpoch: sessionEpoch,
          expectedWipeEpoch: wipeEpoch,
          expectedProfileEpoch: profileEpoch,
        );
        return _isEpochCurrent(
          sessionEpoch: sessionEpoch,
          wipeEpoch: wipeEpoch,
          profileEpoch: profileEpoch,
        );
      }

      if (_lastFailureReason == PaymentFailureReason.none) {
        _lastFailureReason = configured
            ? PaymentFailureReason.unknown
            : PaymentFailureReason.storeUnavailable;
      }
      return false;
    } on PlatformException catch (e, st) {
      final errorCode = PurchasesErrorHelper.getErrorCode(e);
      if (errorCode == PurchasesErrorCode.purchaseCancelledError) {
        _lastFailureReason = PaymentFailureReason.cancelled;
        debugPrint('[PaymentService] Purchase cancelled by athlete.');
      } else {
        _lastFailureReason = PaymentFailureReason.storeUnavailable;
        debugPrint(
          '[PaymentService] Platform purchase failed: ${e.message} (Code: $errorCode)',
        );
        CrashReportingService.instance.recordError(
          e,
          st,
          reason: 'Payment platform error (Code: $errorCode)',
          customContext: {'errorCode': errorCode.name, 'tier': tier.name},
        );
      }
      return false;
    } catch (e, st) {
      _lastFailureReason = PaymentFailureReason.unknown;
      debugPrint('[PaymentService] Unknown payment exception: $e');
      CrashReportingService.instance.recordError(
        e,
        st,
        reason: 'Payment unknown exception',
        customContext: {'tier': tier.name},
      );
      if (kDebugMode) {
        if (!_isEpochCurrent(
          sessionEpoch: sessionEpoch,
          wipeEpoch: wipeEpoch,
          profileEpoch: profileEpoch,
        )) {
          return false;
        }
        _lastFailureReason = PaymentFailureReason.none;
        await _updateLocalUserSubscriptionTier(
          tier,
          expectedSessionEpoch: sessionEpoch,
          expectedWipeEpoch: wipeEpoch,
          expectedProfileEpoch: profileEpoch,
        );
        return _isEpochCurrent(
          sessionEpoch: sessionEpoch,
          wipeEpoch: wipeEpoch,
          profileEpoch: profileEpoch,
        );
      }
      return false;
    }
  }

  /// Purchases a consumable package (e.g. Diamond Gem packs).
  Future<bool> purchaseGemPack({
    required String packIdentifier,
    required int gems,
    int bonusCredits = 0,
  }) async {
    final sessionEpoch = _sessionEpoch;
    final wipeEpoch = AwsBackupService.instance.wipeEpoch;
    final profileEpoch = UserProfileService.cacheEpoch;
    final wealthEpoch = AthleteWealthService.instance.stateEpoch;
    try {
      final configured = await ensureConfigured();
      if (!_isEpochCurrent(
            sessionEpoch: sessionEpoch,
            wipeEpoch: wipeEpoch,
            profileEpoch: profileEpoch,
          ) ||
          AthleteWealthService.instance.stateEpoch != wealthEpoch) {
        return false;
      }

      debugPrint('[PaymentService] Purchasing gem pack: $packIdentifier');
      bool purchaseSuccessful = false;

      if (configured) {
        try {
          final Offerings offerings = await Purchases.getOfferings();
          Package? package;
          if (offerings.current != null) {
            for (final pkg in offerings.current!.availablePackages) {
              if (pkg.identifier.toLowerCase().contains(
                packIdentifier.toLowerCase(),
              )) {
                package = pkg;
                break;
              }
            }
          }

          if (package != null) {
            await Purchases.purchasePackage(package);
            purchaseSuccessful = true;
          } else if (kDebugMode) {
            debugPrint(
              '[PaymentService] Sandbox store simulation for $packIdentifier',
            );
            purchaseSuccessful = true;
          }
        } catch (e) {
          if (kDebugMode) {
            debugPrint('[PaymentService] Gem purchase sandbox fallback: $e');
            purchaseSuccessful = true;
          }
        }
      } else if (kDebugMode) {
        debugPrint(
          '[PaymentService] Sandbox store simulation for $packIdentifier',
        );
        purchaseSuccessful = true;
      }

      if (purchaseSuccessful) {
        if (!_isEpochCurrent(
              sessionEpoch: sessionEpoch,
              wipeEpoch: wipeEpoch,
              profileEpoch: profileEpoch,
            ) ||
            AthleteWealthService.instance.stateEpoch != wealthEpoch) {
          return false;
        }
        await AthleteWealthService.instance.grantCurrencyBundle(
          gems: gems,
          credits: bonusCredits > 0 ? bonusCredits : 0,
          reason: 'IAP: $packIdentifier',
          expectedEpoch: wealthEpoch,
          expectedWipeEpoch: wipeEpoch,
        );
        return _isEpochCurrent(
              sessionEpoch: sessionEpoch,
              wipeEpoch: wipeEpoch,
              profileEpoch: profileEpoch,
            ) &&
            AthleteWealthService.instance.stateEpoch == wealthEpoch;
      }
      return false;
    } catch (e, st) {
      debugPrint('[PaymentService] Gem pack purchase exception: $e');
      CrashReportingService.instance.recordError(
        e,
        st,
        reason: 'purchaseGemPack failed',
        customContext: {'pack': packIdentifier, 'gems': gems.toString()},
      );
      return false;
    }
  }

  /// Purchases the limited-time Starter Pack (39 Kč / $1.99).
  /// Awards 150 gems, 35,000 EC, and 1 Streak Shield.
  Future<bool> purchaseStarterPack() async {
    if (AthleteWealthService.instance.isStarterPackClaimed) {
      debugPrint('[PaymentService] Starter pack already claimed.');
      return false;
    }

    final sessionEpoch = _sessionEpoch;
    final wipeEpoch = AwsBackupService.instance.wipeEpoch;
    final profileEpoch = UserProfileService.cacheEpoch;
    final wealthEpoch = AthleteWealthService.instance.stateEpoch;
    const packIdentifier = 'starter_pack_39';
    try {
      final configured = await ensureConfigured();
      if (!_isEpochCurrent(
            sessionEpoch: sessionEpoch,
            wipeEpoch: wipeEpoch,
            profileEpoch: profileEpoch,
          ) ||
          AthleteWealthService.instance.stateEpoch != wealthEpoch) {
        return false;
      }

      debugPrint('[PaymentService] Purchasing Starter Pack: $packIdentifier');
      bool purchaseSuccessful = false;

      if (configured) {
        try {
          final Offerings offerings = await Purchases.getOfferings();
          Package? package;
          if (offerings.current != null) {
            for (final pkg in offerings.current!.availablePackages) {
              if (pkg.identifier.toLowerCase().contains(packIdentifier) ||
                  pkg.storeProduct.identifier.toLowerCase().contains(
                    packIdentifier,
                  )) {
                package = pkg;
                break;
              }
            }
          }

          if (package != null) {
            await Purchases.purchasePackage(package);
            purchaseSuccessful = true;
          } else if (kDebugMode) {
            debugPrint('[PaymentService] Sandbox simulation for Starter Pack');
            purchaseSuccessful = true;
          }
        } catch (e) {
          if (kDebugMode) {
            debugPrint('[PaymentService] Starter pack sandbox fallback: $e');
            purchaseSuccessful = true;
          }
        }
      } else if (kDebugMode) {
        debugPrint('[PaymentService] Sandbox simulation for Starter Pack');
        purchaseSuccessful = true;
      }

      if (purchaseSuccessful) {
        if (!_isEpochCurrent(
              sessionEpoch: sessionEpoch,
              wipeEpoch: wipeEpoch,
              profileEpoch: profileEpoch,
            ) ||
            AthleteWealthService.instance.stateEpoch != wealthEpoch) {
          return false;
        }
        await AthleteWealthService.instance.claimStarterPack(
          expectedEpoch: wealthEpoch,
          expectedWipeEpoch: wipeEpoch,
        );
        return _isEpochCurrent(
              sessionEpoch: sessionEpoch,
              wipeEpoch: wipeEpoch,
              profileEpoch: profileEpoch,
            ) &&
            AthleteWealthService.instance.stateEpoch == wealthEpoch;
      }
      return false;
    } catch (e, st) {
      debugPrint('[PaymentService] Starter pack purchase failed: $e');
      CrashReportingService.instance.recordError(
        e,
        st,
        reason: 'purchaseStarterPack failed',
      );
      return false;
    }
  }

  /// Opens the native subscription management page in the App Store or Google Play Store.
  /// Complies with Apple Review Guideline 3.1.2 and Google Play Billing requirements.
  Future<void> openSubscriptionManagement() async {
    final String urlStr = Platform.isIOS
        ? 'https://apps.apple.com/account/subscriptions'
        : 'https://play.google.com/store/account/subscriptions';
    try {
      final uri = Uri.parse(urlStr);
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (e) {
      debugPrint('[PaymentService] Error opening subscriptions management: $e');
    }
  }

  /// Backward-compatible purchase call.
  Future<bool> purchasePro() async {
    return purchaseTier(SubscriptionTier.pro, yearly: false);
  }

  /// Restores past purchases (Required by App Store Connect Review Guidelines).
  Future<bool> restorePurchases() async {
    _lastFailureReason = PaymentFailureReason.none;
    final sessionEpoch = _sessionEpoch;
    final wipeEpoch = AwsBackupService.instance.wipeEpoch;
    final profileEpoch = UserProfileService.cacheEpoch;
    try {
      if (!await ensureConfigured()) {
        _lastFailureReason = PaymentFailureReason.storeUnavailable;
        return false;
      }
      if (!_isEpochCurrent(
        sessionEpoch: sessionEpoch,
        wipeEpoch: wipeEpoch,
        profileEpoch: profileEpoch,
      )) {
        return false;
      }

      if (AwsAuthService.instance.isSignedIn) {
        if (!await _ensureRevenueCatAttribution()) {
          return false;
        }
        if (!_isEpochCurrent(
          sessionEpoch: sessionEpoch,
          wipeEpoch: wipeEpoch,
          profileEpoch: profileEpoch,
        )) {
          return false;
        }
      }

      debugPrint('[PaymentService] Restoring past purchases...');
      final CustomerInfo customerInfo = await Purchases.restorePurchases();
      if (!_isEpochCurrent(
        sessionEpoch: sessionEpoch,
        wipeEpoch: wipeEpoch,
        profileEpoch: profileEpoch,
      )) {
        return false;
      }

      SubscriptionTier tier = SubscriptionTier.free;
      if (customerInfo.entitlements.all[_entitlementEliteId]?.isActive ??
          false) {
        tier = SubscriptionTier.elite;
      } else if (customerInfo.entitlements.all[_entitlementProId]?.isActive ??
          false) {
        tier = SubscriptionTier.pro;
      } else if (customerInfo.entitlements.all[_entitlementPlusId]?.isActive ??
          false) {
        tier = SubscriptionTier.plus;
      }

      await _updateLocalUserSubscriptionTier(
        tier,
        expectedSessionEpoch: sessionEpoch,
        expectedWipeEpoch: wipeEpoch,
        expectedProfileEpoch: profileEpoch,
      );
      return tier != SubscriptionTier.free &&
          _isEpochCurrent(
            sessionEpoch: sessionEpoch,
            wipeEpoch: wipeEpoch,
            profileEpoch: profileEpoch,
          );
    } catch (e, st) {
      _lastFailureReason = PaymentFailureReason.unknown;
      debugPrint('[PaymentService] Restore failed: $e');
      CrashReportingService.instance.recordError(
        e,
        st,
        reason: 'Payment restorePurchases failed',
      );
      return false;
    }
  }

  Future<void> _updateLocalUserSubscriptionTier(
    SubscriptionTier tier, {
    int? expectedSessionEpoch,
    int? expectedWipeEpoch,
    int? expectedProfileEpoch,
  }) async {
    final sessionEpoch = expectedSessionEpoch ?? _sessionEpoch;
    final wipeEpoch = expectedWipeEpoch ?? AwsBackupService.instance.wipeEpoch;
    final profileEpoch = expectedProfileEpoch ?? UserProfileService.cacheEpoch;
    if (!_isEpochCurrent(
      sessionEpoch: sessionEpoch,
      wipeEpoch: wipeEpoch,
      profileEpoch: profileEpoch,
    )) {
      return;
    }
    try {
      final userProfileService = UserProfileService();
      final profile = await userProfileService.getProfile();
      if (!_isEpochCurrent(
        sessionEpoch: sessionEpoch,
        wipeEpoch: wipeEpoch,
        profileEpoch: profileEpoch,
      )) {
        return;
      }
      await userProfileService.saveProfile(
        profile.copyWith(tier: tier),
        expectedEpoch: profileEpoch,
        expectedWipeEpoch: wipeEpoch,
      );
      if (!_isEpochCurrent(
        sessionEpoch: sessionEpoch,
        wipeEpoch: wipeEpoch,
        profileEpoch: profileEpoch,
      )) {
        return;
      }
      AwsBackupService.instance.scheduleSync(expectedWipeEpoch: wipeEpoch);
      debugPrint('[PaymentService] Database updated locally: tier = $tier');
    } catch (e) {
      debugPrint('[PaymentService] Database update failed: $e');
    }
  }
}
