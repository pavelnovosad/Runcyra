import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import '../monetization/release_config_guard.dart';

class RewardedAdService {
  RewardedAdService._privateConstructor();

  static final RewardedAdService instance =
      RewardedAdService._privateConstructor();

  RewardedAd? _rewardedAd;
  bool _isLoading = false;

  // Official AdMob Test Unit IDs (supports secure environment injection at build-time)
  static const String _androidTestUnitId = String.fromEnvironment(
    'ADMOB_ANDROID_AD_UNIT',
    defaultValue: 'ca-app-pub-3940256099942544/5224354917',
  );
  static const String _iosTestUnitId = String.fromEnvironment(
    'ADMOB_IOS_AD_UNIT',
    defaultValue: 'ca-app-pub-3940256099942544/1712485313',
  );

  String get _adUnitId {
    if (defaultTargetPlatform == TargetPlatform.android) {
      return _androidTestUnitId;
    } else if (defaultTargetPlatform == TargetPlatform.iOS) {
      return _iosTestUnitId;
    }
    return '';
  }

  bool get isAdLoaded => _rewardedAd != null;

  /// Preload a rewarded ad asynchronously so it's ready when the user reaches their daily limit.
  Future<void> loadAd() async {
    if (_isLoading || _rewardedAd != null) return;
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
      await RewardedAd.load(
        adUnitId: resolvedUnitId,
        request: const AdRequest(),
        rewardedAdLoadCallback: RewardedAdLoadCallback(
          onAdLoaded: (ad) {
            _rewardedAd = ad;
            _isLoading = false;

            // Set callbacks
            _rewardedAd!.fullScreenContentCallback = FullScreenContentCallback(
              onAdDismissedFullScreenContent: (ad) {
                ad.dispose();
                _rewardedAd = null;
                loadAd(); // Preload next one
              },
              onAdFailedToShowFullScreenContent: (ad, error) {
                ad.dispose();
                _rewardedAd = null;
                loadAd(); // Preload next one
              },
            );
          },
          onAdFailedToLoad: (error) {
            _isLoading = false;
            _rewardedAd = null;
          },
        ),
      );
    } catch (_) {
      _isLoading = false;
      _rewardedAd = null;
    }
  }

  /// Shows the rewarded ad if loaded. Calls `onRewardEarned` if the ad is fully watched.
  /// If the real ad is not loaded or fails, returns `false`, signaling the UI to fallback
  /// to our gorgeous high-fidelity Simulated Ad sequence.
  Future<bool> showRewardedAd({required VoidCallback onRewardEarned}) async {
    if (_rewardedAd == null) {
      // Force trigger load for next attempt
      unawaited(loadAd());
      return false;
    }

    final completer = Completer<bool>();

    _rewardedAd!.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (ad) {
        ad.dispose();
        _rewardedAd = null;
        unawaited(loadAd()); // Preload the next one
        if (!completer.isCompleted) {
          completer.complete(false);
        }
      },
      onAdFailedToShowFullScreenContent: (ad, error) {
        ad.dispose();
        _rewardedAd = null;
        unawaited(loadAd());
        if (!completer.isCompleted) {
          completer.complete(false);
        }
      },
    );

    try {
      await _rewardedAd!.show(
        onUserEarnedReward: (adWithoutView, rewardItem) {
          onRewardEarned();
          if (!completer.isCompleted) {
            completer.complete(true);
          }
        },
      );
    } catch (_) {
      if (!completer.isCompleted) {
        completer.complete(false);
      }
    }

    return completer.future;
  }
}
