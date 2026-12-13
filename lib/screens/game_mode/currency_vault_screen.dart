import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import '../../localization/app_strings.dart';
import '../../models/user_profile.dart';
import '../../services/haptic_service.dart';
import '../../services/monetization/athlete_wealth_service.dart';
import '../../services/monetization/monetization_service.dart';
import '../../widgets/app_cinematic_background.dart';
import '../../widgets/ads/ad_banner_widget.dart';

/// Flutter Currency Vault & Athlete Wealth In-App Store Screen.
/// Provides live dual-currency management, consumable Gem packs, rewarded ads,
/// and instant VIP Pro membership upgrades.
class CurrencyVaultScreen extends StatefulWidget {
  const CurrencyVaultScreen({super.key});

  @override
  State<CurrencyVaultScreen> createState() => _CurrencyVaultScreenState();
}

class _CurrencyVaultScreenState extends State<CurrencyVaultScreen> {
  final AthleteWealthService _wealthService = AthleteWealthService.instance;
  final MonetizationService _monetizationService = MonetizationService.instance;

  bool _isProcessingPurchase = false;

  @override
  void initState() {
    super.initState();
    _wealthService.initialize();
    _monetizationService.initialize();
  }

  Future<void> _buyGemPack({
    required String packId,
    required String title,
    required int gems,
    required int bonusCredits,
    required String price,
  }) async {
    if (_isProcessingPurchase) return;

    setState(() => _isProcessingPurchase = true);
    await HapticService.medium();

    try {
      final success = await _monetizationService.purchaseGemPack(
        packId: packId,
        gems: gems,
        bonusCredits: bonusCredits,
      );

      if (!mounted) return;

      if (success) {
        await HapticService.success();
        _showSuccessDialog(
          title: 'Purchase complete! 💎'.tr(),
          message:
              'You successfully purchased {title} (+{gems} 💎 and +{bonusCredits} EC). Your account has been updated.'
                  .trWith({
                    'title': title,
                    'gems': '$gems',
                    'bonusCredits': _formatNumber(bonusCredits),
                  }),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Purchase was cancelled or failed.'.tr()),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isProcessingPurchase = false);
    }
  }

  Future<void> _watchRewardedAd() async {
    final messenger = ScaffoldMessenger.of(context);
    await HapticService.light();
    if (!mounted) return;
    final success = await _monetizationService.showRewardedAdForBonus(
      context: context,
      rewardType: 'gems',
      onRewardEarned: () {
        if (!mounted) return;
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              'Reward credited: +{gems} 💎 and +{credits} EC!'.trWith({
                'gems': '5',
                'credits': '2 500',
              }),
            ),
            backgroundColor: const Color(0xFF10B981),
          ),
        );
      },
    );

