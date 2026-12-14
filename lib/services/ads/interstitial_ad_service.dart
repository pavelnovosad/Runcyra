import '../crash_reporting_service.dart';
import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import '../../models/user_profile.dart';
import '../monetization/monetization_service.dart';
import '../monetization/release_config_guard.dart';
import '../payment/payment_service.dart';

/// Service managing full-screen Interstitial Ads shown to free-tier athletes
/// between completed events or training activities, with smart frequency capping.
class InterstitialAdService {
  InterstitialAdService._internal();
  static final InterstitialAdService instance =
      InterstitialAdService._internal();

  InterstitialAd? _interstitialAd;
  bool _isLoading = false;
  DateTime? _lastShownTime;

  // Minimum duration between full-screen ads (90 seconds)
  static const Duration minimumIntervalBetweenAds = Duration(seconds: 90);

  // Official Google AdMob Interstitial Test Units
  static const String _androidTestUnitId = String.fromEnvironment(
    'ADMOB_ANDROID_INTERSTITIAL_UNIT',
    defaultValue: 'ca-app-pub-3940256099942544/1033173712',
  );
  static const String _iosTestUnitId = String.fromEnvironment(
    'ADMOB_IOS_INTERSTITIAL_UNIT',
    defaultValue: 'ca-app-pub-3940256099942544/4411468910',
  );

  String get _adUnitId {
    if (defaultTargetPlatform == TargetPlatform.android) {
      return _androidTestUnitId;
    } else if (defaultTargetPlatform == TargetPlatform.iOS) {
      return _iosTestUnitId;
    }
    return '';
  }

  bool get isAdLoaded => _interstitialAd != null;

  /// Preloads an interstitial ad asynchronously.
  Future<void> loadAd() async {
    if (_isLoading || _interstitialAd != null) return;
    if (kIsWeb ||
        (defaultTargetPlatform != TargetPlatform.android &&
            defaultTargetPlatform != TargetPlatform.iOS)) {
      return;
    }

    final resolvedUnitId = ReleaseConfigGuard.resolveAdUnitId(
      unitId: _adUnitId,
      isReleaseMode: kReleaseMode,
    );
    if (resolvedUnitId == null) return;

    _isLoading = true;

    try {
      await InterstitialAd.load(
        adUnitId: resolvedUnitId,
        request: const AdRequest(),
        adLoadCallback: InterstitialAdLoadCallback(
          onAdLoaded: (ad) {
            _interstitialAd = ad;
            _isLoading = false;

            _interstitialAd!.fullScreenContentCallback =
                FullScreenContentCallback(
                  onAdDismissedFullScreenContent: (ad) {
                    ad.dispose();
                    _interstitialAd = null;
                    unawaited(loadAd()); // Preload the next one
                  },
                  onAdFailedToShowFullScreenContent: (ad, error) {
                    ad.dispose();
                    _interstitialAd = null;
                    unawaited(loadAd());
                  },
                );
          },
          onAdFailedToLoad: (error) {
            _isLoading = false;
            _interstitialAd = null;
            debugPrint('[InterstitialAdService] Failed to load: $error');
          },
        ),
      );
    } catch (e) {
      _isLoading = false;
      _interstitialAd = null;
    }
  }

  /// Attempts to display an interstitial ad if:
  /// 1. Athlete is on the Free tier.
  /// 2. Enough time has elapsed since the last ad (frequency capping).
  /// 3. An ad is preloaded.
  ///
  /// Returns `true` if an ad was displayed, `false` otherwise.
  Future<bool> showIfEligible({
    required String triggerName,
    BuildContext? context,
  }) async {
    // 1. Check subscription tier
    try {
      if (MonetizationService.instance.isAdFree) {
        debugPrint(
          '[InterstitialAdService] Ad skipped: athlete is ad-free ($triggerName)',
        );
        return false;
      }
      final tier = await PaymentService.instance.checkSubscriptionTier();
      if (tier != SubscriptionTier.free) {
        debugPrint(
          '[InterstitialAdService] Ad skipped: athlete is PLUS/PRO ($triggerName)',
        );
        return false;
      }
    } catch (e, st) {
      unawaited(
        CrashReportingService.instance.recordError(
          e,
          st,
          reason: 'interstitial_ad_service_error',
        ),
      );
      return false;
    }

    // 2. Frequency capping check
    final now = DateTime.now();
    if (_lastShownTime != null &&
        now.difference(_lastShownTime!) < minimumIntervalBetweenAds) {
      debugPrint(
        '[InterstitialAdService] Ad suppressed by frequency cap ($triggerName)',
      );
      return false;
    }

    // 3. Check loaded ad
    if (_interstitialAd == null) {
      unawaited(loadAd());
      return false;
    }

    final completer = Completer<bool>();
    final adToShow = _interstitialAd!;

    adToShow.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (ad) {
        ad.dispose();
        _interstitialAd = null;
        _lastShownTime = DateTime.now();
        unawaited(loadAd());
        if (!completer.isCompleted) completer.complete(true);
      },
      onAdFailedToShowFullScreenContent: (ad, error) {
        ad.dispose();
        _interstitialAd = null;
        unawaited(loadAd());
        if (!completer.isCompleted) completer.complete(false);
      },
    );

    try {
      await adToShow.show();
    } catch (e) {
      if (!completer.isCompleted) completer.complete(false);
    }

    return completer.future;
  }
}
