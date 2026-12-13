import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../localization/czech_numbers.dart';

import 'athlete_wardrobe_catalog.dart';
import 'equipment_catalog_data.dart';

// Datová tabulka je v samostatném souboru, ale pro volající je to jeden celek.
export 'equipment_catalog_data.dart';

/// Jedna položka obchodu / šatníku. Šatník se generuje z
/// `blender_athlete/kit_catalog.py`, zbytek katalogu je herní výbava.
@immutable
class EquipItem {
  const EquipItem({
    required this.id,
    required this.name,
    required this.category,
    required this.rarity,
    required this.desc,
    required this.unlockPrestige,
    required this.cost,
    this.setId,
    this.colorHex,
    this.speedMult = 1.0,
    this.enduranceMult = 1.0,
    this.strengthMult = 1.0,
    this.reactionBonus = 0.0,
    this.injuryProtect = 0.0,
    this.mentalBonus = 0.0,
    this.xpMult = 1.0,
  });

  final String id, name, category, rarity, desc;
  final String? setId, colorHex;
  final int unlockPrestige, cost;
  final double speedMult, enduranceMult, strengthMult;
  final double reactionBonus, injuryProtect, mentalBonus, xpMult;

  /// Sponzorské kusy se nekupují — odemyká je prestiž.
  bool get isSponsored => cost == 0;

  /// Souhrnný „power“ index položky. Slouží k řazení podle dopadu a k tomu,
  /// aby šlo porovnat kus s tím, co má atlet právě nasazené.
  double get power =>
      (speedMult - 1) * 260 +
      (enduranceMult - 1) * 190 +
      (strengthMult - 1) * 150 +
      (-reactionBonus) * 900 +
      injuryProtect * 55 +
      mentalBonus * 45 +
      (xpMult - 1) * 70;

  /// Síla kusu vážená zaměřením atleta. Sprinterovi je vytrvalostní bonus
  /// skoro k ničemu — doporučení i porovnání proto počítají s váhami.
  double powerFor(AthleteFocus focus) {
    final w = focus.weights;
    return (speedMult - 1) * 260 * w.speed +
        (enduranceMult - 1) * 190 * w.endurance +
        (strengthMult - 1) * 150 * w.strength +
        (-reactionBonus) * 900 * w.reaction +
        injuryProtect * 55 * w.injury +
        mentalBonus * 45 * w.mental +
        (xpMult - 1) * 70;
  }

  /// Akcentní barva pro vykreslení kusu. Šatník má vlastní hex z katalogu,
  /// zbytek se odvozuje z názvu kolekce v ID (neon, gold, dragon, …).
  Color get accent {
    final hex = colorHex;
    if (hex != null && hex.length == 7) {
      return Color(int.parse('FF${hex.substring(1)}', radix: 16));
    }
    for (final entry in _themeAccents.entries) {
      if (id.contains(entry.key)) return entry.value;
    }
    return kRarityColour[rarity] ?? const Color(0xFF8A9BB5);
  }

