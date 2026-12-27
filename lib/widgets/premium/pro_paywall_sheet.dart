import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:purchases_flutter/purchases_flutter.dart';
import '../../services/aws/aws_auth_service.dart';
import '../../services/haptic_service.dart';
import '../../services/monetization/monetization_service.dart';
import '../../services/offline/offline_mode_service.dart';
import '../../services/payment/payment_service.dart';
import '../../models/user_profile.dart';
import '../../theme/app_typography.dart';
import '../../theme/app_theme.dart';
import '../../localization/app_strings.dart';
import '../cyra/cyra_focusable_tap.dart';

class ProPaywallSheet extends StatefulWidget {
  const ProPaywallSheet({
    super.key,
    required this.onPurchaseCompleted,
    this.sourceFeature,
    this.initialTier,
  });

  final VoidCallback onPurchaseCompleted;
  final String? sourceFeature;
  final SubscriptionTier? initialTier;

  @override
  State<ProPaywallSheet> createState() => _ProPaywallSheetState();
}

class _ProPaywallSheetState extends State<ProPaywallSheet> {
  bool _isPurchasing = false;
  late SubscriptionTier _selectedTier;
  bool _isYearly = true; // Default to Annual subscription for better value
  bool _isLoadingOfferings = true;
  bool _offeringsLoadFailed = false;
  String? _currencyCode;

  IntroductoryPrice? _plusMonthlyIntro;
  IntroductoryPrice? _plusYearlyIntro;
  IntroductoryPrice? _proMonthlyIntro;
  IntroductoryPrice? _proYearlyIntro;
  IntroductoryPrice? _eliteMonthlyIntro;
  IntroductoryPrice? _eliteYearlyIntro;

  String? _plusMonthlyPrice;
  String? _plusYearlyPrice;
  String? _proMonthlyPrice;
  String? _proYearlyPrice;
  String? _eliteMonthlyPrice;
  String? _eliteYearlyPrice;

  double? _plusMonthlyValue;
  double? _plusYearlyValue;
  double? _proMonthlyValue;
  double? _proYearlyValue;
  double? _eliteMonthlyValue;
  double? _eliteYearlyValue;

  int? get _yearlySavingsPercent {
    final (double? monthly, double? yearly) = switch (_selectedTier) {
      SubscriptionTier.elite => (_eliteMonthlyValue, _eliteYearlyValue),
      SubscriptionTier.pro => (_proMonthlyValue, _proYearlyValue),
      _ => (_plusMonthlyValue, _plusYearlyValue),
    };
    if (monthly == null || yearly == null || monthly <= 0 || yearly <= 0) {
      return null;
    }
    final annualized = monthly * 12.0;
    final pct = ((1.0 - (yearly / annualized)) * 100.0).round();
    if (pct < 5 || pct > 95) return null;
    return pct;
  }

  List<Map<String, String>>? _plusFeaturesOverride;
  List<Map<String, String>>? _proFeaturesOverride;
  List<Map<String, String>>? _eliteFeaturesOverride;

  List<Map<String, String>> _localizedDefaultFeatures(
    BuildContext context,
    SubscriptionTier tier,
  ) {
    switch (tier) {
      case SubscriptionTier.plus:
      case SubscriptionTier.free:
        return [
          {
            'title': 'Ad-free experience'.tr(context),
            'desc':
                'Removes all AdMob banners, interstitials, and sponsored video placements.'
                    .tr(context),
          },
          {
            'title': 'Double Sync & XP Boost'.tr(context),
            'desc':
                'Double recovery speed and Energy Coins from calories burned in real training.'
                    .tr(context),
          },
          {
            'title': 'Weather & Unlimited Logging'.tr(context),
            'desc':
                'Live meteorological insights for every workout without daily limits.'
                    .tr(context),
          },
        ];
      case SubscriptionTier.pro:
        return [
          {
            'title': 'Advanced training metrics'.tr(context),
            'desc':
                'Pace zones, VO2max estimates, recovery readiness, and detailed load analysis.'
                    .tr(context),
          },
          {
            'title': 'Satellite & terrain maps'.tr(context),
            'desc':
                'Satellite imagery, topographic layers, and a personal heatmap of all your runs.'
                    .tr(context),
          },
          {
            'title': 'Widget Studio Pro'.tr(context),
            'desc':
                'Create and export high-resolution 9:16 run infographics for social sharing.'
                    .tr(context),
          },
          {
            'title': 'All PLUS benefits included'.tr(context),
            'desc':
                'Zero ads, XP boost, and unlimited workout logging without restrictions.'
                    .tr(context),
          },
        ];
      case SubscriptionTier.elite:
        return [
          {
            'title': 'All PRO & PLUS benefits included'.tr(context),
            'desc':
                'Complete ad-free experience, satellite maps, Widget Studio, and XP boosters.'
                    .tr(context),
          },
          {
            'title': 'Bioenergetics & Lactate Models'.tr(context),
            'desc':
                'Peronnet-Thibault metabolic curves, anaerobic capacity, and race predictions.'
                    .tr(context),
          },
          {
            'title': 'VIP Olympic Gold Status'.tr(context),
            'desc':
                'Gold leaderboard styling and an exclusive champion badge on your profile.'
                    .tr(context),
          },
          {
            'title': 'Monthly Diamonds & Coins Grant'.tr(context),
            'desc':
                '500 diamonds + 50,000 Energy Coins every month to unlock premium gear.'
                    .tr(context),
          },
        ];
    }
  }

