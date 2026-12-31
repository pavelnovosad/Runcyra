import 'package:flutter/material.dart';

import '../../../localization/czech_numbers.dart';
import '../../../localization/czech_plurals.dart';
import '../../../models/equipment_catalog.dart';
import '../../../models/shop_browsing.dart';
import 'athlete_mannequin.dart';
import 'equipment_item_art.dart';
import 'shop_cards.dart';
import '../../../localization/app_strings.dart';
import '../../cyra/cyra_focusable_tap.dart';
import '../../../theme/app_theme.dart';

// ── Detail položky ───────────────────────────────────────────────────────────
/// Detail kusu: velké vyobrazení, příběh, bonusy, porovnání s nasazeným kusem
/// a postup v kolekci. Používá se jak v postranním panelu, tak v bottom sheetu.
class ItemDetailPanel extends StatelessWidget {
  const ItemDetailPanel({
    super.key,
    required this.item,
    required this.state,
    required this.finalCost,
    required this.coins,
    required this.equippedRival,
    required this.equippedIds,
    required this.isDeal,
    required this.onBuy,
    required this.onEquip,
    required this.onUnequip,
    this.scrollController,
    this.onClose,
    this.sheenAnimation,
    this.wishlisted = false,
    this.onWishlistToggle,
    this.focus = AthleteFocus.universal,
  });

  final EquipItem item;
  final ItemState state;
  final int finalCost;
  final int coins;

  /// Kus, který je právě nasazený ve stejném slotu (pokud existuje).
  final EquipItem? equippedRival;
  final Set<String> equippedIds;
  final bool isDeal;
  final VoidCallback onBuy, onEquip, onUnequip;
  final ScrollController? scrollController;
  final VoidCallback? onClose;
  final Animation<double>? sheenAnimation;

  /// Sledovaný kus — hráč si ho odložil na později a hlídá si na něj mince.
  final bool wishlisted;
  final VoidCallback? onWishlistToggle;

  /// Zaměření atleta; podle něj se počítá dopad na závod.
  final AthleteFocus focus;