  static const Map<String, Color> _themeAccents = {
    'neon': Color(0xFF5AC8FA),
    'steam': Color(0xFFC98B4B),
    'gold': Color(0xFFFFD122),
    'dragon': Color(0xFFFF5A2A),
    'valkyrie': Color(0xFFDCE6FF),
    'solar': Color(0xFFFF9E2C),
    'void': Color(0xFF8A6BFF),
    'frost': Color(0xFF7FE3FF),
    'emerald': Color(0xFF34D399),
    'magma': Color(0xFFFF4D2E),
    'hermes': Color(0xFFFFE08A),
    'cyber': Color(0xFF3BE8FF),
    'ninja': Color(0xFF7C8AA5),
    'quantum': Color(0xFF9B6BFF),
    'alien': Color(0xFF7CFF6B),
    'robot': Color(0xFFB0BEC5),
    'gladiator': Color(0xFFD9A441),
    'cosmo': Color(0xFFE6F0FF),
    'spectre': Color(0xFF6E7BA8),
    'dark_angel': Color(0xFFB388FF),
    'phoenix': Color(0xFFFF6D2E),
    'diamond': Color(0xFF70F4FF),
    'titan': Color(0xFFFF8C42),
    'sonic': Color(0xFF00F0FF),
    'apollo': Color(0xFFFDE047),
    'nomad': Color(0xFFF59E0B),
    'hyperion': Color(0xFFEC4899),
    'valhalla': Color(0xFF10B981),
    'celestial': Color(0xFF38BDF8),
    'chronos': Color(0xFFF59E0B),
    'solaris': Color(0xFFFBBF24),
    'tempest': Color(0xFF06B6D4),
    'aether': Color(0xFF818CF8),
    'vanguard': Color(0xFFEF4444),
    'olympia': Color(0xFFEAB308),
    'zenith': Color(0xFF14B8A6),
    'atlas': Color(0xFFF97316),
    'zephyr': Color(0xFF67E8F9),
    'spartan': Color(0xFFF59E0B),
    'stratos': Color(0xFF38BDF8),
    'altitude': Color(0xFF38BDF8),
    'vulcan': Color(0xFFFB923C),
    'bohemia': Color(0xFF93C5FD),
    'aurora': Color(0xFF6EE7B7),
    'imperium': Color(0xFFFDE047),
    'velocity': Color(0xFF38BDF8),
    'nordic': Color(0xFFD6E4F0),
    'solstice': Color(0xFFFACC15),
    'maple': Color(0xFFDC2626),
    'southern': Color(0xFFF59E0B),
    'kalahari': Color(0xFF38BDF8),
    'carib': Color(0xFF14B8A6),
  };
}

// ── Vzácnosti ────────────────────────────────────────────────────────────────
const Map<String, Color> kRarityColour = {
  'common': Color(0xFF8A9BB5),
  'rare': Color(0xFF4FA8FF),
  'epic': Color(0xFFBB6EFF),
  'championship': Color(0xFFFFD122),
  'legendary': Color(0xFFFF2A85),
  'mythic': Color(0xFF9B6BFF),
};

const Map<String, String> kRarityLabel = {
  'common': 'BĚŽNÉ',
  'rare': 'VZÁCNÉ',
  'epic': 'EPICKÉ',
  'championship': 'ŠAMPIONÁT',
  'legendary': 'LEGENDÁRNÍ',
  'mythic': 'MYTICKÉ',
};

/// Pořadí pro řazení a pro sílu vizuálního rámu.
const Map<String, int> kRarityTier = {
  'common': 0,
  'rare': 1,
  'epic': 2,
  'championship': 3,
  'legendary': 4,
  'mythic': 5,
};

/// Sloty šatníku jsou výhradní — jeden dres, jedny trenýrky, jedny boty.
/// Ostatní kategorie výhradní nejsou; jejich pravidla drží herní vrstva.
const Set<String> kWardrobeSlots = {
  'Singlet',
  'Shorts',
  'Socks',
  'Shoes',
  'Sleeve',
  'Bib',
};

const Map<String, String> kCategoryLabel = {
  'Spikes': 'Tretry',
  'Blocks': 'Bloky',
  'Kit': 'Závodní obleky',
  'Compression': 'Komprese',
  'TrainingShoe': 'Tréninková obuv',
  'Nutrition': 'Výživa',
  'Wearable': 'Senzory',
  'Avatar': 'Postavy',
  'Hurdles': 'Překážky',
  'Implements': 'Náčiní',
  'Singlet': 'Dresy',
  'Shorts': 'Trenýrky',
  'Socks': 'Ponožky',
  'Shoes': 'Boty',
  'Sleeve': 'Návleky',
  'Bib': 'Startovní čísla',
};

/// Obchod je rozdělený do pěti pultů místo šestnácti záložek.
@immutable
class ShopSection {
  const ShopSection({
    required this.id,
    required this.label,
    required this.icon,
    required this.categories,
  });

