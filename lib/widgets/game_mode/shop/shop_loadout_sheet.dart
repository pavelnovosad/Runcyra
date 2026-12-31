import 'package:flutter/material.dart';

import '../../../localization/app_strings.dart';
import '../../../localization/czech_numbers.dart';
import '../../../localization/czech_plurals.dart';
import '../../../models/equipment_catalog.dart';
import '../../../services/game_mode/shop_preferences.dart';
import 'athlete_mannequin.dart';
import 'equipment_item_art.dart';
import 'shop_cards.dart';
import '../../cyra/cyra_focusable_tap.dart';
import '../../../theme/app_theme.dart';

/// Přehled nasazené výbavy: figurína v aktuálním dresu, aktivní bonusy kolekcí,
/// seznam kusů po slotech a jednorázové doplnění nejlepším vlastněným kusem.
class LoadoutSheet extends StatelessWidget {
  const LoadoutSheet({
    super.key,
    required this.equippedIds,
    required this.totals,
    required this.onSelect,
    required this.onAutoEquip,
    required this.autoEquipGain,
    required this.presets,
    required this.onApplyPreset,
    required this.onSavePreset,
    required this.focus,
    required this.ownedCount,
  });

  final Set<String> equippedIds;
  final LoadoutTotals totals;
  final ValueChanged<EquipItem> onSelect;
  final VoidCallback onAutoEquip;

  /// O kolik bodů síly by si hráč polepšil, kdyby nasadil nejlepší vlastněné
  /// kusy. Nula znamená, že už má optimum.
  final int autoEquipGain;

  /// Uložené výbavy — prázdné sloty se nabídnou k uložení té současné.
  final List<LoadoutPreset> presets;
  final ValueChanged<int> onApplyPreset;
  final ValueChanged<int> onSavePreset;

  /// Zaměření atleta — podle něj se přepočítá dopad výbavy na závod.
  final AthleteFocus focus;

  /// Kolik kusů katalogu už hráč vlastní.
  final int ownedCount;