  @override
  Widget build(BuildContext context) {
    final rarity = kRarityColour[item.rarity] ?? ShopTokens.grey;
    final lines = statLinesOf(item);

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        // Panel musí být krycí — v bottom sheetu leží nad mřížkou a průsvit
        // by z textu udělal nečitelnou kaši.
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color.lerp(const Color(0xFF0A1018), rarity, 0.20)!,
            const Color(0xFF070B12),
          ],
        ),
        border: Border.all(color: rarity.withValues(alpha: 0.35)),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: Column(
          children: [
            Expanded(
              child: ListView(
                controller: scrollController,
                padding: const EdgeInsets.fromLTRB(18, 14, 18, 8),
                children: [
                  if (onClose != null)
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        margin: const EdgeInsets.only(bottom: 12),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                  // Vitrína kusu. Ořez drží světelné paprsky uvnitř rámu,
                  // jinak by přetekly přes popis. U šatníku se vedle přidá
                  // figurína, aby šlo kus „zkusit“ ještě před koupí.
                  ClipRRect(
                    borderRadius: BorderRadius.circular(18),
                    child: Container(
                      height: 190,
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.28),
                        border: Border.all(
                          color: rarity.withValues(alpha: 0.18),
                        ),
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: EquipmentItemArt(
                              item: item,
                              sheen: 0.4,
                              sheenAnimation: sheenAnimation,
                            ),
                          ),
                          if (kWardrobeSlots.contains(item.category)) ...[
                            Container(
                              width: 1,
                              margin: const EdgeInsets.symmetric(vertical: 18),
                              color: Colors.white.withValues(alpha: 0.07),
                            ),
                            Expanded(
                              child: _TryOn(
                                equippedIds: equippedIds,
                                item: item,
                                pulse: sheenAnimation,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      RarityBadge(rarity: item.rarity),
                      const SizedBox(width: 8),
                      if (isDeal) const _DealPill(),
                      const Spacer(),
                      Text(
                        categoryLabel(item.category).toUpperCase(),
                        style: const TextStyle(
                          color: ShopTokens.sub,
                          fontSize: 9.5,
                          letterSpacing: 1.1,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (onWishlistToggle != null) ...[
                        const SizedBox(width: 6),
                        Semantics(
                          toggled: wishlisted,
                          child: IconButton(
                            visualDensity: VisualDensity.compact,
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(
                              minWidth: 40,
                              minHeight: 40,
                            ),
                            tooltip: wishlisted
                                ? 'Unfollow'.tr(context)
                                : 'Follow item'.tr(context),
                            onPressed: onWishlistToggle,
                            icon: Icon(
                              wishlisted
                                  ? Icons.bookmark
                                  : Icons.bookmark_border,
                              size: 18,
                              color: wishlisted
                                  ? ShopTokens.gold
                                  : ShopTokens.sub,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 10),
                  Semantics(
                    header: true,
                    headingLevel: 2,
                    child: Text(
                      item.name,
                      style: const TextStyle(
                        color: ShopTokens.text,
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        height: 1.15,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    item.desc,
                    style: const TextStyle(
                      color: ShopTokens.sub,
                      fontSize: 12.5,
                      height: 1.55,
                    ),
                  ),
                  const SizedBox(height: 18),
                  _RaceImpactBlock(
                    impact: itemRaceImpact(item, focus),
                    focus: focus,
                  ),
                  if (lines.isNotEmpty) ...[
                    _SectionLabel('BONUSES'.tr(context)),
                    ...lines.map((l) => StatBar(line: l)),
                  ],
                  if (equippedRival != null && equippedRival!.id != item.id)
                    _ComparisonBlock(item: item, rival: equippedRival!),
                  if (item.setId != null)
                    _SetProgressBlock(item: item, equippedIds: equippedIds),
                  const SizedBox(height: 8),
                ],
              ),
            ),
            _Actions(
              item: item,
              state: state,
              finalCost: finalCost,
              coins: coins,
              rarity: rarity,
              onBuy: onBuy,
              onEquip: onEquip,
              onUnequip: onUnequip,
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Text(
      text,
      style: const TextStyle(
        color: ShopTokens.sub,
        fontSize: 9.5,
        letterSpacing: 1.4,
        fontWeight: FontWeight.w800,
      ),
    ),
  );
}

class _DealPill extends StatelessWidget {
  const _DealPill();

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
    decoration: BoxDecoration(
      color: ShopTokens.deal.withValues(alpha: 0.2),
      borderRadius: BorderRadius.circular(5),
      border: Border.all(color: ShopTokens.deal),
    ),
    child: Text(
      'DAILY DEAL'.tr(context),
      style: const TextStyle(
        color: ShopTokens.deal,
        fontSize: 8.5,
        fontWeight: FontWeight.w900,
        letterSpacing: 0.8,
      ),
    ),
  );
}

/// Porovnání kus vs. kus — hráč musí vidět, jestli si polepší, ne to počítat.
class _ComparisonBlock extends StatelessWidget {
  const _ComparisonBlock({required this.item, required this.rival});

  final EquipItem item;
  final EquipItem rival;

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    void compare(
      String label,
      double a,
      double b, {
      bool lowerIsBetter = false,
      bool percent = true,
    }) {
      final diff = a - b;
      if (diff.abs() < 0.0001) return;
      final better = lowerIsBetter ? diff < 0 : diff > 0;
      final colour = better ? ShopTokens.good : ShopTokens.bad;
      final text = percent
          ? '${diff > 0 ? '+' : ''}${decimalNumber(diff * 100, 1)} %'
          : '${diff > 0 ? '+' : ''}${decimalNumber(diff * 1000, 0)} ms';
      rows.add(
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Row(
            children: [
              Icon(
                better ? Icons.arrow_upward : Icons.arrow_downward,
                size: 12,
                color: colour,
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: const TextStyle(color: ShopTokens.sub, fontSize: 12),
              ),
              const Spacer(),
              Text(
                text,
                style: TextStyle(
                  color: colour,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
      );
    }

    compare('Speed'.tr(context), item.speedMult, rival.speedMult);
    compare('Endurance'.tr(context), item.enduranceMult, rival.enduranceMult);
    compare('Strength'.tr(context), item.strengthMult, rival.strengthMult);
    compare(
      'Reaction'.tr(context),
      item.reactionBonus,
      rival.reactionBonus,
      lowerIsBetter: true,
      percent: false,
    );
    compare('Protection'.tr(context), item.injuryProtect, rival.injuryProtect);
    compare('Mental'.tr(context), item.mentalBonus, rival.mentalBonus);
    compare('XP'.tr(context), item.xpMult, rival.xpMult);

    if (rows.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(top: 18),
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.04),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.white.withValues(alpha: 0.07)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _SectionLabel(
              'DIFFERENCE VS: {name}'
                  .tr(context)
                  .replaceAll('{name}', rival.name.toUpperCase()),
            ),
            ...rows,
          ],
        ),
      ),
    );
  }
}

/// Postup v kolekci — kolik kusů setu chybí a co set přidá, až bude celý.
class _SetProgressBlock extends StatelessWidget {
  const _SetProgressBlock({required this.item, required this.equippedIds});

  final EquipItem item;
  final Set<String> equippedIds;

  @override
  Widget build(BuildContext context) {
    final set = kWardrobeSetById[item.setId];
    if (set == null) return const SizedBox.shrink();

    final worn = equippedSetPieces(set.id, equippedIds);
    final wouldWear = equippedIds.contains(item.id) ? worn : worn + 1;
    final alreadyComplete = worn >= set.requiredPieces;
    final complete = wouldWear >= set.requiredPieces;
    final progress = (wouldWear / set.requiredPieces).clamp(0.0, 1.0);
    final colour = complete ? ShopTokens.gold : ShopTokens.cyan;

    final bonuses = statLinesOf(
      EquipItem(
        id: set.id,
        name: set.name,
        category: 'Set',
        rarity: item.rarity,
        desc: '',
        unlockPrestige: 0,
        cost: 0,
        speedMult: set.speedMult,
        enduranceMult: set.enduranceMult,
        strengthMult: set.strengthMult,
        reactionBonus: set.reactionBonus,
        injuryProtect: set.injuryProtect,
        mentalBonus: set.mentalBonus,
        xpMult: set.xpMult,
      ),
    );

    return Padding(
      padding: const EdgeInsets.only(top: 18),
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
        decoration: BoxDecoration(
          color: colour.withValues(alpha: 0.07),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: colour.withValues(alpha: 0.3)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  complete ? Icons.workspace_premium : Icons.grid_view,
                  size: 13,
                  color: colour,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'COLLECTION {name}'.trWith({
                      'name': set.name.toUpperCase(),
                    }),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: colour,
                      fontSize: 9.5,
                      letterSpacing: 1.2,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                Text(
                  '$wouldWear/${set.requiredPieces}',
                  style: TextStyle(
                    color: colour,
                    fontSize: 12,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 4,
                backgroundColor: AppTheme.progressTrack,
                valueColor: AlwaysStoppedAnimation(colour),
                semanticsLabel: '${set.name}: $wouldWear/${set.requiredPieces}',
              ),
            ),
            const SizedBox(height: 8),
            Text(
              alreadyComplete
                  ? 'Collection complete — bonus is active.'.tr(context)
                  : complete
                  ? 'With this item the collection is complete — bonus activates.'
                        .tr(context)
                  : 'Missing {count} for collection bonus.'
                        .tr(context)
                        .replaceAll(
                          '{count}',
                          piecesWord(set.requiredPieces - wouldWear),
                        ),
              style: const TextStyle(
                color: ShopTokens.sub,
                fontSize: 11,
                height: 1.4,
              ),
            ),
            if (bonuses.isNotEmpty) ...[
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: bonuses
                    .map(
                      (b) => Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: b.colour.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          '${b.label} ${b.value}',
                          style: TextStyle(
                            color: b.colour,
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    )
                    .toList(),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Actions extends StatelessWidget {
  const _Actions({
    required this.item,
    required this.state,
    required this.finalCost,
    required this.coins,
    required this.rarity,
    required this.onBuy,
    required this.onEquip,
    required this.onUnequip,
  });

  final EquipItem item;
  final ItemState state;
  final int finalCost, coins;
  final Color rarity;
  final VoidCallback onBuy, onEquip, onUnequip;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      decoration: BoxDecoration(
        color: ShopTokens.ink.withValues(alpha: 0.7),
        border: Border(
          top: BorderSide(color: Colors.white.withValues(alpha: 0.07)),
        ),
      ),
      child: switch (state) {
        ItemState.locked => _ShopButton(
          label: 'UNLOCKS AT PRESTIGE {prestige}'
              .tr(context)
              .replaceAll('{prestige}', '${item.unlockPrestige}'),
          icon: Icons.lock,
          colour: ShopTokens.grey,
          onTap: null,
        ),
        ItemState.equipped => _ShopButton(
          label: 'UNEQUIP'.tr(context),
          icon: Icons.remove_circle_outline,
          colour: ShopTokens.grey,
          onTap: onUnequip,
        ),
        ItemState.owned => _ShopButton(
          label: item.isSponsored
              ? 'EQUIP (SPONSOR)'.tr(context)
              : 'EQUIP'.tr(context),
          icon: Icons.check_circle_outline,
          colour: rarity,
          onTap: onEquip,
        ),
        ItemState.buyable => _ShopButton(
          label: 'BUY & EQUIP · {cost}'
              .tr(context)
              .replaceAll('{cost}', groupedNumber(finalCost)),
          icon: Icons.shopping_bag_outlined,
          colour: ShopTokens.cyan,
          filled: true,
          onTap: onBuy,
        ),
        ItemState.unaffordable => _ShopButton(
          label: 'NEED {coins}'
              .tr(context)
              .replaceAll(
                '{coins}',
                coinsWord(finalCost - coins).toUpperCase(),
              ),
          icon: Icons.savings_outlined,
          colour: ShopTokens.grey,
          onTap: null,
        ),
      },
    );
  }
}

class _ShopButton extends StatelessWidget {
  const _ShopButton({
    required this.label,
    required this.icon,
    required this.colour,
    required this.onTap,
    this.filled = false,
  });

  final String label;
  final IconData icon;
  final Color colour;
  final VoidCallback? onTap;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    return CyraFocusableTap(
      semanticLabel: label,
      exposeDisabledSemantics: true,
      excludeSemantics: true,
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 50),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          gradient: enabled && filled
              ? LinearGradient(
                  colors: [
                    colour.withValues(alpha: 0.9),
                    Color.lerp(
                      colour,
                      Colors.white,
                      0.25,
                    )!.withValues(alpha: 0.75),
                  ],
                )
              : null,
          color: enabled && !filled
              ? colour.withValues(alpha: 0.14)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: enabled ? colour : ShopTokens.grey),
          boxShadow: enabled && filled
              ? [
                  BoxShadow(
                    color: colour.withValues(alpha: 0.35),
                    blurRadius: 18,
                    spreadRadius: -4,
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 16,
              color: filled && enabled
                  ? Colors.black
                  : (enabled ? colour : ShopTokens.sub),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                label,
                maxLines: MediaQuery.textScalerOf(context).scale(1) > 1.3
                    ? 2
                    : 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: filled && enabled
                      ? Colors.black
                      : (enabled ? colour : ShopTokens.sub),
                  fontSize: 13,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 0.7,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Zkouška kusu na figuríně — pulzuje slot, který se právě mění.
class _TryOn extends StatelessWidget {
  const _TryOn({required this.equippedIds, required this.item, this.pulse});

  final Set<String> equippedIds;
  final EquipItem item;
  final Animation<double>? pulse;

  @override
  Widget build(BuildContext context) {
    final animation = pulse;
    return Stack(
      children: [
        Positioned.fill(
          child: animation == null
              ? AthleteMannequin(equippedIds: equippedIds, preview: item)
              : AnimatedBuilder(
                  animation: animation,
                  builder: (context, _) => AthleteMannequin(
                    equippedIds: equippedIds,
                    preview: item,
                    highlightPhase: animation.value,
                  ),
                ),
        ),
        Positioned(
          left: 0,
          right: 0,
          top: 6,
          child: Text(
            'TRY ON'.tr(context),
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: ShopTokens.sub,
              fontSize: 8.5,
              letterSpacing: 1.4,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ],
    );
  }
}

/// Převod bonusů na sekundy a metry. Procenta v katalogu si sama o sobě
/// nikdo nepřeloží na výsledek závodu.
class _RaceImpactBlock extends StatelessWidget {
  const _RaceImpactBlock({required this.impact, required this.focus});

  final RaceImpact impact;
  final AthleteFocus focus;

  @override
  Widget build(BuildContext context) {
    if (impact.isNeutral) return const SizedBox.shrink();
    final colour = impact.better ? ShopTokens.good : ShopTokens.bad;

    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: colour.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: colour.withValues(alpha: 0.35)),
        ),
        child: Row(
          children: [
            Icon(focus.icon, size: 15, color: colour),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'ESTIMATED IMPACT · {focus}'
                        .tr(context)
                        .replaceAll('{focus}', focus.label.toUpperCase()),
                    style: const TextStyle(
                      color: ShopTokens.sub,
                      fontSize: 8.5,
                      letterSpacing: 1.1,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    impact.label,
                    style: TextStyle(
                      color: colour,
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