  final String id;
  final String label;
  final IconData icon;
  final List<String> categories;
}

const List<ShopSection> kShopSections = [
  ShopSection(
    id: 'featured',
    label: 'Výběr dne',
    icon: Icons.auto_awesome,
    categories: <String>[],
  ),
  ShopSection(
    id: 'race',
    label: 'Závodní výbava',
    icon: Icons.directions_run,
    categories: ['Spikes', 'Blocks', 'Kit', 'TrainingShoe', 'Compression'],
  ),
  ShopSection(
    id: 'wardrobe',
    label: 'Šatník',
    icon: Icons.checkroom,
    categories: ['Singlet', 'Shorts', 'Socks', 'Shoes', 'Sleeve', 'Bib'],
  ),
  ShopSection(
    id: 'support',
    label: 'Podpora',
    icon: Icons.monitor_heart,
    categories: ['Nutrition', 'Wearable'],
  ),
  ShopSection(
    id: 'arena',
    label: 'Aréna & postavy',
    icon: Icons.stadium,
    categories: ['Avatar', 'Hurdles', 'Implements'],
  ),
];

String categoryLabel(String category) => kCategoryLabel[category] ?? category;

final Map<String, EquipItem> kEquipmentById = {
  for (final item in kEquipmentCatalog) item.id: item,
};

final Map<String, WardrobeSet> kWardrobeSetById = {
  for (final set in kWardrobeSets) set.id: set,
};

/// Kolik kusů dané kolekce má atlet právě na sobě.
int equippedSetPieces(String setId, Set<String> equippedIds) {
  var count = 0;
  for (final id in equippedIds) {
    if (kEquipmentById[id]?.setId == setId) count++;
  }
  return count;
}

// ── Souhrn loadoutu ──────────────────────────────────────────────────────────
/// Sečtená bilance všeho, co má atlet nasazené — včetně setových bonusů.
/// Multiplikativní hodnoty se násobí, aditivní sčítají; přesně jak je počítá
/// simulace závodu.
@immutable
class LoadoutTotals {
  const LoadoutTotals({
    required this.speedMult,
    required this.enduranceMult,
    required this.strengthMult,
    required this.reactionBonus,
    required this.injuryProtect,
    required this.mentalBonus,
    required this.xpMult,
    required this.activeSets,
    required this.itemCount,
  });

  final double speedMult, enduranceMult, strengthMult;
  final double reactionBonus, injuryProtect, mentalBonus, xpMult;
  final List<WardrobeSet> activeSets;
  final int itemCount;

  static const LoadoutTotals empty = LoadoutTotals(
    speedMult: 1,
    enduranceMult: 1,
    strengthMult: 1,
    reactionBonus: 0,
    injuryProtect: 0,
    mentalBonus: 0,
    xpMult: 1,
    activeSets: <WardrobeSet>[],
    itemCount: 0,
  );

  /// Jedno číslo do hlavičky obchodu — „síla výbavy“ v bodech.
  int get powerRating =>
      ((speedMult - 1) * 2600 +
              (enduranceMult - 1) * 1900 +
              (strengthMult - 1) * 1500 +
              (-reactionBonus) * 9000 +
              injuryProtect * 550 +
              mentalBonus * 450 +
              (xpMult - 1) * 700)
          .round();

  /// Síla celého loadoutu vážená zaměřením atleta.
  int powerRatingFor(AthleteFocus focus) {
    final w = focus.weights;
    return ((speedMult - 1) * 2600 * w.speed +
            (enduranceMult - 1) * 1900 * w.endurance +
            (strengthMult - 1) * 1500 * w.strength +
            (-reactionBonus) * 9000 * w.reaction +
            injuryProtect * 550 * w.injury +
            mentalBonus * 450 * w.mental +
            (xpMult - 1) * 700)
        .round();
  }