  @override
  Widget build(BuildContext context) {
    final items =
        equippedIds
            .map((id) => kEquipmentById[id])
            .whereType<EquipItem>()
            .toList()
          ..sort((a, b) => b.power.compareTo(a.power));

    return Container(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 24),
      decoration: BoxDecoration(
        color: const Color(0xFF080D15),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            height: 190,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 108,
                  child: AthleteMannequin(equippedIds: equippedIds),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _Summary(totals: totals, focus: focus),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          _CollectionProgress(ownedCount: ownedCount),
          const SizedBox(height: 12),
          _PresetRow(
            presets: presets,
            onApply: onApplyPreset,
            onSave: onSavePreset,
          ),
          const SizedBox(height: 12),
          if (autoEquipGain > 0)
            _AutoEquipBanner(gain: autoEquipGain, onTap: onAutoEquip),
          if (items.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 22),
              child: Text(
                'Nothing equipped yet.'.tr(context),
                style: const TextStyle(color: ShopTokens.sub, fontSize: 13),
              ),
            )
          else
            Flexible(
              child: SizedBox(
                height: (items.length * 78.0).clamp(
                  0.0,
                  MediaQuery.sizeOf(context).height * 0.45,
                ),
                child: ListView.separated(
                  padding: const EdgeInsets.only(top: 4),
                  itemCount: items.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, i) => _LoadoutRow(
                    item: items[i],
                    onTap: () => onSelect(items[i]),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary({required this.totals, required this.focus});

  final LoadoutTotals totals;
  final AthleteFocus focus;

  @override
  Widget build(BuildContext context) {
    final lines = <_SummaryLine>[
      if (totals.speedMult != 1)
        _SummaryLine(
          'Speed'.tr(context),
          '+${decimalNumber((totals.speedMult - 1) * 100, 1)} %',
          const Color(0xFF00D1FA),
        ),
      if (totals.enduranceMult != 1)
        _SummaryLine(
          'Endurance'.tr(context),
          '+${decimalNumber((totals.enduranceMult - 1) * 100, 1)} %',
          const Color(0xFF4FA8FF),
        ),
      if (totals.reactionBonus != 0)
        _SummaryLine(
          'Reaction'.tr(context),
          '${decimalNumber(totals.reactionBonus * 1000, 0)} ms',
          const Color(0xFFFFD122),
        ),
      if (totals.injuryProtect != 0)
        _SummaryLine(
          'Protection'.tr(context),
          '+${decimalNumber(totals.injuryProtect * 100, 0)} %',
          ShopTokens.good,
        ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          headingLevel: 3,
          child: Text(
            'EQUIPPED LOADOUT'.tr(context),
            style: const TextStyle(
              color: ShopTokens.text,
              fontSize: 13,
              fontWeight: FontWeight.w900,
              letterSpacing: 1,
            ),
          ),
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            const Icon(Icons.bolt, size: 16, color: ShopTokens.cyan),
            const SizedBox(width: 4),
            Text(
              '${totals.powerRating}',
              style: const TextStyle(
                color: ShopTokens.cyan,
                fontSize: 24,
                fontWeight: FontWeight.w900,
                height: 1.1,
              ),
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                // Skloňování podle počtu: 1 bod, 3 body, 9 bodů síly.
                '${pointsWord(totals.powerRating).split(' ').last} ${'power'.tr(context)}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: ShopTokens.sub, fontSize: 11),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        _ImpactLine(impact: loadoutRaceImpact(totals, focus)),
        const SizedBox(height: 6),
        for (final line in lines.take(3))
          Padding(
            padding: const EdgeInsets.only(bottom: 3),
            child: Row(
              children: [
                Text(
                  line.label,
                  style: const TextStyle(color: ShopTokens.sub, fontSize: 11),
                ),
                const Spacer(),
                Text(
                  line.value,
                  style: TextStyle(
                    color: line.colour,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
        if (totals.activeSets.isNotEmpty) ...[
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: totals.activeSets
                .map(
                  (s) => Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 2.5,
                    ),
                    decoration: BoxDecoration(
                      color: ShopTokens.gold.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(
                        color: ShopTokens.gold.withValues(alpha: 0.4),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.workspace_premium,
                          size: 10,
                          color: ShopTokens.gold,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          s.name,
                          style: const TextStyle(
                            color: ShopTokens.gold,
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                )
                .toList(),
          ),
        ],
      ],
    );
  }
}

class _SummaryLine {
  const _SummaryLine(this.label, this.value, this.colour);

  final String label, value;
  final Color colour;
}

class _AutoEquipBanner extends StatelessWidget {
  const _AutoEquipBanner({required this.gain, required this.onTap});

  final int gain;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: CyraFocusableTap(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: ShopTokens.good.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: ShopTokens.good.withValues(alpha: 0.45)),
          ),
          child: Row(
            children: [
              const Icon(Icons.auto_fix_high, size: 16, color: ShopTokens.good),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Equip best owned · +{gain} power'
                      .tr(context)
                      .replaceAll('{gain}', '$gain'),
                  style: const TextStyle(
                    color: ShopTokens.good,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const Icon(Icons.chevron_right, size: 18, color: ShopTokens.good),
            ],
          ),
        ),
      ),
    );
  }
}

class _LoadoutRow extends StatelessWidget {
  const _LoadoutRow({required this.item, required this.onTap});

  final EquipItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final rarity = kRarityColour[item.rarity] ?? ShopTokens.grey;
    return CyraFocusableTap(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.04),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: rarity.withValues(alpha: 0.25)),
        ),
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
                children: [
                  Text(
                    item.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: ShopTokens.text,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    categoryLabel(item.category).toUpperCase(),
                    style: const TextStyle(
                      color: ShopTokens.sub,
                      fontSize: 9,
                      letterSpacing: 0.9,
                    ),
                  ),
                ],
              ),
            ),
            RarityBadge(rarity: item.rarity, compact: true),
          ],
        ),
      ),
    );
  }
}

/// Řada uložených výbav. Klepnutí nasadí, ikonka uloží tu současnou —
/// přepínání mezi sprinterskou a vytrvaleckou sadou na dvě klepnutí.
class _PresetRow extends StatelessWidget {
  const _PresetRow({
    required this.presets,
    required this.onApply,
    required this.onSave,
  });

  final List<LoadoutPreset> presets;
  final ValueChanged<int> onApply, onSave;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var i = 0; i < ShopPreferences.presetSlots; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
            child: _PresetSlot(
              index: i,
              preset: i < presets.length ? presets[i] : null,
              onApply: () => onApply(i),
              onSave: () => onSave(i),
            ),
          ),
        ],
      ],
    );
  }
}

class _PresetSlot extends StatelessWidget {
  const _PresetSlot({
    required this.index,
    required this.preset,
    required this.onApply,
    required this.onSave,
  });

