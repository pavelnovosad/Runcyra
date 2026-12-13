import 'package:flutter/material.dart';

import '../../localization/app_strings.dart';
import '../../models/equipment_catalog.dart';
import '../../services/haptic_service.dart';
import '../../widgets/game_mode/shop/shop_bundle_card.dart';
import '../../widgets/game_mode/shop/shop_cards.dart';
import '../../widgets/game_mode/shop/shop_header.dart';
import '../../widgets/game_mode/shop/shop_navigation.dart';
import '../../widgets/game_mode/shop/shop_wishlist.dart';

/// Postaví mřížku pro daný seznam kusů; drží ji obrazovka, protože zná stav
/// hráče (ceny, vlastnictví, sledování).
typedef SliverGridBuilder = Widget Function(List<EquipItem> items);

/// Slivery pultu „Výběr dne": nabídka dne, sledované kusy, komplety,
/// vylepšení na dosah, čerstvě i brzy odemčené a vitrína klenotů.
///
/// Sekce se skládají tady, aby obrazovka řešila jen stav a rozvržení.
List<Widget> buildFeaturedSlivers({
  required EquipItem? deal,
  required double dealDiscount,
  required int dealFinalCost,
  required bool dealOwned,
  required int coins,
  required int prestige,
  required Set<String> equippedIds,
  required List<EquipItem> watchedShown,
  required List<SetBundle> bundles,
  required List<EquipItem> upgrades,
  required List<EquipItem> unlockedNow,
  required List<EquipItem> almostThere,
  required List<EquipItem> showcase,
  required Animation<double> sheen,
  required int Function(EquipItem) priceOf,
  required void Function(EquipItem) onOpenItem,
  required void Function(EquipItem) onToggleWishlist,
  required void Function(SetBundle) onOpenBundle,
  required String Function(int) prestigeWord,
  required SliverGridBuilder grid,
}) {
  return [
    if (deal != null)
      SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        sliver: SliverToBoxAdapter(
          child: DealBanner(
            item: deal,
            discount: dealDiscount,
            finalCost: dealFinalCost,
            affordable: coins >= dealFinalCost,
            owned: dealOwned,
            sheenAnimation: sheen,
            onTap: () {
              HapticService.selection();
              onOpenItem(deal);
            },
          ),
        ),
      ),
    if (watchedShown.isNotEmpty) ...[
      SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        sliver: SliverToBoxAdapter(
          child: ShopSectionHeading(
            title: 'WATCHLIST'.tr(),
            caption: 'How much you need to purchase'.tr(),
            accent: ShopTokens.gold,
          ),
        ),
      ),
      SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        sliver: SliverToBoxAdapter(
          child: WishlistTracker(
            items: watchedShown,
            coins: coins,
            priceOf: priceOf,
            onSelect: onOpenItem,
            onRemove: onToggleWishlist,
          ),
        ),
      ),
    ],
    if (bundles.isNotEmpty) ...[
      SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        sliver: SliverToBoxAdapter(
          child: ShopSectionHeading(
            title: 'COLLECTION BUNDLES'.tr(),
            caption: 'Complete the set with a {discount}% discount'.trWith({
              'discount': '${(kBundleDiscount * 100).round()}',
            }),
            accent: ShopTokens.gold,
          ),
        ),
      ),
      SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        sliver: SliverList.separated(
          itemCount: bundles.length,
          separatorBuilder: (_, _) => const SizedBox(height: 10),
          itemBuilder: (context, i) => BundleCard(
            bundle: bundles[i],
            equippedIds: equippedIds,
            affordable: coins >= bundles[i].bundlePrice,
            onTap: () {
              HapticService.selection();
              onOpenBundle(bundles[i]);
            },
          ),
        ),
      ),
    ],
    if (upgrades.isNotEmpty)
      ..._block(
        'UPGRADES WITHIN REACH'.tr(),
        'Stronger than what you currently have equipped'.tr(),
        upgrades.take(6).toList(),
        ShopTokens.good,
        grid,
      ),
    if (unlockedNow.isNotEmpty)
      ..._block(
        'FRESHLY UNLOCKED'.tr(),
        'Unlocked by your prestige — you do not own them yet'.tr(),
        unlockedNow.take(4).toList(),
        ShopTokens.gold,
        grid,
      ),
    if (almostThere.isNotEmpty)
      ..._block(
        'UNLOCKING SOON'.tr(),
        'Next item requires prestige {required} — {missing} more needed'.trWith({
          'required': '${almostThere.first.unlockPrestige}',
          'missing':
              '${almostThere.first.unlockPrestige - prestige} ${prestigeWord(almostThere.first.unlockPrestige - prestige)}',
        }),
        almostThere.take(4).toList(),
        ShopTokens.cyan,
        grid,
      ),
    if (showcase.isNotEmpty)
      ..._block(
        'ARSENAL JEWELS'.tr(),
        'The rarest gear the shop offers'.tr(),
        showcase.take(6).toList(),
        ShopTokens.deal,
        grid,
      ),
  ];
}

List<Widget> _block(
  String title,
  String caption,
  List<EquipItem> items,
  Color accent,
  SliverGridBuilder grid,
) {
  return [
    SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      sliver: SliverToBoxAdapter(
        child: ShopSectionHeading(
          title: title,
          caption: caption,
          accent: accent,
        ),
      ),
    ),
    SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      sliver: grid(items),
    ),
  ];
}