  static LoadoutTotals of(Set<String> equippedIds) {
    if (equippedIds.isEmpty) return empty;

    var speed = 1.0, endurance = 1.0, strength = 1.0, xp = 1.0;
    var reaction = 0.0, injury = 0.0, mental = 0.0;
    var count = 0;
    final setCounts = <String, int>{};

    for (final id in equippedIds) {
      final item = kEquipmentById[id];
      if (item == null) continue;
      count++;
      speed *= item.speedMult;
      endurance *= item.enduranceMult;
      strength *= item.strengthMult;
      xp *= item.xpMult;
      reaction += item.reactionBonus;
      injury += item.injuryProtect;
      mental += item.mentalBonus;
      final setId = item.setId;
      if (setId != null) {
        setCounts[setId] = (setCounts[setId] ?? 0) + 1;
      }
    }

    final active = <WardrobeSet>[];
    setCounts.forEach((setId, pieces) {
      final set = kWardrobeSetById[setId];
      if (set == null || pieces < set.requiredPieces) return;
      active.add(set);
      speed *= set.speedMult;
      endurance *= set.enduranceMult;
      strength *= set.strengthMult;
      xp *= set.xpMult;
      reaction += set.reactionBonus;
      injury += set.injuryProtect;
      mental += set.mentalBonus;
    });

    return LoadoutTotals(
      speedMult: speed,
      enduranceMult: endurance,
      strengthMult: strength,
      reactionBonus: reaction,
      injuryProtect: injury,
      mentalBonus: mental,
      xpMult: xp,
      activeSets: active,
      itemCount: count,
    );
  }
}

// ── Statistiky položky ───────────────────────────────────────────────────────
/// Jeden řádek bonusu připravený k vykreslení (label, hodnota, barva, váha).
@immutable
class StatLine {
  const StatLine({
    required this.label,
    required this.value,
    required this.colour,
    required this.magnitude,
  });

  final String label;
  final String value;
  final Color colour;

  /// 0–1, jak silný bonus je vůči ostatním v katalogu. Řídí délku pruhu.
  final double magnitude;
}

List<StatLine> statLinesOf(EquipItem item) {
  final lines = <StatLine>[];
  void add(String label, double raw, String value, Color colour, double scale) {
    if (raw == 0) return;
    lines.add(
      StatLine(
        label: label,
        value: value,
        colour: colour,
        magnitude: (raw.abs() / scale).clamp(0.08, 1.0),
      ),
    );
  }

  add(
    'Rychlost',
    item.speedMult - 1,
    '+${decimalNumber((item.speedMult - 1) * 100, 1)} %',
    const Color(0xFF00D1FA),
    0.04,
  );
  add(
    'Vytrvalost',
    item.enduranceMult - 1,
    '+${decimalNumber((item.enduranceMult - 1) * 100, 1)} %',
    const Color(0xFF4FA8FF),
    0.04,
  );
  add(
    'Síla',
    item.strengthMult - 1,
    '+${decimalNumber((item.strengthMult - 1) * 100, 1)} %',
    const Color(0xFFFF6B35),
    0.08,
  );
  add(
    'Reakce',
    item.reactionBonus,
    '${decimalNumber(item.reactionBonus * 1000, 0)} ms',
    const Color(0xFFFFD122),
    0.012,
  );
  add(
    'Odolnost',
    item.injuryProtect,
    '+${decimalNumber(item.injuryProtect * 100, 0)} %',
    const Color(0xFF44CC88),
    0.12,
  );
  add(
    'Psychika',
    item.mentalBonus,
    '+${decimalNumber(item.mentalBonus * 100, 0)} %',
    const Color(0xFFBB6EFF),
    0.10,
  );
  add(
    'XP',
    item.xpMult - 1,
    '+${decimalNumber((item.xpMult - 1) * 100, 0)} %',
    const Color(0xFFFFD122),
    0.10,
  );
  return lines;
}

// ── Komplety kolekcí ─────────────────────────────────────────────────────────
/// Sleva za dokoupení zbytku kolekce najednou.
const double kBundleDiscount = 0.15;

