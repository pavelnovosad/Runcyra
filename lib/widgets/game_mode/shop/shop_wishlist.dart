import 'dart:ui' as ui;
import 'package:flutter/material.dart';

import '../../../localization/app_strings.dart';
import '../../../localization/czech_numbers.dart';
import '../../../localization/czech_plurals.dart';
import '../../../models/equipment_catalog.dart';
import '../../../services/haptic_service.dart';
import 'equipment_item_art.dart';
import 'shop_cards.dart';
import '../../cyra/cyra_focusable_tap.dart';

/// Sledovaný kus s postupem spoření. Hráč vidí, jak daleko je od nákupu,
/// místo aby si cenu pamatoval a odečítal ji v hlavě.
class WishlistTracker extends StatelessWidget {
  const WishlistTracker({
    super.key,
    required this.items,
    required this.coins,
    required this.priceOf,
    required this.onSelect,
    required this.onRemove,
  });

  final List<EquipItem> items;
  final int coins;
  final int Function(EquipItem) priceOf;
  final ValueChanged<EquipItem> onSelect;
  final ValueChanged<EquipItem> onRemove;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (final item in items)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _WishlistRow(
              item: item,
              coins: coins,
              price: priceOf(item),
              onTap: () => onSelect(item),
              onRemove: () => onRemove(item),
            ),
          ),
      ],
    );
  }
}

class _WishlistRow extends StatelessWidget {
  const _WishlistRow({
    required this.item,
    required this.coins,
    required this.price,
    required this.onTap,
    required this.onRemove,
  });

  final EquipItem item;
  final int coins, price;
  final VoidCallback onTap, onRemove;

  @override
  Widget build(BuildContext context) {
    final rarity = kRarityColour[item.rarity] ?? ShopTokens.grey;
    final ready = coins >= price;
    final progress = price == 0 ? 1.0 : (coins / price).clamp(0.0, 1.0);
    final missing = price - coins;

    return Container(
      padding: const EdgeInsets.fromLTRB(8, 8, 4, 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: ready
              ? ShopTokens.good.withValues(alpha: 0.5)
              : rarity.withValues(alpha: 0.25),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              container: true,
              button: true,
              onTap: onTap,
              label: ready
                  ? '${item.name}, na nákup máš dost mincí'
                  : '${item.name}, chybí ${coinsWord(missing)} z ${coinsWord(price)}',
              child: CyraFocusableTap(
                excludeSemantics: true,
                onTap: onTap,
                child: Row(
                  children: [
                    SizedBox(
                      width: 44,
                      height: 44,
                      child: EquipmentItemArt(item: item),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  item.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: ShopTokens.text,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                ready
                                    ? 'READY TO BUY'.tr()
                                    : 'need {coins} more'.trWith({
                                        'coins': groupedNumber(missing),
                                      }),
                                style: TextStyle(
                                  color: ready
                                      ? ShopTokens.good
                                      : ShopTokens.sub,
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w800,
                                  fontFeatures: const [
                                    ui.FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(3),
                            child: LinearProgressIndicator(
                              value: progress,
                              minHeight: 4,
                              backgroundColor: Colors.white.withValues(
                                alpha: 0.06,
                              ),
                              valueColor: AlwaysStoppedAnimation(
                                ready ? ShopTokens.good : rarity,
                              ),
                              semanticsLabel: item.name,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${groupedNumber(coins)} / ${coinsWordGrouped(price)}',
                            style: const TextStyle(
                              color: ShopTokens.sub,
                              fontSize: 10,
                              fontFeatures: [ui.FontFeature.tabularFigures()],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            tooltip: 'Unfollow'.tr(),
            onPressed: () {
              HapticService.selection();
              onRemove();
            },
            icon: const Icon(Icons.close, size: 15, color: ShopTokens.sub),
          ),
        ],
      ),
    );
  }
}
