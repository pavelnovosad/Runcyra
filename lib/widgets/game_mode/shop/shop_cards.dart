import 'dart:ui' as ui;
import 'package:flutter/material.dart';

import '../../../localization/czech_numbers.dart';
import '../../../localization/czech_plurals.dart';
import '../../../models/equipment_catalog.dart';
import '../../../models/shop_browsing.dart';
import '../../../theme/app_motion.dart';
import 'equipment_item_art.dart';
import '../../../localization/app_strings.dart';
import '../../cyra/cyra_focusable_tap.dart';
import '../../../theme/app_theme.dart';

// ── Tokeny obchodu ───────────────────────────────────────────────────────────
class ShopTokens {
  ShopTokens._();

  static const Color cyan = Color(0xFF00D1FA);
  static const Color gold = Color(0xFFFFD122);
  static const Color deal = Color(0xFFFF6B35);
  static const Color text = Color(0xFFE8EDF4);
  static const Color sub = Color(0xFF8A9BB5);
  static const Color grey = Color(0xFF3A4A60);
  static const Color ink = Color(0xFF070B12);
  static const Color good = Color(0xFF44CC88);
  static const Color bad = Color(0xFFFF5A72);
}

// ── Odznak vzácnosti ─────────────────────────────────────────────────────────
class RarityBadge extends StatelessWidget {
  const RarityBadge({super.key, required this.rarity, this.compact = false});

  final String rarity;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final colour = kRarityColour[rarity] ?? ShopTokens.sub;
    final label = kRarityLabel[rarity] ?? rarity.toUpperCase();
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 5 : 7,
        vertical: compact ? 1.5 : 3,
      ),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            colour.withValues(alpha: 0.30),
            colour.withValues(alpha: 0.10),
          ],
        ),
        borderRadius: BorderRadius.circular(5),
        border: Border.all(color: colour.withValues(alpha: 0.55)),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: colour,
          fontSize: compact ? 8 : 9,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.9,
        ),
      ),
    );
  }
}

// ── Cenovka ──────────────────────────────────────────────────────────────────
class PriceTag extends StatelessWidget {
  const PriceTag({
    super.key,
    required this.cost,
    required this.finalCost,
    this.size = 13,
  });

  final int cost;
  final int finalCost;
  final double size;