/// Nabídka „dokup zbytek kolekce“. Vzniká jen tehdy, když hráči chybí aspoň
/// dva kusy a všechny má odemčené — jinak by ji nemohl koupit.
@immutable
class SetBundle {
  const SetBundle({
    required this.set,
    required this.missing,
    required this.ownedPieces,
  });

  final WardrobeSet set;
  final List<EquipItem> missing;

  /// Kolik kusů kolekce už hráč vlastní.
  final int ownedPieces;

  int get fullPrice => missing.fold(0, (sum, item) => sum + item.cost);

  int get bundlePrice => (fullPrice * (1 - kBundleDiscount)).round();

  int get savings => fullPrice - bundlePrice;

  /// Reprezentativní kus pro vykreslení — nejsilnější z chybějících.
  EquipItem get showcase =>
      missing.reduce((a, b) => a.power >= b.power ? a : b);
}

List<SetBundle> availableBundles({
  required Set<String> ownedIds,
  required int prestige,
}) {
  // Katalog se projde jednou a rozdělí po kolekcích; dřív se procházel celý
  // znovu pro každý z dvanácti setů.
  final bySet = <String, List<EquipItem>>{};
  for (final item in kEquipmentCatalog) {
    final setId = item.setId;
    if (setId == null) continue;
    bySet.putIfAbsent(setId, () => <EquipItem>[]).add(item);
  }

  final bundles = <SetBundle>[];
  for (final set in kWardrobeSets) {
    final pieces = bySet[set.id];
    if (pieces == null || pieces.isEmpty) continue;
    // Kolekci, která v katalogu nemá dost kusů, nejde dokončit — nemá smysl
    // slibovat setový bonus.
    if (pieces.length < set.requiredPieces) continue;

    final missing = pieces
        .where((e) => e.cost > 0 && !ownedIds.contains(e.id))
        .toList();
    if (missing.length < 2) continue;
    if (missing.any((e) => e.unlockPrestige > prestige)) continue;

    bundles.add(
      SetBundle(
        set: set,
        missing: missing..sort((a, b) => b.power.compareTo(a.power)),
        ownedPieces: pieces.length - missing.length,
      ),
    );
  }
  // Cena se spočítá jednou dopředu; `bundlePrice` uvnitř porovnávače by
  // pro každý pár znovu sčítal ceny všech chybějících kusů.
  final prices = {
    for (final bundle in bundles) bundle.set.id: bundle.bundlePrice,
  };
  bundles.sort((a, b) => prices[a.set.id]!.compareTo(prices[b.set.id]!));
  return bundles;
}

// ── Zaměření atleta ──────────────────────────────────────────────────────────
/// Váhy jednotlivých statistik pro dané zaměření.
@immutable
class FocusWeights {
  const FocusWeights({
    required this.speed,
    required this.endurance,
    required this.strength,
    required this.reaction,
    required this.injury,
    required this.mental,
  });

  final double speed, endurance, strength, reaction, injury, mental;
}

/// Na co atlet trénuje. Řídí doporučení v obchodě, ne herní pravidla.
enum AthleteFocus {
  universal(
    'Univerzál',
    Icons.all_inclusive,
    FocusWeights(
      speed: 1,
      endurance: 1,
      strength: 1,
      reaction: 1,
      injury: 1,
      mental: 1,
    ),
  ),
  sprint(
    'Sprint',
    Icons.bolt,
    FocusWeights(
      speed: 1.6,
      endurance: 0.4,
      strength: 1.1,
      reaction: 1.8,
      injury: 0.7,
      mental: 0.9,
    ),
  ),
  endurance(
    'Vytrvalost',
    Icons.timer,
    FocusWeights(
      speed: 0.7,
      endurance: 1.8,
      strength: 0.6,
      reaction: 0.3,
      injury: 1.4,
      mental: 1.2,
    ),
  ),
  technical(
    'Technické',
    Icons.sports_handball,
    FocusWeights(
      speed: 0.9,
      endurance: 0.7,
      strength: 1.8,
      reaction: 1.1,
      injury: 1.2,
      mental: 1.4,
    ),
  );

