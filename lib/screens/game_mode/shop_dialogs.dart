import 'dart:ui' as ui;
import 'package:flutter/material.dart';

import '../../localization/czech_numbers.dart';
import '../../models/equipment_catalog.dart';
import '../../services/haptic_service.dart';
import '../../widgets/game_mode/shop/shop_cards.dart';
import '../../localization/app_strings.dart';

/// Potvrzovací dialogy obchodu.
///
/// Hráč má před zaplacením vidět cenu, slevu i zůstatek, který mu zbude —
/// nákup se nesmí stát jedním nepozorným klepnutím.
///
/// Vrací `true`, když hráč nákup potvrdil.
Future<bool?> confirmPurchaseDialog(
  BuildContext context, {
  required EquipItem item,
  required int finalCost,
  required int coins,
  required bool isDeal,
  required double dealDiscount,
}) {
  final rarity = kRarityColour[item.rarity] ?? ShopTokens.cyan;
  return showDialog<bool>(
    context: context,
    barrierColor: Colors.black.withValues(alpha: 0.65),
    builder: (context) => AlertDialog(
      scrollable: true,
      backgroundColor: const Color(0xFF0B111B),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: rarity.withValues(alpha: 0.4)),
      ),
      titlePadding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
      title: Text(
        item.name,
        style: const TextStyle(
          color: ShopTokens.text,
          fontSize: 17,
          fontWeight: FontWeight.w800,
        ),
      ),
      contentPadding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            isDeal
                ? 'Daily deal — {discount}% off.'.trWith({
                    'discount': '${(dealDiscount * 100).round()}',
                  })
                : 'Item will be equipped immediately after purchase.'.tr(),
            style: const TextStyle(
              color: ShopTokens.sub,
              fontSize: 12.5,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Text(
                'Cena'.tr(),
                style: const TextStyle(color: ShopTokens.sub, fontSize: 12),
              ),
              const Spacer(),
              PriceTag(cost: item.cost, finalCost: finalCost, size: 15),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Text(
                'Balance after purchase'.tr(),
                style: const TextStyle(color: ShopTokens.sub, fontSize: 12),
              ),
              const Spacer(),
              Text(
                '${coins - finalCost}',
                style: const TextStyle(
                  color: ShopTokens.text,
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  fontFeatures: [ui.FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () {
            HapticService.selection();
            Navigator.of(context).pop(false);
          },
          child: Text(
            'Cancel'.tr(),
            style: const TextStyle(color: ShopTokens.sub),
          ),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: ShopTokens.cyan,
            foregroundColor: Colors.black,
          ),
          onPressed: () {
            HapticService.success();
            Navigator.of(context).pop(true);
          },
          child: Text(
            'Koupit'.tr(),
            style: const TextStyle(fontWeight: FontWeight.w900),
          ),
        ),
      ],
    ),
  );
}

/// Dokoupení zbytku kolekce — dialog vypíše chybějící kusy i celkovou úsporu.
Future<bool?> confirmBundleDialog(
  BuildContext context, {
  required SetBundle bundle,
}) {
  return showDialog<bool>(
    context: context,
    barrierColor: Colors.black.withValues(alpha: 0.65),
    builder: (context) => AlertDialog(
      scrollable: true,
      backgroundColor: const Color(0xFF0B111B),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: ShopTokens.gold.withValues(alpha: 0.4)),
      ),
      title: Text(
        'Bundle {name}'.trWith({'name': bundle.set.name}),
        style: const TextStyle(
          color: ShopTokens.text,
          fontSize: 17,
          fontWeight: FontWeight.w800,
        ),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final piece in bundle.missing)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(
                children: [
                  const Icon(Icons.add, size: 12, color: ShopTokens.sub),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      piece.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: ShopTokens.sub,
                        fontSize: 12,
                      ),
                    ),
                  ),
                  Text(
                    groupedNumber(piece.cost),
                    style: const TextStyle(
                      color: ShopTokens.sub,
                      fontSize: 12,
                      fontFeatures: [ui.FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
          const Divider(color: Colors.white24, height: 18),
          Row(
            children: [
              Text(
                'Cena kompletu'.tr(),
                style: const TextStyle(color: ShopTokens.sub, fontSize: 12),
              ),
              const Spacer(),
              PriceTag(
                cost: bundle.fullPrice,
                finalCost: bundle.bundlePrice,
                size: 15,
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Collection activates and adds its set bonus.'.tr(),
            style: TextStyle(
              color: ShopTokens.gold.withValues(alpha: 0.9),
              fontSize: 11.5,
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () {
            HapticService.selection();
            Navigator.of(context).pop(false);
          },
          child: Text(
            'Cancel'.tr(),
            style: const TextStyle(color: ShopTokens.sub),
          ),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: ShopTokens.gold,
            foregroundColor: Colors.black,
          ),
          onPressed: () {
            HapticService.success();
            Navigator.of(context).pop(true);
          },
          child: Text(
            'Koupit komplet'.tr(),
            style: const TextStyle(fontWeight: FontWeight.w900),
          ),
        ),
      ],
    ),
  );
}