  @override
  Widget build(BuildContext context) {
    final discounted = finalCost < cost;
    // Při zvětšeném systémovém písmu zůstane cena čitelná s horizontálním posuvem.
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.monetization_on,
            color: discounted ? ShopTokens.deal : ShopTokens.gold,
            size: size,
          ),
          const SizedBox(width: 4),
          Text(
            groupedNumber(finalCost),
            style: TextStyle(
              color: discounted ? ShopTokens.deal : ShopTokens.gold,
              fontSize: size,
              fontWeight: FontWeight.w800,
              fontFeatures: const [ui.FontFeature.tabularFigures()],
            ),
          ),
          if (discounted) ...[
            const SizedBox(width: 5),
            Text(
              groupedNumber(cost),
              style: TextStyle(
                color: ShopTokens.sub,
                fontSize: size - 3,
                decoration: TextDecoration.lineThrough,
                fontFeatures: const [ui.FontFeature.tabularFigures()],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// ── Rozdíl proti nasazenému kusu ─────────────────────────────────────────────
/// Zelená šipka = kus je silnější než to, co má atlet právě ve slotu.
class UpgradeChip extends StatelessWidget {
  const UpgradeChip({super.key, required this.delta, this.compact = false});

  final double delta;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final better = delta > 0;
    final colour = better ? ShopTokens.good : ShopTokens.bad;
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 5 : 7,
        vertical: compact ? 1 : 2.5,
      ),
      decoration: BoxDecoration(
        color: colour.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(5),
        border: Border.all(color: colour.withValues(alpha: 0.45)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            better ? Icons.arrow_upward : Icons.arrow_downward,
            color: colour,
            size: compact ? 9 : 11,
          ),
          const SizedBox(width: 2),
          Text(
            decimalNumber(delta.abs(), 1),
            style: TextStyle(
              color: colour,
              fontSize: compact ? 9 : 10,
              fontWeight: FontWeight.w800,
              fontFeatures: const [ui.FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

// ── Pruh statistiky ──────────────────────────────────────────────────────────
class StatBar extends StatelessWidget {
  const StatBar({super.key, required this.line, this.animate = true});

  final StatLine line;
  final bool animate;

  @override
  Widget build(BuildContext context) {
    final reduced = AppMotion.reduced(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                line.label,
                style: const TextStyle(color: ShopTokens.sub, fontSize: 12),
              ),
              const Spacer(),
              Text(
                line.value,
                style: TextStyle(
                  color: line.colour,
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  fontFeatures: const [ui.FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: TweenAnimationBuilder<double>(
              tween: Tween(
                begin: animate && !reduced ? 0 : line.magnitude,
                end: line.magnitude,
              ),
              duration: reduced ? Duration.zero : AppMotion.medium,
              curve: AppMotion.emphasized,
              builder: (context, value, _) => LinearProgressIndicator(
                value: value,
                minHeight: 4,
                backgroundColor: SovereignColors.progressTrack,
                valueColor: AlwaysStoppedAnimation(line.colour),
                semanticsLabel: '${line.label}: ${line.value}',
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Karta položky ────────────────────────────────────────────────────────────
class ShopItemCard extends StatefulWidget {
  const ShopItemCard({
    super.key,
    required this.item,
    required this.state,
    required this.finalCost,
    required this.coins,
    required this.onTap,
    this.isDeal = false,
    this.upgradeDelta,
    this.selected = false,
    this.sheenAnimation,
    this.wishlisted = false,
  });

  final EquipItem item;
  final ItemState state;
  final int finalCost;

  /// Zůstatek hráče — karta z něj spočítá, kolik na kus chybí.
  final int coins;
  final VoidCallback onTap;
  final bool isDeal;

  /// Rozdíl síly proti kusu nasazenému ve stejném slotu; null = neporovnatelné.
  final double? upgradeDelta;
  final bool selected;

  /// Sdílená animace odlesku pro legendární a mýtické kusy.
  final Animation<double>? sheenAnimation;
  final bool wishlisted;

  @override
  State<ShopItemCard> createState() => _ShopItemCardState();
}

class _ShopItemCardState extends State<ShopItemCard> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final rarity = kRarityColour[item.rarity] ?? ShopTokens.grey;
    final tier = kRarityTier[item.rarity] ?? 0;
    final locked = widget.state == ItemState.locked;
    final equipped = widget.state == ItemState.equipped;
    final reduced = AppMotion.reduced(context);

    return Semantics(
      container: true,
      button: false,
      selected: widget.selected,
      checked: widget.selected,
      inMutuallyExclusiveGroup: true,
      label: _semanticsLabel(),
      onTap: widget.onTap,
      child: CyraFocusableTap(
        // Bez vyloučení potomků by čtečka přečetla nejdřív souvislý popis
        // a pak ještě jednou všechny útržky textu z karty.
        excludeSemantics: true,
        onTap: widget.onTap,
        onTapDown: (_) => setState(() => _pressed = true),
        onTapUp: (_) => setState(() => _pressed = false),
        onTapCancel: () => setState(() => _pressed = false),
        child: AnimatedScale(
          scale: _pressed && !reduced ? 0.97 : 1,
          duration: AppMotion.micro,
          child: AnimatedContainer(
            duration: AppMotion.fast,
            curve: AppMotion.standard,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  rarity.withValues(alpha: locked ? 0.05 : 0.13 + tier * 0.012),
                  ShopTokens.ink.withValues(alpha: 0.55),
                ],
              ),
              border: Border.all(
                color: widget.selected
                    ? rarity
                    : rarity.withValues(
                        alpha: locked ? 0.14 : 0.30 + tier * 0.05,
                      ),
                width: widget.selected ? 1.8 : 1,
              ),
              boxShadow: [
                if (widget.selected || (equipped && !reduced))
                  BoxShadow(
                    color: (equipped ? ShopTokens.cyan : rarity).withValues(
                      alpha: 0.28,
                    ),
                    blurRadius: 18,
                    spreadRadius: -2,
                  ),
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.30),
                  blurRadius: 14,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        flex: 60,
                        child: EquipmentItemArt(
                          item: item,
                          sheenAnimation: locked ? null : widget.sheenAnimation,
                          dimmed: locked,
                        ),
                      ),
                      Expanded(
                        flex: 40,
                        child: _buildInfo(context, rarity, locked),
                      ),
                    ],
                  ),
                  Positioned(
                    top: 8,
                    left: 8,
                    child: RarityBadge(rarity: item.rarity, compact: true),
                  ),
                  if (widget.isDeal)
                    const Positioned(top: 8, right: 8, child: _DealFlag()),
                  if (!widget.isDeal && equipped)
                    const Positioned(
                      top: 6,
                      right: 6,
                      child: _StateDot(
                        icon: Icons.check,
                        colour: ShopTokens.cyan,
                      ),
                    ),
                  if (!widget.isDeal && widget.state == ItemState.owned)
                    const Positioned(
                      top: 6,
                      right: 6,
                      child: _StateDot(
                        icon: Icons.inventory_2_outlined,
                        colour: ShopTokens.sub,
                      ),
                    ),
                  if (locked) Positioned.fill(child: _LockVeil(item: item)),
                  if (widget.wishlisted)
                    const Positioned(
                      bottom: 8,
                      right: 8,
                      child: Icon(
                        Icons.bookmark,
                        size: 13,
                        color: ShopTokens.gold,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Karta je vizuálně hustá — čtečce obrazovky předáme totéž slovy.
  String _semanticsLabel() {
    final item = widget.item;
    final stav = switch (widget.state) {
      ItemState.locked => 'zamčeno do prestiže ${item.unlockPrestige}',
      ItemState.equipped => 'nasazeno',
      ItemState.owned => 'vlastněno',
      ItemState.buyable => 'cena ${coinsWord(widget.finalCost)}',
      ItemState.unaffordable =>
        'nedostatek mincí, cena ${coinsWord(widget.finalCost)}',
    };
    final rarity = (kRarityLabel[item.rarity] ?? item.rarity).toLowerCase();
    return '${item.name}, ${categoryLabel(item.category)}, $rarity, $stav';
  }

  Widget _buildInfo(BuildContext context, Color rarity, bool locked) {
    final item = widget.item;
    return Container(
      padding: const EdgeInsets.fromLTRB(11, 8, 11, 10),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Colors.transparent, ShopTokens.ink.withValues(alpha: 0.72)],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          Text(
            item.name,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: locked ? ShopTokens.sub : ShopTokens.text,
              fontSize: 13,
              height: 1.2,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            categoryLabel(item.category).toUpperCase(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: ShopTokens.sub,
              fontSize: 9,
              letterSpacing: 1,
              fontWeight: FontWeight.w600,
            ),
          ),
          const Spacer(),
          Row(
            children: [
              Expanded(child: _statusLine(rarity)),
              if (widget.upgradeDelta != null &&
                  widget.upgradeDelta!.abs() >= 0.1)
                UpgradeChip(delta: widget.upgradeDelta!, compact: true),
            ],
          ),
        ],
      ),
    );
  }

  Widget _statusLine(Color rarity) {
    switch (widget.state) {
      case ItemState.equipped:
        return Text(
          'NASAZENO'.tr(),
          style: TextStyle(
            color: ShopTokens.cyan,
            fontSize: 11,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.5,
          ),
        );
      case ItemState.owned:
        return Text(
          'OWNED'.tr(),
          style: const TextStyle(
            color: ShopTokens.sub,
            fontSize: 11,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.5,
          ),
        );
      case ItemState.locked:
        return Row(
          children: [
            const Icon(Icons.lock, size: 11, color: ShopTokens.sub),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                'PRESTIGE {prestige}'.trWith({
                  'prestige': '${widget.item.unlockPrestige}',
                }),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: ShopTokens.sub,
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  fontFeatures: [ui.FontFeature.tabularFigures()],
                ),
              ),
            ),
          ],
        );
      case ItemState.buyable:
      case ItemState.unaffordable:
        if (widget.item.isSponsored) {
          return Text(
            'SPONSORED'.tr(),
            style: TextStyle(
              color: rarity,
              fontSize: 10,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.5,
            ),
          );
        }
        if (widget.state == ItemState.unaffordable) {
          // Barva ani průhlednost samy nestačí — přidáme i ikonu a text,
          // aby stav poznal i hráč, který barvy nerozliší.
          return Row(
            children: [
              const Icon(
                Icons.savings_outlined,
                size: 12,
                color: ShopTokens.sub,
              ),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  'need {coins} more'.trWith({
                    'coins': groupedNumber(widget.finalCost - widget.coins),
                  }),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: ShopTokens.sub,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    fontFeatures: [ui.FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ],
          );
        }
        return PriceTag(
          cost: widget.item.cost,
          finalCost: widget.finalCost,
          size: 12,
        );
    }
  }
}

class _DealFlag extends StatelessWidget {
  const _DealFlag();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: ShopTokens.deal.withValues(alpha: 0.22),
        borderRadius: BorderRadius.circular(5),
        border: Border.all(color: ShopTokens.deal),
      ),
      child: Text(
        'AKCE'.tr(),
        style: TextStyle(
          color: ShopTokens.deal,
          fontSize: 8,
          fontWeight: FontWeight.w900,
          letterSpacing: 0.6,
        ),
      ),
    );
  }
}

class _StateDot extends StatelessWidget {
  const _StateDot({required this.icon, required this.colour});

  final IconData icon;
  final Color colour;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: ShopTokens.ink.withValues(alpha: 0.75),
        shape: BoxShape.circle,
        border: Border.all(color: colour.withValues(alpha: 0.6)),
      ),
      child: Icon(icon, size: 11, color: colour),
    );
  }
}

class _LockVeil extends StatelessWidget {
  const _LockVeil({required this.item});

  final EquipItem item;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        color: ShopTokens.ink.withValues(alpha: 0.45),
        alignment: Alignment.center,
        child: Container(
          padding: const EdgeInsets.all(9),
          decoration: BoxDecoration(
            color: ShopTokens.ink.withValues(alpha: 0.7),
            shape: BoxShape.circle,
            border: Border.all(color: ShopTokens.grey),
          ),
          child: const Icon(Icons.lock, size: 16, color: ShopTokens.sub),
        ),
      ),
    );
  }
}