  const AthleteFocus(this.label, this.icon, this.weights);

  final String label;
  final IconData icon;
  final FocusWeights weights;
}

// ── Dopad na závod ───────────────────────────────────────────────────────────
/// Referenční výkony, proti kterým se přepočítávají bonusy na sekundy a metry.
/// Nejde o simulaci závodu — ta patří do Unity — ale o srozumitelné měřítko,
/// aby „+1,8 % rychlosti" nezůstalo abstraktní číslo.
class RaceReference {
  RaceReference._();

  /// 100 m ve 11,00 s — klubový sprinter.
  static const double sprintSeconds = 11.0;

  /// 5 km v 15:00.
  static const double distanceSeconds = 900.0;

  /// Hod na 60 m.
  static const double throwMetres = 60.0;
}

/// Odhadovaný dopad výbavy na výkon v jedné větě.
@immutable
class RaceImpact {
  const RaceImpact({
    required this.label,
    required this.better,
    required this.delta,
  });

  /// Hotový text, například „−0,06 s na 100 m".
  final String label;

  /// Jestli jde o zlepšení (řídí barvu).
  final bool better;

  /// Surová změna v sekundách nebo metrech.
  final double delta;

  /// Kus, který se v daném zaměření na výsledku neprojeví; řádek se skryje.
  bool get isNeutral => delta.abs() < 0.005;
}

/// Dopad jedné sady multiplikátorů podle zaměření atleta.
RaceImpact raceImpact({
  required double speedMult,
  required double enduranceMult,
  required double strengthMult,
  required double reactionBonus,
  required AthleteFocus focus,
}) {
  switch (focus) {
    case AthleteFocus.endurance:
      // Na dlouhé trati táhne výkon hlavně vytrvalost, rychlost méně.
      final factor = _pow(speedMult, 0.4) * _pow(enduranceMult, 0.6);
      final delta =
          RaceReference.distanceSeconds / factor -
          RaceReference.distanceSeconds;
      return RaceImpact(
        label: '${_signed(delta, 1)} s na 5 km',
        better: delta < 0,
        delta: delta,
      );
    case AthleteFocus.technical:
      final techFactor =
          (strengthMult - 1) + (speedMult - 1) * 0.45 + (-reactionBonus) * 1.5;
      final delta = RaceReference.throwMetres * techFactor;
      return RaceImpact(
        label: '${_signed(delta, 2)} m v hodu',
        better: delta > 0,
        delta: delta,
      );
    case AthleteFocus.sprint:
    case AthleteFocus.universal:
      // Sto metrů: rychlost zkracuje běh, reakce start.
      final delta =
          RaceReference.sprintSeconds / speedMult -
          RaceReference.sprintSeconds +
          reactionBonus;
      return RaceImpact(
        label: '${_signed(delta, 2)} s na 100 m',
        better: delta < 0,
        delta: delta,
      );
  }
}

RaceImpact itemRaceImpact(EquipItem item, AthleteFocus focus) => raceImpact(
  speedMult: item.speedMult,
  enduranceMult: item.enduranceMult,
  strengthMult: item.strengthMult,
  reactionBonus: item.reactionBonus,
  focus: focus,
);

RaceImpact loadoutRaceImpact(LoadoutTotals totals, AthleteFocus focus) =>
    raceImpact(
      speedMult: totals.speedMult,
      enduranceMult: totals.enduranceMult,
      strengthMult: totals.strengthMult,
      reactionBonus: totals.reactionBonus,
      focus: focus,
    );

double _pow(double base, double exponent) =>
    math.pow(base, exponent).toDouble();

/// Číslo se znaménkem a desetinnou čárkou; nula se hlásí jako nula, ne „−0,00".
String _signed(double value, int decimals) {
  final rounded = double.parse(value.toStringAsFixed(decimals));
  final text = decimalNumber(rounded.abs(), decimals);
  if (rounded == 0) return text;
  return '${rounded < 0 ? '−' : '+'}$text';
}