    if (!success && mounted) {
      messenger.showSnackBar(
        SnackBar(
          content: Text('Failed to load video. Please try again later.'.tr()),
          backgroundColor: Colors.amber,
        ),
      );
    }
  }

  Future<void> _convertGemsToCredits() async {
    final messenger = ScaffoldMessenger.of(context);
    const gemsRequired = 10;
    if (_wealthService.gems < gemsRequired) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            'Not enough gems! You need at least {gems} 💎.'.trWith({
              'gems': '$gemsRequired',
            }),
          ),
          backgroundColor: Colors.orangeAccent,
        ),
      );
      return;
    }

    final success = await _wealthService.convertGemsToCredits(gemsRequired);
    if (!mounted) return;

    if (success) {
      await HapticService.success();
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            'Exchanged {gems} 💎 for {credits} EC!'.trWith({
              'gems': '$gemsRequired',
              'credits': '15 000',
            }),
          ),
          backgroundColor: const Color(0xFF00D1FA),
        ),
      );
    }
  }

  Future<void> _buyStarterPack() async {
    if (_isProcessingPurchase) return;
    if (_wealthService.isStarterPackClaimed) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Starter Pack already claimed.'.tr()),
          backgroundColor: Colors.grey,
        ),
      );
      return;
    }

    setState(() => _isProcessingPurchase = true);
    await HapticService.medium();

    try {
      final success = await _monetizationService.purchaseStarterPack();
      if (!mounted) return;

      if (success) {
        await HapticService.success();
        _showSuccessDialog(
          title: 'Starter Pack activated! ⚡️'.tr(),
          message:
              'You received 150 💎, 35,000 EC, and 1x Streak Shield. Your streak is safe!'
                  .tr(),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Starter Pack purchase was cancelled.'.tr()),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isProcessingPurchase = false);
    }
  }

  Future<void> _buyStreakShieldWithGems() async {
    final messenger = ScaffoldMessenger.of(context);
    const cost = 25;
    if (_wealthService.gems < cost) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            'Not enough gems! You need {cost} 💎 for a Streak Shield.'.trWith({
              'cost': '$cost',
            }),
          ),
          backgroundColor: Colors.orangeAccent,
        ),
      );
      return;
    }

    await HapticService.medium();
    final success = await _wealthService.buyStreakShieldWithGems();
    if (!mounted) return;

    if (success) {
      await HapticService.success();
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            'Streak Shield purchased! You have {count}x 🛡️'.trWith({
              'count': '${_wealthService.streakShields}',
            }),
          ),
          backgroundColor: const Color(0xFF00D1FA),
        ),
      );
    }
  }

  void _showSuccessDialog({required String title, required String message}) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF07182F),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: Color(0xFFFFD700), width: 1.5),
        ),
        title: Row(
          children: [
            const Icon(Icons.stars_rounded, color: Color(0xFFFFD700), size: 28),
            const SizedBox(width: 10),
            Text(
              title,
              style: const TextStyle(
                color: Color(0xFFFFD700),
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        content: Text(
          message,
          style: const TextStyle(color: Colors.white70, height: 1.4),
        ),
        actions: [
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFFFD700),
              foregroundColor: Colors.black,
            ),
            onPressed: () {
              HapticService.selection();
              Navigator.of(ctx).pop();
            },
            child: Text(
              'GREAT'.tr(),
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    const primaryCyan = Color(0xFF00D1FA);
    const goldAccent = Color(0xFFFFD700);

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: Text(
          'ATHLETE WEALTH & STORE'.tr(),
          style: const TextStyle(
            fontWeight: FontWeight.bold,
            letterSpacing: 1.5,
            fontSize: 18,
          ),
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded, color: Colors.white70),
            tooltip: 'Refresh balance'.tr(),
            onPressed: () async {
              await HapticService.selection();
              _wealthService.initialize();
              _monetizationService.refreshSubscriptionStatus();
            },
          ),
        ],
      ),
      body: AppCinematicBackground(
        variant: AppBackgroundVariant.game,
        hueShift: 0.1,
        child: ValueListenableBuilder<AthleteWealthState>(
          valueListenable: _wealthService.stateNotifier,
          builder: (context, wealth, _) {
            return ValueListenableBuilder<SubscriptionTier>(
              valueListenable: _monetizationService.subscriptionTierNotifier,
              builder: (context, tier, _) {
                return SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16.0,
                    vertical: 12.0,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // 1. VIP Membership Status Card
                      _buildVipMembershipCard(tier, goldAccent, primaryCyan),
                      const SizedBox(height: 16),

                      // 2. Real-time Balances
                      _buildBalancesRow(wealth, primaryCyan, goldAccent),
                      const SizedBox(height: 20),

                      // 3. Rewarded Video Ad Free Zone
                      _buildFreeGemsAdBanner(wealth, primaryCyan, goldAccent),
                      const SizedBox(height: 18),

                      // 4. Starter Pack Banner (-80% deal)
                      _buildStarterPackBanner(wealth, primaryCyan, goldAccent),
                      const SizedBox(height: 18),

                      // 5. Streak Shield Card (Retention saver)
                      _buildStreakShieldCard(wealth, primaryCyan, goldAccent),
                      const SizedBox(height: 24),

                      // 6. In-App Purchase Gem Store
                      Text(
                        'DIAMOND GEM VAULT 💎'.tr(),
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w900,
                          color: goldAccent,
                          letterSpacing: 1.2,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Official in-app purchases for immediate gear and recovery upgrades.'
                            .tr(),
                        style: TextStyle(fontSize: 12, color: Colors.grey[400]),
                      ),
                      const SizedBox(height: 12),

                      _buildGemPacksGrid(goldAccent, primaryCyan),
                      const SizedBox(height: 24),

                      // 5. Currency Exchange Booth
                      _buildExchangeBooth(wealth, primaryCyan, goldAccent),
                      const SizedBox(height: 24),

                      // 6. AdMob Banner (collapses for PRO/PLUS)
                      const AdBannerWidget(),
                      const SizedBox(height: 32),
                    ],
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }

  Widget _buildVipMembershipCard(
    SubscriptionTier tier,
    Color goldAccent,
    Color primaryCyan,
  ) {
    final isElite = tier.isElite;
    final isPro = tier.isProOrHigher;
    final accentColor = isElite
        ? primaryCyan
        : (isPro ? goldAccent : primaryCyan);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20.0),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: isElite
              ? [const Color(0xFF06283D), const Color(0xFF161618)]
              : (isPro
                    ? [const Color(0xFF2A2208), const Color(0xFF141820)]
                    : [const Color(0xFF0B192E), const Color(0xFF161618)]),
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: accentColor.withValues(alpha: 0.6),
          width: 1.5,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                isElite
                    ? 'ELITE VIP ACTIVE'.tr()
                    : (isPro
                          ? 'VIP MEMBERSHIP ACTIVE'.tr()
                          : 'STANDARD ACCOUNT'.tr()),
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: accentColor,
                  letterSpacing: 1.2,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: accentColor.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  isElite
                      ? 'ELITE VIP 👑'.tr()
                      : (isPro ? 'OLYMPIC PRO'.tr() : 'FREE ATHLETE'.tr()),
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: accentColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            isElite
                ? '25% Boutique Discount & VIP Status'.tr()
                : (isPro
                      ? '15% Boutique Discount & 3D Races'.tr()
                      : 'Unlock premium boutique discounts and 3D races'.tr()),
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            isElite
                ? 'Monthly sponsor dividend: +50,000 EC / +500 💎'.tr()
                : (isPro
                      ? 'Weekly sponsor dividend: +25,000 EC / +50 💎'.tr()
                      : 'Upgrade to Runcyra PRO or ELITE and get regular gems and coins.'
                            .tr()),
            style: TextStyle(fontSize: 12, color: Colors.grey[400]),
          ),
          if (!isPro) ...[
            const SizedBox(height: 16),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: goldAccent,
                foregroundColor: Colors.black,
                elevation: 6,
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 11,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              icon: const Icon(Icons.diamond_rounded, size: 18),
              label: Text(
                'GET VIP MEMBERSHIP'.tr(),
                style: const TextStyle(
                  fontWeight: FontWeight.w900,
                  letterSpacing: 0.8,
                ),
              ),
              onPressed: () async {
                await HapticService.selection();
                if (!mounted) return;
                _monetizationService.showPaywall(
                  context,
                  sourceFeature: 'currency_vault_vip_card',
                );
              },
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildBalancesRow(
    AthleteWealthState wealth,
    Color primaryCyan,
    Color goldAccent,
  ) {
    return Row(
      children: [
        Expanded(
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFF141820),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: primaryCyan.withValues(alpha: 0.4)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.bolt_rounded, color: primaryCyan, size: 28),
                const SizedBox(height: 8),
                Text(
                  'ENERGY CREDITS'.tr(),
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    color: Colors.white60,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  "${_formatNumber(wealth.energyCredits)} EC",
                  style: const TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                    fontFeatures: [ui.FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFF141820),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: goldAccent.withValues(alpha: 0.4)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.diamond_rounded, color: goldAccent, size: 28),
                const SizedBox(height: 8),
                Text(
                  'DIAMOND GEMS'.tr(),
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    color: Colors.white60,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  "${wealth.diamondGems} 💎",
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.bold,
                    color: goldAccent,
                    fontFeatures: const [ui.FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildFreeGemsAdBanner(
    AthleteWealthState wealth,
    Color primaryCyan,
    Color goldAccent,
  ) {
    final adsRemaining =
        (AthleteWealthService.dailyRewardedAdsMax -
                wealth.rewardedAdsWatchedToday)
            .clamp(0, AthleteWealthService.dailyRewardedAdsMax);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF161F30),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: const Color(0xFF38BDF8).withValues(alpha: 0.5),
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFF38BDF8).withValues(alpha: 0.15),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.ondemand_video_rounded,
              color: Color(0xFF38BDF8),
              size: 26,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Daily Free Reward'.tr(),
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Watch a video and get +5 💎 and +2,500 EC ({count} left today)'
                      .trWith({'count': '$adsRemaining'}),
                  style: const TextStyle(
                    fontSize: 11,
                    color: Colors.white70,
                    fontFeatures: [ui.FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF38BDF8),
              foregroundColor: Colors.black,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            onPressed: adsRemaining > 0 ? _watchRewardedAd : null,
            child: Text(
              adsRemaining > 0 ? 'WATCH'.tr() : 'EXHAUSTED'.tr(),
              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStarterPackBanner(
    AthleteWealthState wealth,
    Color primaryCyan,
    Color goldAccent,
  ) {
    if (wealth.isStarterPackClaimed) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: const Color(0xFF141E28),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.white12),
        ),
        child: Row(
          children: [
            const Icon(
              Icons.check_circle_rounded,
              color: Color(0xFF10B981),
              size: 22,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Olympic Starter Pack activated ✓ (Thank you for your support!)'
                    .tr(),
                style: const TextStyle(
                  color: Colors.white70,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF2E1C05), Color(0xFF17192A), Color(0xFF161618)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: goldAccent.withValues(alpha: 0.8),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: goldAccent.withValues(alpha: 0.15),
            blurRadius: 16,
            spreadRadius: 1,
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: goldAccent.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: goldAccent.withValues(alpha: 0.5)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.local_fire_department_rounded,
                      color: goldAccent,
                      size: 14,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      'LIMITED OFFER'.tr(),
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w900,
                        color: goldAccent,
                        letterSpacing: 0.8,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFEF4444),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '-80% DISCOUNT'.tr(),
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                    letterSpacing: 0.5,
                    fontFeatures: [ui.FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            'Olympic Starter Pack ⚡️'.tr(),
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Exclusive bundle for a rocket start and streak protection.'.tr(),
            style: TextStyle(fontSize: 12, color: Colors.grey[300]),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.35),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Colors.white10),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _StarterPackItem(
                  emoji: "💎",
                  title: "+150",
                  subtitle: 'Diamonds'.tr(),
                ),
                const _StarterPackDivider(),
                _StarterPackItem(
                  emoji: "⚡️",
                  title: "+35 000",
                  subtitle: 'Energy EC'.tr(),
                ),
                const _StarterPackDivider(),
                _StarterPackItem(
                  emoji: "🛡️",
                  title: "1x",
                  subtitle: 'Streak Shield'.tr(),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Originally {price}'.trWith({'price': '199 Kč'}),
                    style: const TextStyle(
                      fontSize: 11,
                      color: Colors.white38,
                      decoration: TextDecoration.lineThrough,
                      fontFeatures: [ui.FontFeature.tabularFigures()],
                    ),
                  ),
                  Text(
                    "39 Kč",
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                      color: goldAccent,
                      letterSpacing: 0.5,
                      fontFeatures: const [ui.FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
              const Spacer(),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: goldAccent,
                  foregroundColor: Colors.black,
                  elevation: 4,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 12,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                icon: _isProcessingPurchase
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.black,
                        ),
                      )
                    : const Icon(Icons.flash_on_rounded, size: 18),
                label: Text(
                  'GET FOR {price}'.trWith({'price': '39 Kč'}),
                  style: const TextStyle(
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.8,
                    fontFeatures: [ui.FontFeature.tabularFigures()],
                  ),
                ),
                onPressed: _isProcessingPurchase ? null : _buyStarterPack,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStreakShieldCard(
    AthleteWealthState wealth,
    Color primaryCyan,
    Color goldAccent,
  ) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF0F2236),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: const Color(0xFF38BDF8).withValues(alpha: 0.5),
          width: 1.2,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFF38BDF8).withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.shield_rounded,
                  color: Color(0xFF38BDF8),
                  size: 22,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'STREAK SHIELD 🛡️'.tr(),
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w900,
                        color: Color(0xFF38BDF8),
                        letterSpacing: 0.8,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Running streak protection'.tr(),
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                        fontSize: 14,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: Colors.black38,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: const Color(0xFF38BDF8).withValues(alpha: 0.6),
                  ),
                ),
                child: Text(
                  '{count}x IN STOCK'.trWith({
                    'count': '${wealth.streakShields}',
                  }),
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF38BDF8),
                    fontFeatures: [ui.FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            'Missed a day due to illness or fatigue? The shield activates automatically and your streak stays intact.'
                .tr(),
            style: TextStyle(
              fontSize: 12,
              color: Colors.grey[300],
              height: 1.3,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Text(
                    'Price: '.tr(),
                    style: const TextStyle(fontSize: 13, color: Colors.white70),
                  ),
                  const Text(
                    "25 💎",
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFFFFD700),
                      fontFeatures: [ui.FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF0284C7),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                icon: const Icon(Icons.add_moderator_rounded, size: 16),
                label: Text(
                  'BUY FOR {gems} 💎'.trWith({'gems': '25'}),
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    fontFeatures: [ui.FontFeature.tabularFigures()],
                  ),
                ),
                onPressed: _buyStreakShieldWithGems,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildGemPacksGrid(Color goldAccent, Color primaryCyan) {
    final packs = [
      {
        'id': 'gem_pack_50',
        'title': 'Pouch of Diamonds',
        'gems': 50,
        'bonusCredits': 5000,
        'price': '49 Kč',
        'badge': null,
        'icon': Icons.diamond_outlined,
      },
      {
        'id': 'gem_pack_150',
        'title': 'Sack of Diamonds',
        'gems': 170, // 150 + 20 bonus
        'bonusCredits': 15000,
        'price': '129 Kč',
        'badge': 'MOST POPULAR',
        'icon': Icons.diamond_rounded,
      },
      {
        'id': 'gem_pack_500',
        'title': 'Chest of Diamonds',
        'gems': 600, // 500 + 100 bonus
        'bonusCredits': 50000,
        'price': '349 Kč',
        'badge': 'BEST VALUE',
        'icon': Icons.auto_awesome_rounded,
      },
      {
        'id': 'gem_pack_1500',
        'title': 'Olympic Safe',
        'gems': 2000, // 1500 + 500 bonus
        'bonusCredits': 200000,
        'price': '899 Kč',
        'badge': 'VIP MAX',
        'icon': Icons.workspace_premium_rounded,
      },
    ];

    return Column(
      children: packs.map((pack) {
        final badge = pack['badge'] as String?;
        final isPopular = badge == 'MOST POPULAR';
        final isBest = badge == 'BEST VALUE';

        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          decoration: BoxDecoration(
            color: const Color(0xFF141820),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isPopular
                  ? primaryCyan
                  : isBest
                  ? goldAccent
                  : Colors.white24,
              width: (isPopular || isBest) ? 1.5 : 1.0,
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(14.0),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 24,
                  backgroundColor: (isBest ? goldAccent : primaryCyan)
                      .withValues(alpha: 0.15),
                  child: Icon(
                    pack['icon'] as IconData,
                    color: isBest ? goldAccent : primaryCyan,
                    size: 26,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            (pack['title'] as String).tr(),
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                              color: Colors.white,
                            ),
                          ),
                          if (badge != null) ...[
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: (isBest ? goldAccent : primaryCyan)
                                    .withValues(alpha: 0.2),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                badge.tr(),
                                style: TextStyle(
                                  fontSize: 9,
                                  fontWeight: FontWeight.w900,
                                  color: isBest ? goldAccent : primaryCyan,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '+{gems} 💎  |  +{credits} EC bonus'.trWith({
                          'gems': '${pack['gems']}',
                          'credits': _formatNumber(pack['bonusCredits'] as int),
                        }),
                        style: TextStyle(
                          color: Colors.grey[300],
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          fontFeatures: const [ui.FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: isBest ? goldAccent : primaryCyan,
                    foregroundColor: Colors.black,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  onPressed: _isProcessingPurchase
                      ? null
                      : () => _buyGemPack(
                          packId: pack['id'] as String,
                          title: (pack['title'] as String).tr(),
                          gems: pack['gems'] as int,
                          bonusCredits: pack['bonusCredits'] as int,
                          price: pack['price'] as String,
                        ),
                  child: Text(
                    pack['price'] as String,
                    style: const TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: 13,
                      fontFeatures: [ui.FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildExchangeBooth(
    AthleteWealthState wealth,
    Color primaryCyan,
    Color goldAccent,
  ) {
    return Card(
      color: const Color(0xFF141820),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: Colors.white12),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.swap_horiz_rounded,
                  color: Color(0xFF00D1FA),
                  size: 22,
                ),
                const SizedBox(width: 8),
                Text(
                  'EXCHANGE: GEMS TO ENERGY'.tr(),
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: Colors.white70,
                    letterSpacing: 1.0,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Exchange 10 💎 for 15,000 EC'.tr(),
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                        fontSize: 14,
                        fontFeatures: [ui.FontFeature.tabularFigures()],
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Instant conversion with no fees'.tr(),
                      style: const TextStyle(
                        color: Colors.white38,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: primaryCyan,
                    foregroundColor: Colors.black,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  onPressed: wealth.diamondGems >= 10
                      ? _convertGemsToCredits
                      : null,
                  child: Text(
                    'EXCHANGE'.tr(),
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  String _formatNumber(int number) {
    return number.toString().replaceAllMapped(
      RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
      (Match m) => '${m[1]} ',
    );
  }
}

class _StarterPackItem extends StatelessWidget {
  final String emoji;
  final String title;
  final String subtitle;

  const _StarterPackItem({
    required this.emoji,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(emoji, style: const TextStyle(fontSize: 18)),
        const SizedBox(height: 2),
        Text(
          title,
          style: const TextStyle(
            fontWeight: FontWeight.bold,
            color: Colors.white,
            fontSize: 13,
            fontFeatures: [ui.FontFeature.tabularFigures()],
          ),
        ),
        Text(
          subtitle,
          style: const TextStyle(color: Colors.white60, fontSize: 10),
        ),
      ],
    );
  }
}

class _StarterPackDivider extends StatelessWidget {
  const _StarterPackDivider();

  @override
  Widget build(BuildContext context) {
    return Container(width: 1, height: 32, color: Colors.white12);
  }
}
