import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../../localization/app_strings.dart';
import '../../../localization/czech_numbers.dart';
import '../../../localization/czech_plurals.dart';
import '../../../models/equipment_catalog.dart';
import '../../../theme/app_motion.dart';
import 'equipment_item_art.dart';
import 'shop_cards.dart';
import '../../cyra/cyra_focusable_tap.dart';

// ── Peněženka + síla výbavy ──────────────────────────────────────────────────
/// Hlavička obchodu: co má hráč za peníze, jakou prestiž a co mu právě dává
/// nasazená výbava. Bez tohohle se v obchodě nakupuje naslepo.
class LoadoutHeader extends StatelessWidget {
  const LoadoutHeader({
    super.key,
    required this.coins,
    required this.prestige,
    required this.totals,
    required this.onShowLoadout,
    required this.focus,
    required this.onFocusChanged,
  });

  final int coins;
  final int prestige;
  final LoadoutTotals totals;
  final VoidCallback onShowLoadout;
  final AthleteFocus focus;
  final ValueChanged<AthleteFocus> onFocusChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            ShopTokens.cyan.withValues(alpha: 0.10),
            ShopTokens.ink.withValues(alpha: 0.55),
          ],
        ),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: _HeaderMetric(
                  icon: Icons.bolt,
                  colour: ShopTokens.cyan,
                  label: 'GEAR POWER'.tr(),
                  value: '${totals.powerRating}',
                  caption: totals.activeSets.isEmpty
                      ? '${piecesWord(totals.itemCount)} nasazeno'
                      // Sloupec je úzký — delší text se ořízne třemi tečkami,
                      // proto zkrácené „1× kolekce" místo „bonus kolekce".
                      : '${piecesWord(totals.itemCount)} · '
                            '${totals.activeSets.length}× kolekce',
                ),
              ),
              _divider(),
              Expanded(
                child: _HeaderMetric(
                  icon: Icons.military_tech,
                  colour: ShopTokens.gold,
                  label: 'PRESTIGE'.tr(),
                  value: '$prestige',
                  caption: 'unlocks gear'.tr(),
                ),
              ),
              _divider(),
              Expanded(
                child: _HeaderMetric(
                  icon: Icons.monetization_on,
                  colour: ShopTokens.gold,
                  label: 'COINS'.tr(),
                  value: groupedNumber(coins),
                  caption: 'balance'.tr(),
                  countTo: coins,
                ),
              ),
              IconButton(
                onPressed: onShowLoadout,
                icon: const Icon(
                  Icons.checkroom,
                  color: ShopTokens.cyan,
                  size: 20,
                ),
                tooltip: 'Equipped gear'.tr(),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Flexible(
                child: Text(
                  'RECOMMENDED FOR'.tr(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: ShopTokens.sub,
                    fontSize: 8.5,
                    letterSpacing: 1,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              _focusPicker(context),
            ],
          ),
        ],
      ),
    );
  }

  Widget _focusPicker(BuildContext context) {
    return PopupMenuButton<AthleteFocus>(
      onSelected: onFocusChanged,
      color: const Color(0xFF0D1420),
      tooltip: 'Athlete Focus'.tr(),
      itemBuilder: (context) => [
        for (final option in AthleteFocus.values)
          PopupMenuItem(
            value: option,
            child: Row(
              children: [
                Icon(
                  option.icon,
                  size: 15,
                  color: option == focus ? ShopTokens.cyan : ShopTokens.sub,
                ),
                const SizedBox(width: 10),
                Text(
                  option.label,
                  style: TextStyle(
                    color: option == focus ? ShopTokens.cyan : ShopTokens.text,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
      ],
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.05),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(focus.icon, size: 12, color: ShopTokens.cyan),
            const SizedBox(width: 5),
            Text(
              focus.label,
              style: const TextStyle(
                color: ShopTokens.text,
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
              ),
            ),
            const Icon(Icons.expand_more, size: 12, color: ShopTokens.sub),
          ],
        ),
      ),
    );
  }

  Widget _divider() => Container(
    width: 1,
    height: 34,
    color: Colors.white.withValues(alpha: 0.07),
  );
}

class _HeaderMetric extends StatelessWidget {
  const _HeaderMetric({
    required this.icon,
    required this.colour,
    required this.label,
    required this.value,
    required this.caption,
    this.countTo,
  });

  final IconData icon;
  final Color colour;
  final String label, value, caption;

  /// Když je vyplněné, číslo se dopočítá animací z předchozí hodnoty.
  final int? countTo;

  @override
  Widget build(BuildContext context) {
    final target = countTo;
    final animate = target != null && !AppMotion.reduced(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Icon(icon, size: 12, color: colour),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: ShopTokens.sub,
                    fontSize: 8.5,
                    letterSpacing: 0.9,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 3),
          animate
              ? TweenAnimationBuilder<double>(
                  // TweenAnimationBuilder drží průběžnou hodnotu, takže se
                  // počítadlo při změně zůstatku dopočítá z aktuálního čísla.
                  tween: Tween(begin: 0, end: target.toDouble()),
                  duration: AppMotion.count,
                  builder: (context, v, _) =>
                      _valueText(groupedNumber(v.round())),
                )
              : _valueText(value),
          Text(
            caption,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: ShopTokens.sub, fontSize: 9),
          ),
        ],
      ),
    );
  }

  Widget _valueText(String v) => Text(
    v,
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    style: TextStyle(
      color: colour,
      fontSize: 19,
      fontWeight: FontWeight.w900,
      height: 1.1,
      fontFeatures: const [ui.FontFeature.tabularFigures()],
    ),
  );
}