  final int index;
  final LoadoutPreset? preset;
  final VoidCallback onApply, onSave;

  @override
  Widget build(BuildContext context) {
    // Zástupný slot (vyplněná mezera po uložení do vyššího indexu) je prázdný
    // a musí se tak i chovat — jinak by nabízel nasazení ničeho.
    final candidate = preset;
    final saved = candidate == null || candidate.itemIds.isEmpty
        ? null
        : candidate;
    return Container(
      constraints: const BoxConstraints(minHeight: 46),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: saved == null
            ? Colors.white.withValues(alpha: 0.03)
            : ShopTokens.cyan.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: saved == null
              ? Colors.white.withValues(alpha: 0.08)
              : ShopTokens.cyan.withValues(alpha: 0.45),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: CyraFocusableTap(
              semanticLabel: saved == null
                  ? 'Loadout {n} — save current loadout'
                        .tr(context)
                        .replaceAll('{n}', '${index + 1}')
                  : '{name} — equip loadout'
                        .tr(context)
                        .replaceAll('{name}', saved.name),
              excludeSemantics: true,
              borderRadius: BorderRadius.circular(10),
              onTap: saved == null ? onSave : onApply,
              child: Row(
                children: [
                  Icon(
                    saved == null ? Icons.add : Icons.bookmark_added,
                    size: 14,
                    color: saved == null ? ShopTokens.sub : ShopTokens.cyan,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          saved?.name ??
                              'Loadout {n}'
                                  .tr(context)
                                  .replaceAll('{n}', '${index + 1}'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: saved == null
                                ? ShopTokens.sub
                                : ShopTokens.text,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          saved == null
                              ? 'save'.tr(context)
                              : piecesWord(saved.itemIds.length),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: ShopTokens.sub,
                            fontSize: 9.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (saved != null)
            CyraFocusableTap(
              semanticLabel: 'Overwrite loadout {name} with current'
                  .tr(context)
                  .replaceAll('{name}', saved.name),
              borderRadius: BorderRadius.circular(10),
              onTap: onSave,
              child: const SizedBox(
                // Dotykový cíl musí být sáhnutelný i vedle většího
                // tlačítka pro nasazení.
                width: 40,
                height: 40,
                child: Icon(
                  Icons.save_outlined,
                  size: 15,
                  color: ShopTokens.sub,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Dopad celé nasazené výbavy převedený na sekundy nebo metry.
class _ImpactLine extends StatelessWidget {
  const _ImpactLine({required this.impact});

  final RaceImpact impact;

  @override
  Widget build(BuildContext context) {
    if (impact.isNeutral) return const SizedBox.shrink();
    final colour = impact.better ? ShopTokens.good : ShopTokens.bad;
    return Row(
      children: [
        Icon(Icons.speed, size: 12, color: colour),
        const SizedBox(width: 5),
        Flexible(
          child: Text(
            impact.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: colour,
              fontSize: 12,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ],
    );
  }
}

/// Postup sbírky — kolik kusů katalogu hráč vlastní.
class _CollectionProgress extends StatelessWidget {
  const _CollectionProgress({required this.ownedCount});

  final int ownedCount;

  @override
  Widget build(BuildContext context) {
    final total = kEquipmentCatalog.length;
    final ratio = total == 0 ? 0.0 : (ownedCount / total).clamp(0.0, 1.0);
    final percent = (ratio * 100).round();

    return Semantics(
      excludeSemantics: true,
      label: 'Collection: {owned} of {total}, {percent} percent'
          .tr(context)
          .replaceAll('{owned}', '$ownedCount')
          .replaceAll('{total}', piecesWord(total))
          .replaceAll('{percent}', '$percent'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.grid_view, size: 12, color: ShopTokens.sub),
              const SizedBox(width: 5),
              Text(
                'COLLECTION'.tr(context),
                style: const TextStyle(
                  color: ShopTokens.sub,
                  fontSize: 8.5,
                  letterSpacing: 1.2,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const Spacer(),
              Text(
                '${groupedNumber(ownedCount)} / ${groupedNumber(total)}'
                ' · $percent %',
                style: const TextStyle(
                  color: ShopTokens.text,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: LinearProgressIndicator(
              value: ratio,
              minHeight: 4,
              backgroundColor: AppTheme.progressTrack,
              valueColor: const AlwaysStoppedAnimation(ShopTokens.gold),
              semanticsLabel: 'Collection progress',
            ),
          ),
        ],
      ),
    );
  }
}