// ── Vyhledávací index ────────────────────────────────────────────────────────
/// Text bez diakritiky pro každou položku. Skládá se jednou při prvním
/// hledání, ne pro každý kus při každém stisku klávesy.
final Map<String, String> kSearchIndex = {
  for (final item in kEquipmentCatalog)
    item.id: foldForSearch(
      '${item.name} ${item.desc} ${categoryLabel(item.category)} '
      '${item.setId ?? ''} ${kWardrobeSetById[item.setId]?.name ?? ''}',
    ),
};

/// Malá písmena bez diakritiky — „tretry" najde i „Tretry".
String foldForSearch(String value) {
  const from = 'áäčďéěíľĺňóôöřŕšťúůüýžÁÄČĎÉĚÍĽĹŇÓÔÖŘŔŠŤÚŮÜÝŽ';
  const to = 'aacdeeillnooorrstuuuyzAACDEEILLNOOORRSTUUUYZ';
  final buffer = StringBuffer();
  for (final rune in value.toLowerCase().runes) {
    final char = String.fromCharCode(rune);
    final index = from.indexOf(char);
    buffer.write(index >= 0 ? to[index] : char);
  }
  return buffer.toString();
}

// ── Výběry pro pult „Výběr dne" ──────────────────────────────────────────────
/// Kusy, které hráč může mít hned a zlepší mu výbavu.
/// [upgradeDelta] vrací zisk proti nasazenému kusu; `null` = neporovnatelné.
List<EquipItem> featuredUpgrades({
  required bool Function(EquipItem) isAvailable,
  required double? Function(EquipItem) upgradeDelta,
}) {
  final upgrades = kEquipmentCatalog.where((item) {
    if (!isAvailable(item)) return false;
    final delta = upgradeDelta(item);
    return delta != null && delta > 0;
  }).toList();
  upgrades.sort(
    (a, b) => (upgradeDelta(b) ?? 0).compareTo(upgradeDelta(a) ?? 0),
  );
  return upgrades;
}

/// Kusy, které hráči odemkla nedávno získaná prestiž a ještě je nemá.
List<EquipItem> freshlyUnlocked({
  required int prestige,
  required bool Function(EquipItem) isOwned,
  int window = 12,
}) {
  final items = kEquipmentCatalog
      .where(
        (item) =>
            item.unlockPrestige > 0 &&
            item.unlockPrestige <= prestige &&
            item.unlockPrestige > prestige - window &&
            !isOwned(item),
      )
      .toList();
  items.sort((a, b) => b.unlockPrestige.compareTo(a.unlockPrestige));
  return items;
}

/// Kusy těsně nad dosahem — motivace, kam se posunout.
List<EquipItem> nearlyUnlocked({
  required int prestige,
  required AthleteFocus focus,
  int window = 15,
}) {
  final items = kEquipmentCatalog
      .where(
        (item) =>
            item.unlockPrestige > prestige &&
            item.unlockPrestige <= prestige + window,
      )
      .toList();
  items.sort((a, b) {
    final byPrestige = a.unlockPrestige.compareTo(b.unlockPrestige);
    if (byPrestige != 0) return byPrestige;
    return b.powerFor(focus).compareTo(a.powerFor(focus));
  });
  return items;
}

/// Vitrína toho nejvzácnějšího, co hráč zatím nemá. Zamčený sponzorský kus
/// sem patří — hráč ho nevlastní, i když je „zdarma".
List<EquipItem> showcaseItems({
  required int prestige,
  required bool Function(EquipItem) isOwned,
  int minTier = 3,
}) {
  final items = kEquipmentCatalog
      .where(
        (item) =>
            (kRarityTier[item.rarity] ?? 0) >= minTier &&
            (!isOwned(item) || prestige < item.unlockPrestige),
      )
      .toList();
  items.sort((a, b) => b.power.compareTo(a.power));
  return items;
}