// ── Nabídka dne ──────────────────────────────────────────────────────────────
/// Nabídka dne s odpočtem do půlnoci — důvod, proč se do obchodu vracet.
class DealBanner extends StatefulWidget {
  const DealBanner({
    super.key,
    required this.item,
    required this.discount,
    required this.finalCost,
    required this.affordable,
    required this.owned,
    required this.onTap,
    this.sheenAnimation,
  });

  final EquipItem item;
  final double discount;
  final int finalCost;
  final bool affordable;
  final bool owned;
  final VoidCallback onTap;
  final Animation<double>? sheenAnimation;

  @override
  State<DealBanner> createState() => _DealBannerState();
}

class _DealBannerState extends State<DealBanner> with WidgetsBindingObserver {
  Timer? _ticker;
  Duration _left = Duration.zero;
  bool _isResumed = true;
  bool _isRouteCurrent = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _recompute(notify: false);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _isRouteCurrent = ModalRoute.of(context)?.isCurrent ?? true;
    _syncTicker();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _isResumed = state == AppLifecycleState.resumed;
    _syncTicker();
    if (_isResumed && _isRouteCurrent && mounted) {
      _recompute();
    }
  }

  void _syncTicker() {
    final shouldRun = _isResumed && _isRouteCurrent;
    if (shouldRun && _ticker == null) {
      _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted || !_isResumed || !_isRouteCurrent) {
          _ticker?.cancel();
          _ticker = null;
          return;
        }
        if (AppMotion.pauseLiveUpdates.value) return;
        _recompute();
      });
    } else if (!shouldRun && _ticker != null) {
      _ticker?.cancel();
      _ticker = null;
    }
  }

  void _recompute({bool notify = true}) {
    final now = DateTime.now();
    final midnight = DateTime(
      now.year,
      now.month,
      now.day,
    ).add(const Duration(days: 1));
    final next = midnight.difference(now);
    if (!notify) {
      _left = next;
      return;
    }
    if (!mounted) return;
    setState(() => _left = next);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ticker?.cancel();
    super.dispose();
  }

  String get _countdown {
    final h = _left.inHours.toString().padLeft(2, '0');
    final m = (_left.inMinutes % 60).toString().padLeft(2, '0');
    final s = (_left.inSeconds % 60).toString().padLeft(2, '0');
    return '$h:$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final rarity = kRarityColour[item.rarity] ?? ShopTokens.grey;
    final narrow = MediaQuery.sizeOf(context).width < 360;

    return Semantics(
      container: true,
      button: true,
      label:
          'Nabídka dne: ${item.name}, '
          '${widget.owned ? 'už vlastníš' : 'cena ${widget.finalCost} mincí'}',
      onTap: widget.onTap,
      child: CyraFocusableTap(
        excludeSemantics: true,
        onTap: widget.onTap,
        child: Container(
          // Výška roste se systémovým písmem, jinak by text vytekl.
          height:
              146 * MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 2.0),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            gradient: LinearGradient(
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
              colors: [
                ShopTokens.deal.withValues(alpha: 0.22),
                rarity.withValues(alpha: 0.12),
                ShopTokens.ink.withValues(alpha: 0.6),
              ],
            ),
            border: Border.all(color: ShopTokens.deal.withValues(alpha: 0.55)),
            boxShadow: [
              BoxShadow(
                color: ShopTokens.deal.withValues(alpha: 0.18),
                blurRadius: 22,
                spreadRadius: -6,
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(22),
            child: Row(
              children: [
                // Vitrína kusu se štítkem — popisek je nad artem, takže
                // textovému sloupci nezabírá šířku ani na úzkém telefonu.
                SizedBox(
                  width: narrow ? 96 : 116,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      EquipmentItemArt(
                        item: item,
                        sheen: 0.35,
                        sheenAnimation: widget.sheenAnimation,
                      ),
                      Positioned(
                        top: 10,
                        left: 10,
                        child: Text(
                          'DAILY\nDEAL'.tr(),
                          style: const TextStyle(
                            color: ShopTokens.deal,
                            fontSize: 9,
                            height: 1.25,
                            letterSpacing: 1.2,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(4, 14, 14, 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2.5,
                              ),
                              decoration: BoxDecoration(
                                color: ShopTokens.deal,
                                borderRadius: BorderRadius.circular(5),
                              ),
                              child: Text(
                                '\u2212${(widget.discount * 100).round()} %',
                                style: const TextStyle(
                                  color: Colors.black,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w900,
                                  fontFeatures: [
                                    ui.FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ),
                            const Spacer(),
                            const Icon(
                              Icons.schedule,
                              size: 11,
                              color: ShopTokens.sub,
                            ),
                            const SizedBox(width: 4),
                            Flexible(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerRight,
                                child: Text(
                                  _countdown,
                                  maxLines: 1,
                                  style: const TextStyle(
                                    color: ShopTokens.sub,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    fontFeatures: [
                                      ui.FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          item.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: ShopTokens.text,
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Expanded(
                          child: Text(
                            item.desc,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: ShopTokens.sub,
                              fontSize: 11,
                              height: 1.35,
                            ),
                          ),
                        ),
                        Row(
                          children: [
                            Expanded(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerLeft,
                                child: widget.owned
                                    ? Text(
                                        'ALREADY OWNED'.tr(),
                                        style: const TextStyle(
                                          color: ShopTokens.sub,
                                          fontSize: 11,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      )
                                    : Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          PriceTag(
                                            cost: item.cost,
                                            finalCost: widget.finalCost,
                                            size: 15,
                                          ),
                                          if (!widget.affordable) ...[
                                            const SizedBox(width: 8),
                                            Text(
                                              'not enough coins yet'.tr(),
                                              style: const TextStyle(
                                                color: ShopTokens.sub,
                                                fontSize: 10.5,
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            RarityBadge(rarity: item.rarity, compact: true),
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