  String? get _selectedPriceString => switch (_selectedTier) {
    SubscriptionTier.elite =>
      _isYearly ? _eliteYearlyPrice : _eliteMonthlyPrice,
    SubscriptionTier.pro => _isYearly ? _proYearlyPrice : _proMonthlyPrice,
    _ => _isYearly ? _plusYearlyPrice : _plusMonthlyPrice,
  };

  IntroductoryPrice? get _selectedIntroductoryPrice => switch (_selectedTier) {
    SubscriptionTier.elite =>
      _isYearly ? _eliteYearlyIntro : _eliteMonthlyIntro,
    SubscriptionTier.pro => _isYearly ? _proYearlyIntro : _proMonthlyIntro,
    _ => _isYearly ? _plusYearlyIntro : _plusMonthlyIntro,
  };

  bool get _hasSelectedPrice => _selectedPriceString != null;

  bool get _canCheckout =>
      !_isPurchasing &&
      !_isLoadingOfferings &&
      !_offeringsLoadFailed &&
      _hasSelectedPrice;

  @override
  void initState() {
    super.initState();
    _selectedTier = widget.initialTier ?? SubscriptionTier.pro;
    _loadRevenueCatOfferings(fromInit: true);
  }

  Future<void> _loadRevenueCatOfferings({bool fromInit = false}) async {
    if (!fromInit && mounted) {
      setState(() {
        _isLoadingOfferings = true;
        _offeringsLoadFailed = false;
      });
    }
    try {
      final offerings = await MonetizationService.instance.getOfferingsSafely();
      final currentOffering = offerings?.current;
      if (currentOffering != null &&
          currentOffering.availablePackages.isNotEmpty) {
        for (final package in currentOffering.availablePackages) {
          final priceStr = package.storeProduct.priceString;
          final priceVal = package.storeProduct.price;
          final intro = package.storeProduct.introductoryPrice;
          _currencyCode ??= package.storeProduct.currencyCode;
          final id = package.identifier.toLowerCase();

          if (id.contains('elite_monthly') ||
              (package.packageType == PackageType.monthly &&
                  id.contains('elite'))) {
            _eliteMonthlyPrice = priceStr;
            _eliteMonthlyValue = priceVal;
            _eliteMonthlyIntro = intro;
          } else if (id.contains('elite_yearly') ||
              (package.packageType == PackageType.annual &&
                  id.contains('elite'))) {
            _eliteYearlyPrice = priceStr;
            _eliteYearlyValue = priceVal;
            _eliteYearlyIntro = intro;
          } else if (id.contains('pro_monthly') ||
              (package.packageType == PackageType.monthly &&
                  id.contains('pro'))) {
            _proMonthlyPrice = priceStr;
            _proMonthlyValue = priceVal;
            _proMonthlyIntro = intro;
          } else if (id.contains('pro_yearly') ||
              (package.packageType == PackageType.annual &&
                  id.contains('pro'))) {
            _proYearlyPrice = priceStr;
            _proYearlyValue = priceVal;
            _proYearlyIntro = intro;
          } else if (id.contains('plus_monthly') ||
              (package.packageType == PackageType.monthly &&
                  id.contains('plus'))) {
            _plusMonthlyPrice = priceStr;
            _plusMonthlyValue = priceVal;
            _plusMonthlyIntro = intro;
          } else if (id.contains('plus_yearly') ||
              (package.packageType == PackageType.annual &&
                  id.contains('plus'))) {
            _plusYearlyPrice = priceStr;
            _plusYearlyValue = priceVal;
            _plusYearlyIntro = intro;
          }
        }

        final metadata = currentOffering.metadata;
        if (metadata.containsKey('plus_features')) {
          final rawPlus = metadata['plus_features'];
          if (rawPlus is List) {
            _plusFeaturesOverride = rawPlus
                .map((f) => Map<String, String>.from(f as Map))
                .toList();
          }
        }
        if (metadata.containsKey('pro_features')) {
          final rawPro = metadata['pro_features'];
          if (rawPro is List) {
            _proFeaturesOverride = rawPro
                .map((f) => Map<String, String>.from(f as Map))
                .toList();
          }
        }
        if (metadata.containsKey('elite_features')) {
          final rawElite = metadata['elite_features'];
          if (rawElite is List) {
            _eliteFeaturesOverride = rawElite
                .map((f) => Map<String, String>.from(f as Map))
                .toList();
          }
        }
      } else {
        _offeringsLoadFailed = true;
      }
    } catch (e) {
      _offeringsLoadFailed = true;
      debugPrint('[ProPaywallSheet] Failed to load dynamic offerings: $e');
    } finally {
      if (mounted) {
        setState(() => _isLoadingOfferings = false);
      }
    }
  }

  final Color _proColor =
      AppTheme.trackOrange; // Single signature Swiss Athletic accent
  final Color _plusColor = const Color(0xFFD1D1D6); // Clean Silver
  final Color _eliteColor = Colors.white; // Pure Contrast White
  final Color _darkBgColor = AppTheme.shellBackground; // Pure OLED Canvas

  Color get _activeOnColor =>
      _activeColor == AppTheme.trackOrange ? Colors.white : Colors.black;

  Color get _activeColor {
    switch (_selectedTier) {
      case SubscriptionTier.elite:
        return _eliteColor;
      case SubscriptionTier.pro:
        return _proColor;
      case SubscriptionTier.plus:
      case SubscriptionTier.free:
        return _plusColor;
    }
  }

