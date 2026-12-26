import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import '../../localization/app_strings.dart';
import '../../models/user_profile.dart';
import '../../services/monetization/monetization_service.dart';
import '../../services/monetization/release_config_guard.dart';
import '../cyra/cyra_focusable_tap.dart';

/// Reusable banner ad widget that displays AdMob ads for Free athletes
/// and automatically collapses to 0 height (`SizedBox.shrink()`) for PLUS, PRO, and ELITE subscribers.
class AdBannerWidget extends StatefulWidget {
  final AdSize adSize;
  final bool showUpgradeCta;

  const AdBannerWidget({
    super.key,
    this.adSize = AdSize.banner,
    this.showUpgradeCta = true,
  });

  @override
  State<AdBannerWidget> createState() => _AdBannerWidgetState();
}

class _AdBannerWidgetState extends State<AdBannerWidget> {
  BannerAd? _bannerAd;
  bool _isLoaded = false;
  Timer? _retryTimer;

  static const String _androidTestUnitId = String.fromEnvironment(
    'ADMOB_ANDROID_BANNER_UNIT',
    defaultValue: 'ca-app-pub-3940256099942544/6300978111',
  );
  static const String _iosTestUnitId = String.fromEnvironment(
    'ADMOB_IOS_BANNER_UNIT',
    defaultValue: 'ca-app-pub-3940256099942544/2934735716',
  );

  String get _adUnitId {
    if (defaultTargetPlatform == TargetPlatform.android) {
      return _androidTestUnitId;
    } else if (defaultTargetPlatform == TargetPlatform.iOS) {
      return _iosTestUnitId;
    }
    return '';
  }

  @override
  void initState() {
    super.initState();
    _initBanner();
  }

  void _initBanner() {
    if (MonetizationService.instance.isAdFree) return;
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

    try {
      _bannerAd = BannerAd(
        adUnitId: resolvedUnitId,
        size: widget.adSize,
        request: const AdRequest(),
        listener: BannerAdListener(
          onAdLoaded: (ad) {
            if (mounted) {
              setState(() => _isLoaded = true);
              _retryTimer?.cancel();
            }
          },
          onAdFailedToLoad: (ad, error) {
            ad.dispose();
            _bannerAd = null;
            if (mounted) {
              setState(() => _isLoaded = false);
              // Auto retry loading ad after 20 seconds
              _retryTimer?.cancel();
              _retryTimer = Timer(const Duration(seconds: 20), () {
                if (mounted && !MonetizationService.instance.isAdFree) {
                  _initBanner();
                }
              });
            }
          },
        ),
      );

      _bannerAd?.load();
    } catch (_) {
      _isLoaded = false;
    }
  }

  @override
  void dispose() {
    _retryTimer?.cancel();
    _bannerAd?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder(
      valueListenable: MonetizationService.instance.subscriptionTierNotifier,
      builder: (context, tier, _) {
        // If user is PLUS, PRO, or ELITE, completely eliminate ad container
        if (MonetizationService.instance.isAdFree) {
          return const SizedBox.shrink();
        }

        if (!_isLoaded || _bannerAd == null) {
          return const SizedBox.shrink();
        }

        return Container(
          width: double.infinity,
          margin: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (widget.showUpgradeCta) _buildCtaHeader(context),
              SizedBox(
                width: widget.adSize.width.toDouble(),
                height: widget.adSize.height.toDouble(),
                child: AdWidget(ad: _bannerAd!),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildCtaHeader(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            '${'SPONSORED'.tr(context)} • ',
            style: const TextStyle(
              fontSize: 9,
              letterSpacing: 0.8,
              color: Color(0xFF52525B),
              fontWeight: FontWeight.bold,
            ),
          ),
          CyraFocusableTap(
            onTap: () => MonetizationService.instance.showPaywall(
              context,
              sourceFeature: 'banner_ad_cta',
              initialTier: SubscriptionTier.plus,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
              child: Text(
                'REMOVE ADS WITH PLUS'.tr(context),
                style: const TextStyle(
                  fontSize: 9,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFFAD1457),
                  letterSpacing: 0.8,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
