import 'dart:ui';
import 'package:flutter/material.dart';
import '../../localization/app_strings.dart';
import '../../models/user_profile.dart';
import '../../services/monetization/monetization_service.dart';

/// Reusable gate widget to wrap elite Pro features.
/// Automatically renders an interactive lock overlay for Free athletes
/// that opens the conversion paywall with one tap.
class PremiumFeatureGate extends StatelessWidget {
  final Widget child;
  final String featureTitle;
  final String? featureDescription;
  final bool requirePro;

  const PremiumFeatureGate({
    super.key,
    required this.child,
    required this.featureTitle,
    this.featureDescription,
    this.requirePro = true,
  });

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<SubscriptionTier>(
      valueListenable: MonetizationService.instance.subscriptionTierNotifier,
      builder: (context, tier, _) {
        final isUnlocked = requirePro
            ? (tier == SubscriptionTier.pro || tier == SubscriptionTier.elite)
            : tier != SubscriptionTier.free;

        if (isUnlocked) {
          return child;
        }

        // Render blurred/locked preview with luxury CTA
        return ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: Stack(
            children: [
              // Slightly dimmed child (excluded from focus/semantics behind lock overlay)
              ExcludeSemantics(
                child: ExcludeFocus(
                  child: Opacity(
                    opacity: 0.35,
                    child: AbsorbPointer(child: child),
                  ),
                ),
              ),

              // Glassmorphic lock overlay
              Positioned.fill(
                child: BlockSemantics(
                  blocking: true,
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 2.5, sigmaY: 2.5),
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: const Color(0xFF07111E).withValues(alpha: 0.75),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: const Color(0xFFFFD700).withValues(alpha: 0.4),
                          width: 1.2,
                        ),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: const Color(
                                0xFFFFD700,
                              ).withValues(alpha: 0.15),
                              border: Border.all(
                                color: const Color(0xFFFFD700),
                                width: 1.5,
                              ),
                            ),
                            child: const Icon(
                              Icons.lock_rounded,
                              color: Color(0xFFFFD700),
                              size: 26,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            featureTitle,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 0.5,
                            ),
                          ),
                          if (featureDescription != null) ...[
                            const SizedBox(height: 4),
                            Text(
                              featureDescription!,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 12,
                              ),
                            ),
                          ],
                          const SizedBox(height: 14),
                          ElevatedButton.icon(
                            icon: const Icon(
                              Icons.diamond_rounded,
                              size: 16,
                              color: Colors.black,
                            ),
                            label: Text(
                              requirePro
                                  ? 'UNLOCK IN PRO'.tr(context)
                                  : 'UNLOCK IN PLUS'.tr(context),
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 1.0,
                              ),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFFFFD700),
                              foregroundColor: Colors.black,
                              elevation: 6,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 20,
                                vertical: 10,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(20),
                              ),
                            ),
                            onPressed: () {
                              MonetizationService.instance.showPaywall(
                                context,
                                sourceFeature: featureTitle,
                                initialTier: requirePro
                                    ? SubscriptionTier.pro
                                    : SubscriptionTier.plus,
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