  Future<void> _handlePurchase() async {
    if (!_canCheckout) return;

    await HapticService.light();
    setState(() => _isPurchasing = true);

    try {
      final success = await MonetizationService.instance.purchaseTier(
        _selectedTier,
        yearly: _isYearly,
      );

      if (success) {
        widget.onPurchaseCompleted();
        if (mounted) {
          Navigator.of(context).pop();
          _showWelcomeDialog();
        }
      } else {
        if (mounted) {
          _showPaymentFailureSnackBar(isRestore: false);
        }
      }
    } finally {
      if (mounted) {
        setState(() => _isPurchasing = false);
      }
    }
  }

  Future<void> _handleRestore() async {
    await HapticService.light();
    setState(() => _isPurchasing = true);

    try {
      final success = await MonetizationService.instance.restorePurchases();
      if (success) {
        final restoredTier = MonetizationService.instance.currentTier;
        widget.onPurchaseCompleted();
        if (mounted) {
          Navigator.of(context).pop();
          _showWelcomeDialog(tierOverride: restoredTier);
        }
      } else {
        if (mounted) {
          _showPaymentFailureSnackBar(isRestore: true);
        }
      }
    } finally {
      if (mounted) {
        setState(() => _isPurchasing = false);
      }
    }
  }

  void _showPaymentFailureSnackBar({required bool isRestore}) {
    final reason = MonetizationService.instance.lastFailureReason;
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();

    switch (reason) {
      case PaymentFailureReason.offlineMode:
        final message = isRestore
            ? 'Disable Offline Mode to verify your account before restoring purchases.'
                  .tr(context)
            : 'Disable Offline Mode to verify your account before subscribing.'
                  .tr(context);
        messenger.showSnackBar(
          SnackBar(
            content: Text(message),
            backgroundColor: Colors.orangeAccent,
            duration: const Duration(days: 1),
            showCloseIcon: true,
            action: SnackBarAction(
              label: 'Go Online & Retry'.tr(context),
              textColor: Colors.black,
              onPressed: () {
                OfflineModeService.instance.setOfflineMode(false).then((_) {
                  if (!mounted) return;
                  if (isRestore) {
                    _handleRestore();
                  } else {
                    _handlePurchase();
                  }
                });
              },
            ),
          ),
        );
        return;

      case PaymentFailureReason.accountSyncRequired:
        final message = isRestore
            ? 'Account verification expired. Re-verify your sign-in to restore purchases.'
                  .tr(context)
            : 'Account verification expired. Re-verify your sign-in to complete the subscription.'
                  .tr(context);
        messenger.showSnackBar(
          SnackBar(
            content: Text(message),
            backgroundColor: Colors.orangeAccent,
            duration: const Duration(days: 1),
            showCloseIcon: true,
            action: SnackBarAction(
              label: 'Re-verify'.tr(context),
              textColor: Colors.black,
              onPressed: () async {
                try {
                  final auth = AwsAuthService.instance;
                  if (auth.authProvider == 'apple') {
                    await auth.signInWithApple();
                  } else {
                    await auth.signInWithGoogle();
                  }
                  if (!mounted) return;
                  if (isRestore) {
                    await _handleRestore();
                  } else {
                    await _handlePurchase();
                  }
                } catch (e) {
                  debugPrint('[ProPaywallSheet] Re-verify failed: $e');
                  if (!mounted) return;
                  messenger.showSnackBar(
                    SnackBar(
                      content: Text(
                        'Verification failed. Please try again.'.tr(context),
                      ),
                      backgroundColor: Colors.redAccent,
                    ),
                  );
                }
              },
            ),
          ),
        );
        return;

      case PaymentFailureReason.cancelled:
        messenger.showSnackBar(
          SnackBar(
            content: Text('Purchase was cancelled.'.tr(context)),
            backgroundColor: Colors.blueGrey,
          ),
        );
        return;

      case PaymentFailureReason.storeUnavailable:
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              'Store unavailable. Please try again later.'.tr(context),
            ),
            backgroundColor: Colors.redAccent,
          ),
        );
        return;

      case PaymentFailureReason.unknown:
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              isRestore
                  ? 'Store unavailable. Please try again later.'.tr(context)
                  : 'Purchase failed or was cancelled. Please try again.'.tr(
                      context,
                    ),
            ),
            backgroundColor: Colors.redAccent,
          ),
        );
        return;

      case PaymentFailureReason.none:
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              isRestore
                  ? 'No previous purchases found to restore.'.tr(context)
                  : 'Store unavailable. Please try again later.'.tr(context),
            ),
            backgroundColor: isRestore ? Colors.blueAccent : Colors.redAccent,
          ),
        );
        return;
    }
  }

  void _showWelcomeDialog({SubscriptionTier? tierOverride}) {
    final effectiveTier = tierOverride ?? _selectedTier;
    final Color tierColor = switch (effectiveTier) {
      SubscriptionTier.elite => _eliteColor,
      SubscriptionTier.pro => _proColor,
      SubscriptionTier.plus || SubscriptionTier.free => _plusColor,
    };
    String tierName;
    String descText;
    switch (effectiveTier) {
      case SubscriptionTier.elite:
        tierName = 'ELITE VIP';
        descText =
            'Welcome to the top! Your Runcyra ELITE account is now active. Enjoy bioenergetic models, your VIP badge, and monthly diamonds.'
                .tr(context);
        break;
      case SubscriptionTier.pro:
        tierName = 'PRO';
        descText =
            'Your Runcyra PRO account is now active! Enjoy advanced training metrics, premium maps, and Widget Studio.'
                .tr(context);
        break;
      case SubscriptionTier.plus:
      case SubscriptionTier.free:
        tierName = 'PLUS';
        descText =
            'Your Runcyra PLUS account is now active! Enjoy a completely ad-free experience with a 2x XP boost.'
                .tr(context);
        break;
    }

    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: const Color(0xFF141416),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
            side: BorderSide(
              color: tierColor.withValues(alpha: 0.3),
              width: 1.5,
            ),
          ),
          title: Row(
            children: <Widget>[
              Icon(Icons.stars, color: tierColor, size: 28),
              const SizedBox(width: 12),
              Expanded(
                child: Semantics(
                  header: true,
                  headingLevel: 2,
                  child: Text(
                    'Welcome to {tier}!'.trWith({
                      'tier': tierName,
                    }, dialogContext),
                    style: TextStyle(
                      color: tierColor,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ),
            ],
          ),
          content: Text(
            descText,
            style: const TextStyle(color: Colors.white70, height: 1.4),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: Text(
                'START RUNNING'.tr(dialogContext),
                style: TextStyle(color: tierColor, fontWeight: FontWeight.w900),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildTierTab(
    SubscriptionTier tier,
    String label,
    Color color, {
    bool isRecommended = false,
  }) {
    final isSelected = _selectedTier == tier;
    return Expanded(
      child: CyraFocusableTap(
        semanticRole: SemanticsRole.tab,
        selected: isSelected,
        inMutuallyExclusiveGroup: true,
        onTap: () {
          HapticService.selection();
          setState(() => _selectedTier = tier);
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 4),
          decoration: BoxDecoration(
            color: isSelected
                ? color.withValues(alpha: 0.18)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isSelected
                  ? color.withValues(alpha: 0.5)
                  : Colors.transparent,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (isRecommended) ...[
                Container(
                  width: 6,
                  height: 6,
                  margin: const EdgeInsets.only(right: 5),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: isSelected ? color : color.withValues(alpha: 0.65),
                  ),
                ),
              ],
              Flexible(
                child: Text(
                  label,
                  style: TextStyle(
                    color: isSelected ? color : Colors.white60,
                    fontWeight: FontWeight.w800,
                    fontSize: 12.5,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _effectiveMonthlyBreakdown(BuildContext context) {
    final yearlyVal = switch (_selectedTier) {
      SubscriptionTier.elite => _eliteYearlyValue,
      SubscriptionTier.pro => _proYearlyValue,
      _ => _plusYearlyValue,
    };
    if (yearlyVal != null && yearlyVal > 0) {
      final monthlyEq = (yearlyVal / 12.0).toStringAsFixed(2);
      final currency = _currencyCode?.isNotEmpty == true
          ? ' $_currencyCode'
          : '';
      return '$monthlyEq$currency / ${'month'.tr(context)} • ${'Billed annually'.tr(context)}';
    }
    return 'Billed annually'.tr(context);
  }

  Widget _buildActivationTimeline(BuildContext context) {
    final steps = [
      (
        icon: Icons.bolt_rounded,
        title: 'Today'.tr(context),
        subtitle: 'Instant access to every feature in your selected plan.'.tr(
          context,
        ),
      ),
      (
        icon: Icons.notifications_active_outlined,
        title: 'Anytime'.tr(context),
        subtitle: 'Cancel in two taps with no commitments or hidden fees.'.tr(
          context,
        ),
      ),
      (
        icon: Icons.verified_user_outlined,
        title: 'Risk-free'.tr(context),
        subtitle: defaultTargetPlatform == TargetPlatform.iOS
            ? 'Full subscription control directly in the App Store.'.tr(context)
            : 'Full subscription control directly in Google Play.'.tr(context),
      ),
    ];

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.shellSurface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppTheme.shellBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'HOW ACTIVATION WORKS'.tr(context),
            style: AppType.eyebrow(
              color: AppTheme.shellMuted,
            ).copyWith(fontSize: 10.5, letterSpacing: 1.4),
          ),
          const SizedBox(height: 12),
          for (var i = 0; i < steps.length; i++) ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Column(
                  children: [
                    Container(
                      width: 26,
                      height: 26,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: i == 0
                            ? _activeColor.withValues(alpha: 0.2)
                            : Colors.white.withValues(alpha: 0.06),
                        border: Border.all(
                          color: i == 0
                              ? _activeColor.withValues(alpha: 0.6)
                              : AppTheme.shellBorder,
                        ),
                      ),
                      child: Icon(
                        steps[i].icon,
                        size: 14,
                        color: i == 0 ? _activeColor : Colors.white70,
                      ),
                    ),
                    if (i < steps.length - 1)
                      Container(
                        width: 1,
                        height: 18,
                        margin: const EdgeInsets.symmetric(vertical: 3),
                        color: Colors.white.withValues(alpha: 0.12),
                      ),
                  ],
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          steps[i].title,
                          style: TextStyle(
                            color: i == 0 ? _activeColor : Colors.white,
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          steps[i].subtitle,
                          style: const TextStyle(
                            color: Colors.white60,
                            fontSize: 12,
                            height: 1.3,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _launchUrlHelper(String urlStr) async {
    try {
      final uri = Uri.parse(urlStr);
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Could not open the link.'.tr(context)),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return FractionallySizedBox(
      heightFactor: 0.92,
      child: ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
        child: Container(
          decoration: BoxDecoration(
            color: _darkBgColor.withValues(alpha: 0.90),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
            border: Border(
              top: BorderSide(
                color: _activeColor.withValues(alpha: 0.25),
                width: 1.5,
              ),
            ),
          ),
          child: Stack(
            children: <Widget>[
              ExcludeFocus(
                excluding: _isPurchasing,
                child: ExcludeSemantics(
                  excluding: _isPurchasing,
                  child: IgnorePointer(
                    ignoring: _isPurchasing,
                    child: Column(
                      children: <Widget>[
                        const SizedBox(height: 12),
                        Container(
                          width: 52,
                          height: 5,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 8, 12, 4),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              TextButton(
                                onPressed: _handleRestore,
                                child: Text(
                                  'Restore'.tr(context),
                                  style: const TextStyle(
                                    color: Colors.white60,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              Semantics(
                                button: true,
                                label: 'Close'.tr(context),
                                child: IconButton(
                                  onPressed: () {
                                    HapticService.light();
                                    Navigator.of(context).pop();
                                  },
                                  constraints: const BoxConstraints(
                                    minWidth: 44,
                                    minHeight: 44,
                                  ),
                                  icon: Container(
                                    width: 32,
                                    height: 32,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: Colors.white.withValues(
                                        alpha: 0.08,
                                      ),
                                      border: Border.all(
                                        color: AppTheme.shellBorder,
                                      ),
                                    ),
                                    child: const Icon(
                                      Icons.close_rounded,
                                      color: Colors.white70,
                                      size: 18,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Expanded(
                          child: ListView(
                            padding: const EdgeInsets.fromLTRB(24, 4, 24, 24),
                            children: <Widget>[
                              // Tier Selector Tabs (3 Tiers: PLUS, PRO, ELITE)
                              Container(
                                padding: const EdgeInsets.all(4),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.05),
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(
                                    color: AppTheme.shellBorder,
                                  ),
                                ),
                                child: Semantics(
                                  role: SemanticsRole.tabBar,
                                  container: true,
                                  explicitChildNodes: true,
                                  child: Row(
                                    children: <Widget>[
                                      _buildTierTab(
                                        SubscriptionTier.plus,
                                        'Runcyra PLUS'.tr(),
                                        _plusColor,
                                      ),
                                      const SizedBox(width: 6),
                                      _buildTierTab(
                                        SubscriptionTier.pro,
                                        'Runcyra PRO'.tr(),
                                        _proColor,
                                        isRecommended: true,
                                      ),
                                      const SizedBox(width: 6),
                                      _buildTierTab(
                                        SubscriptionTier.elite,
                                        'Runcyra ELITE'.tr(),
                                        _eliteColor,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(height: 24),
                              Text(
                                _selectedTier == SubscriptionTier.elite
                                    ? 'Absolute athletic peak'.tr(context)
                                    : (_selectedTier == SubscriptionTier.pro
                                          ? 'Step up to elite'.tr(context)
                                          : 'Run without distractions'.tr(
                                              context,
                                            )),
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: _activeColor,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: 1.5,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Semantics(
                                header: true,
                                headingLevel: 2,
                                child: Text(
                                  _selectedTier == SubscriptionTier.elite
                                      ? 'Runcyra ELITE'.tr(context)
                                      : (_selectedTier == SubscriptionTier.pro
                                            ? 'Runcyra PRO'.tr(context)
                                            : 'Runcyra PLUS'.tr(context)),
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 36,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: -0.5,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                _selectedTier == SubscriptionTier.elite
                                    ? 'Exclusive VIP access with bioenergetic analysis, lactate models, and monthly diamonds.'
                                          .tr(context)
                                    : (_selectedTier == SubscriptionTier.pro
                                          ? 'Unlock complete scientific training, premium maps, and unlimited widgets.'
                                                .tr(context)
                                          : 'Remove ads and earn XP boosts for every kilometer burned.'
                                                .tr(context)),
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: Colors.white60,
                                  height: 1.4,
                                  fontSize: 14,
                                ),
                              ),
                              const SizedBox(height: 32),

                              // Dynamic Features List based on tier
                              ...(_selectedTier == SubscriptionTier.elite
                                      ? (_eliteFeaturesOverride ??
                                            _localizedDefaultFeatures(
                                              context,
                                              SubscriptionTier.elite,
                                            ))
                                      : (_selectedTier == SubscriptionTier.pro
                                            ? (_proFeaturesOverride ??
                                                  _localizedDefaultFeatures(
                                                    context,
                                                    SubscriptionTier.pro,
                                                  ))
                                            : (_plusFeaturesOverride ??
                                                  _localizedDefaultFeatures(
                                                    context,
                                                    SubscriptionTier.plus,
                                                  ))))
                                  .map((feat) {
                                    IconData icon = Icons.star;
                                    final title = feat['title'] ?? '';
                                    final lowerTitle = title.toLowerCase();
                                    if (lowerTitle.contains('bio') ||
                                        lowerTitle.contains('lactate') ||
                                        lowerTitle.contains('laktát')) {
                                      icon = Icons.biotech_rounded;
                                    } else if (lowerTitle.contains('vip') ||
                                        lowerTitle.contains('gold') ||
                                        lowerTitle.contains('zlatý') ||
                                        lowerTitle.contains('olympic') ||
                                        lowerTitle.contains('olympijský')) {
                                      icon = Icons.workspace_premium_rounded;
                                    } else if (lowerTitle.contains('diamond') ||
                                        lowerTitle.contains('coin') ||
                                        lowerTitle.contains('diamant') ||
                                        lowerTitle.contains('mincí') ||
                                        lowerTitle.contains('zdrojů')) {
                                      icon = Icons.diamond_rounded;
                                    } else if (lowerTitle.contains('metric') ||
                                        lowerTitle.contains('metriky') ||
                                        lowerTitle.contains('coach') ||
                                        lowerTitle.contains('trenér')) {
                                      icon = Icons.speed_rounded;
                                    } else if (lowerTitle.contains('map') ||
                                        lowerTitle.contains('mapy')) {
                                      icon = Icons.map_outlined;
                                    } else if (lowerTitle.contains('ad-free') ||
                                        lowerTitle.contains('bez reklam') ||
                                        lowerTitle.contains('reklam')) {
                                      icon = Icons.block;
                                    } else if (lowerTitle.contains('xp') ||
                                        lowerTitle.contains('boost')) {
                                      icon = Icons.bolt;
                                    } else if (lowerTitle.contains('widget')) {
                                      icon = Icons.palette;
                                    } else if (lowerTitle.contains('weather') ||
                                        lowerTitle.contains('počasí')) {
                                      icon = Icons.cloud_outlined;
                                    }

                                    return _buildFeatureRow(
                                      icon,
                                      title,
                                      feat['desc'] ?? feat['description'] ?? '',
                                    );
                                  }),
                              const SizedBox(height: 24),

                              // Monthly vs Annual Toggle
                              Center(
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                    vertical: 8,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.05),
                                    borderRadius: BorderRadius.circular(30),
                                  ),
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: <Widget>[
                                        CyraFocusableTap(
                                          onTap: () {
                                            HapticService.selection();
                                            setState(() => _isYearly = false);
                                          },
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 16,
                                              vertical: 6,
                                            ),
                                            decoration: BoxDecoration(
                                              color: !_isYearly
                                                  ? _activeColor
                                                  : Colors.transparent,
                                              borderRadius:
                                                  BorderRadius.circular(20),
                                            ),
                                            child: Text(
                                              'Monthly'.tr(context),
                                              style: TextStyle(
                                                color: !_isYearly
                                                    ? _activeOnColor
                                                    : Colors.white60,
                                                fontWeight: FontWeight.w800,
                                                fontSize: 12,
                                              ),
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        CyraFocusableTap(
                                          onTap: () {
                                            HapticService.selection();
                                            setState(() => _isYearly = true);
                                          },
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 16,
                                              vertical: 6,
                                            ),
                                            decoration: BoxDecoration(
                                              color: _isYearly
                                                  ? _activeColor
                                                  : Colors.transparent,
                                              borderRadius:
                                                  BorderRadius.circular(20),
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: <Widget>[
                                                Text(
                                                  'Yearly'.tr(context),
                                                  style: TextStyle(
                                                    color: _isYearly
                                                        ? _activeOnColor
                                                        : Colors.white60,
                                                    fontWeight: FontWeight.w800,
                                                    fontSize: 12,
                                                  ),
                                                ),
                                                if (_yearlySavingsPercent
                                                    case final savingsPct?) ...[
                                                  const SizedBox(width: 4),
                                                  Container(
                                                    padding:
                                                        const EdgeInsets.symmetric(
                                                          horizontal: 6,
                                                          vertical: 2,
                                                        ),
                                                    decoration: BoxDecoration(
                                                      color: _isYearly
                                                          ? _activeOnColor
                                                                .withValues(
                                                                  alpha: 0.18,
                                                                )
                                                          : AppTheme.success
                                                                .withValues(
                                                                  alpha: 0.85,
                                                                ),
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                            6,
                                                          ),
                                                    ),
                                                    child: Text(
                                                      '-$savingsPct%',
                                                      style: TextStyle(
                                                        color: _isYearly
                                                            ? _activeOnColor
                                                            : Colors.white,
                                                        fontWeight:
                                                            FontWeight.w900,
                                                        fontSize: 9,
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ],
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 24),

                              // Display price beautifully with tabular figures
                              Center(
                                child: AnimatedSwitcher(
                                  duration: const Duration(milliseconds: 200),
                                  switchInCurve: Curves.easeOutCubic,
                                  child: Column(
                                    key: ValueKey<String>(
                                      '${_selectedTier.name}_${_isYearly}_${_isLoadingOfferings}_$_offeringsLoadFailed',
                                    ),
                                    children: [
                                      if (_isLoadingOfferings)
                                        Padding(
                                          padding: const EdgeInsets.only(
                                            bottom: 8,
                                          ),
                                          child: Row(
                                            mainAxisAlignment:
                                                MainAxisAlignment.center,
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              SizedBox(
                                                width: 12,
                                                height: 12,
                                                child: Semantics(
                                                  liveRegion: true,
                                                  child:
                                                      CircularProgressIndicator(
                                                        strokeWidth: 1.8,
                                                        semanticsLabel:
                                                            'Loading'.tr(),
                                                        color: _activeColor,
                                                      ),
                                                ),
                                              ),
                                              const SizedBox(width: 6),
                                              Text(
                                                'Loading store prices...'.tr(
                                                  context,
                                                ),
                                                style: const TextStyle(
                                                  color: Colors.white60,
                                                  fontSize: 11.5,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      Builder(
                                        builder: (context) {
                                          final storePrice =
                                              _selectedTier ==
                                                  SubscriptionTier.elite
                                              ? (_isYearly
                                                    ? _eliteYearlyPrice
                                                    : _eliteMonthlyPrice)
                                              : (_selectedTier ==
                                                        SubscriptionTier.pro
                                                    ? (_isYearly
                                                          ? _proYearlyPrice
                                                          : _proMonthlyPrice)
                                                    : (_isYearly
                                                          ? _plusYearlyPrice
                                                          : _plusMonthlyPrice));
                                          return FittedBox(
                                            fit: BoxFit.scaleDown,
                                            child: Row(
                                              mainAxisAlignment:
                                                  MainAxisAlignment.center,
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.baseline,
                                              textBaseline:
                                                  TextBaseline.alphabetic,
                                              children: <Widget>[
                                                Text(
                                                  storePrice ??
                                                      'See store price'.tr(
                                                        context,
                                                      ),
                                                  style: storePrice != null
                                                      ? AppType.metricHero(
                                                          color: Colors.white,
                                                        )
                                                      : const TextStyle(
                                                          color: Colors.white,
                                                          fontSize: 22,
                                                          fontWeight:
                                                              FontWeight.w700,
                                                        ),
                                                ),
                                                if (storePrice != null) ...[
                                                  const SizedBox(width: 8),
                                                  Text(
                                                    _isYearly
                                                        ? '/ year'.tr(context)
                                                        : '/ month'.tr(context),
                                                    style: const TextStyle(
                                                      color: Colors.white54,
                                                      fontSize: 16,
                                                      fontWeight:
                                                          FontWeight.w600,
                                                    ),
                                                  ),
                                                ],
                                              ],
                                            ),
                                          );
                                        },
                                      ),
                                      if (_isYearly && _hasSelectedPrice) ...[
                                        const SizedBox(height: 6),
                                        Text(
                                          _effectiveMonthlyBreakdown(context),
                                          style: TextStyle(
                                            color: _activeColor,
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w600,
                                            fontFeatures: const [
                                              FontFeature.tabularFigures(),
                                            ],
                                          ),
                                        ),
                                      ],
                                      if (_selectedIntroductoryPrice !=
                                          null) ...[
                                        const SizedBox(height: 8),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 4,
                                          ),
                                          decoration: BoxDecoration(
                                            color: _activeColor.withValues(
                                              alpha: 0.14,
                                            ),
                                            borderRadius: BorderRadius.circular(
                                              999,
                                            ),
                                            border: Border.all(
                                              color: _activeColor.withValues(
                                                alpha: 0.35,
                                              ),
                                            ),
                                          ),
                                          child: Text(
                                            _selectedIntroductoryPrice!.price ==
                                                    0
                                                ? '${'Free trial'.tr(context)}: ${_selectedIntroductoryPrice!.periodNumberOfUnits} ${_selectedIntroductoryPrice!.periodUnit.name}'
                                                : '${'Introductory offer available'.tr(context)}: ${_selectedIntroductoryPrice!.priceString}',
                                            style: TextStyle(
                                              color: _activeColor,
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ),
                                      ],
                                      if (!_isLoadingOfferings &&
                                          (_offeringsLoadFailed ||
                                              !_hasSelectedPrice)) ...[
                                        const SizedBox(height: 8),
                                        Wrap(
                                          alignment: WrapAlignment.center,
                                          crossAxisAlignment:
                                              WrapCrossAlignment.center,
                                          spacing: 6,
                                          children: [
                                            Text(
                                              'Could not load store prices.'.tr(
                                                context,
                                              ),
                                              style: const TextStyle(
                                                color: Colors.orangeAccent,
                                                fontSize: 12,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                            TextButton(
                                              onPressed:
                                                  _loadRevenueCatOfferings,
                                              child: Text('Retry'.tr(context)),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(height: 20),
                              _buildActivationTimeline(context),
                              const SizedBox(height: 18),

                              // Restore & Compliance links
                              Center(
                                child: Wrap(
                                  alignment: WrapAlignment.center,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  spacing: 2,
                                  runSpacing: 0,
                                  children: <Widget>[
                                    TextButton(
                                      onPressed: _handleRestore,
                                      child: Text(
                                        'Restore purchases'.tr(context),
                                        style: const TextStyle(
                                          color: Colors.white54,
                                          fontSize: 13,
                                        ),
                                      ),
                                    ),
                                    const Text(
                                      '•',
                                      style: TextStyle(color: Colors.white24),
                                    ),
                                    TextButton(
                                      onPressed: () => _launchUrlHelper(
                                        'https://runcyra.com/terms',
                                      ),
                                      child: Text(
                                        'Terms of Use'.tr(context),
                                        style: const TextStyle(
                                          color: Colors.white54,
                                          fontSize: 13,
                                        ),
                                      ),
                                    ),
                                    const Text(
                                      '•',
                                      style: TextStyle(color: Colors.white24),
                                    ),
                                    TextButton(
                                      onPressed: () => _launchUrlHelper(
                                        'https://runcyra.com/privacy',
                                      ),
                                      child: Text(
                                        'Privacy Policy'.tr(context),
                                        style: const TextStyle(
                                          color: Colors.white54,
                                          fontSize: 13,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 8),

                              // Direct portal to Subscription Management
                              Center(
                                child: TextButton.icon(
                                  onPressed: () => MonetizationService.instance
                                      .openSubscriptionManagement(),
                                  icon: const Icon(
                                    Icons.settings_outlined,
                                    color: Colors.white54,
                                    size: 14,
                                  ),
                                  label: Text(
                                    defaultTargetPlatform == TargetPlatform.iOS
                                        ? 'Manage subscription in App Store'.tr(
                                            context,
                                          )
                                        : 'Manage subscription in Google Play'
                                              .tr(context),
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      color: Colors.white54,
                                      fontSize: 12,
                                      decoration: TextDecoration.underline,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 12),

                              // Mandatory Apple Guideline 3.1.2 & Google Play Auto-Renewal Terms
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 12,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.03),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(
                                  defaultTargetPlatform == TargetPlatform.iOS
                                      ? 'Subscription information: Payment will be charged to your Apple ID account at confirmation of purchase. Subscription automatically renews unless auto-renew is turned off at least 24 hours before the end of the current billing period. Your account will be charged for renewal within 24 hours prior to the end of the current period. You can manage or cancel your subscription anytime in your App Store account settings.'
                                            .tr(context)
                                      : 'Subscription information: Payment will be charged to your Google Play account at confirmation of purchase. Subscription automatically renews unless auto-renew is turned off at least 24 hours before the end of the current billing period. Your account will be charged for renewal within 24 hours prior to the end of the current period. You can manage or cancel your subscription anytime in your Google Play account settings.'
                                            .tr(context),
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    color: Colors.white38,
                                    fontSize: 10,
                                    height: 1.35,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        // Sticky Frosted Thumb-Zone Footer CTA
                        Container(
                          decoration: BoxDecoration(
                            color: _darkBgColor.withValues(alpha: 0.94),
                            border: Border(
                              top: BorderSide(color: AppTheme.shellBorder),
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.45),
                                blurRadius: 20,
                                offset: const Offset(0, -6),
                              ),
                            ],
                          ),
                          child: SafeArea(
                            top: false,
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(
                                24,
                                12,
                                24,
                                16,
                              ),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      const Icon(
                                        Icons.lock_outline_rounded,
                                        color: Colors.white54,
                                        size: 13,
                                      ),
                                      const SizedBox(width: 6),
                                      Flexible(
                                        child: Text(
                                          'Secure payment processing • Cancel anytime'
                                              .tr(context),
                                          textAlign: TextAlign.center,
                                          style: const TextStyle(
                                            color: Colors.white54,
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 10),
                                  Semantics(
                                    container: true,
                                    button: true,
                                    enabled: _canCheckout,
                                    onTap: _canCheckout
                                        ? _handlePurchase
                                        : null,
                                    label:
                                        _selectedTier == SubscriptionTier.elite
                                        ? 'ACTIVATE RUNCYRA ELITE'.tr(context)
                                        : (_selectedTier == SubscriptionTier.pro
                                              ? 'ACTIVATE RUNCYRA PRO'.tr(
                                                  context,
                                                )
                                              : 'ACTIVATE RUNCYRA PLUS'.tr(
                                                  context,
                                                )),
                                    child: CyraFocusableTap(
                                      exposeDisabledSemantics: true,
                                      excludeSemantics: true,
                                      onTap: _canCheckout
                                          ? _handlePurchase
                                          : null,
                                      child: Opacity(
                                        opacity: _canCheckout ? 1.0 : 0.45,
                                        child: Container(
                                          width: double.infinity,
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 17,
                                          ),
                                          decoration: BoxDecoration(
                                            color: _activeColor,
                                            borderRadius: BorderRadius.circular(
                                              14,
                                            ),
                                          ),
                                          child: Center(
                                            child: Text(
                                              _selectedTier ==
                                                      SubscriptionTier.elite
                                                  ? 'ACTIVATE RUNCYRA ELITE'.tr(
                                                      context,
                                                    )
                                                  : (_selectedTier ==
                                                            SubscriptionTier.pro
                                                        ? 'ACTIVATE RUNCYRA PRO'
                                                              .tr(context)
                                                        : 'ACTIVATE RUNCYRA PLUS'
                                                              .tr(context)),
                                              textAlign: TextAlign.center,
                                              style: TextStyle(
                                                color: _activeOnColor,
                                                fontSize: 15.5,
                                                fontWeight: FontWeight.w900,
                                                letterSpacing: 0.5,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              if (_isPurchasing)
                Positioned.fill(
                  child: BlockSemantics(
                    blocking: true,
                    child: FocusScope(
                      autofocus: true,
                      child: Semantics(
                        liveRegion: true,
                        label: 'Processing...'.tr(context),
                        child: Container(
                          color: Colors.black54,
                          child: Center(
                            child: Semantics(
                              liveRegion: true,
                              child: CircularProgressIndicator(
                                color: _activeColor,
                                strokeWidth: 3.5,
                                semanticsLabel: 'Loading'.tr(),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFeatureRow(IconData icon, String title, String desc) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.05),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppTheme.shellBorder),
            ),
            child: Icon(icon, color: Colors.white, size: 18),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  desc,
                  style: const TextStyle(
                    color: Colors.white54,
                    height: 1.3,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
