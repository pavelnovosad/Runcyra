import 'dart:ui' as ui;
import 'package:flutter/material.dart';

import '../../../localization/czech_numbers.dart';
import '../../../localization/czech_plurals.dart';
import '../../../models/equipment_catalog.dart';
import 'athlete_mannequin.dart';
import 'shop_cards.dart';
import '../../../localization/app_strings.dart';
import '../../cyra/cyra_focusable_tap.dart';

/// Nabídka kompletu: figurína v barvách kolekce, počet chybějících kusů,
/// cena po slevě a bonus kolekce, který se koupí odemkne.
class BundleCard extends StatelessWidget {
  const BundleCard({
    super.key,
    required this.bundle,
    required this.equippedIds,
    required this.affordable,
    required this.onTap,
  });

  final SetBundle bundle;
  final Set<String> equippedIds;
  final bool affordable;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final showcase = bundle.showcase;
    final rarity = kRarityColour[showcase.rarity] ?? ShopTokens.grey;
    // Figurína si obleče kolekci, aby bylo vidět, co hráč kupuje.
    final preview = <String>{
      ...equippedIds.where((id) {
        final item = kEquipmentById[id];
        return item != null &&
            !bundle.missing.any((m) => m.category == item.category);
      }),
      ...bundle.missing.map((m) => m.id),
    };

    return Semantics(
      container: true,
      button: true,
      label:
          'Komplet ${bundle.set.name}, chybí '
          '${piecesWord(bundle.missing.length)}, cena '
          '${bundle.bundlePrice} mincí místo ${bundle.fullPrice}',
      onTap: onTap,
      child: CyraFocusableTap(
        excludeSemantics: true,
        onTap: onTap,
        child: Container(
          height:
              132 * MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 2.0),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                ShopTokens.gold.withValues(alpha: 0.16),
                rarity.withValues(alpha: 0.10),
                ShopTokens.ink.withValues(alpha: 0.6),
              ],
            ),
            border: Border.all(color: ShopTokens.gold.withValues(alpha: 0.45)),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: Row(
              children: [
                SizedBox(
                  width: 92,
                  child: AthleteMannequin(equippedIds: preview),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(4, 12, 12, 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.workspace_premium,
                              size: 12,
                              color: ShopTokens.gold,
                            ),
                            const SizedBox(width: 5),
                            Flexible(
                              child: Text(
                                'KOMPLET'.tr(),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: ShopTokens.gold,
                                  fontSize: 9.5,
                                  letterSpacing: 1.4,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                            const Spacer(),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: ShopTokens.gold,
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                '−${(kBundleDiscount * 100).round()} %',
                                style: const TextStyle(
                                  color: Colors.black,
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w900,
                                  fontFeatures: [
                                    ui.FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          bundle.set.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: ShopTokens.text,
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          'Missing {count} · save {savings}'.trWith({
                            'count': piecesWord(bundle.missing.length),
                            'savings': groupedNumber(bundle.savings),
                          }),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: ShopTokens.sub,
                            fontSize: 11,
                            fontFeatures: [ui.FontFeature.tabularFigures()],
                          ),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerLeft,
                                child: PriceTag(
                                  cost: bundle.fullPrice,
                                  finalCost: bundle.bundlePrice,
                                  size: 14,
                                ),
                              ),
                            ),
                            if (!affordable)
                              Text(
                                'not enough coins yet'.tr(),
                                style: const TextStyle(
                                  color: ShopTokens.sub,
                                  fontSize: 10,
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
