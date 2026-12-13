import 'package:flutter/material.dart';

/// Which crest a gene wears in the lab.
enum GeneEmblem { fastTwitch, mitochondrion, lactatePump, heart, myofibril }

/// One editable locus of the athlete's genome.
///
/// The lab used to hard-code five near-identical cards and five near-identical
/// upgrade methods; describing a locus as data collapses both into one path and
/// makes adding a sixth gene a one-line change.
@immutable
class GeneLocus {
  const GeneLocus({
    required this.id,
    required this.symbol,
    required this.title,
    required this.description,
    required this.emblem,
    required this.color,
    required this.rnaCost,
    required this.glycogenCost,
    required this.effectPerLevel,
    required this.effectUnit,
    required this.effectLabel,
    required this.spliceHeadline,
    required this.statContribution,
    this.maxLevel = 5,
  });

  final String id;

  /// Gene symbol as it appears in the literature, e.g. `ACTN3`.
  final String symbol;

  /// Human-readable role, e.g. `Sprinterská rychlost`.
  final String title;
  final String description;
  final GeneEmblem emblem;
  final Color color;
  final int rnaCost;
  final int glycogenCost;

  /// Percentage points of effect granted per level.
  final int effectPerLevel;
  final String effectUnit;

  /// What the effect actually does, shown under the value.
  final String effectLabel;

  /// Status line shown while the splice animation runs.
  final String spliceHeadline;

  /// Athlete stat points this locus grants per level, keyed by stat.
  ///
  /// This is what lets the lab price a mutation in the same currency the talent
  /// nexus uses — seconds on the clock — instead of an isolated percentage.
  final Map<String, int> statContribution;

  final int maxLevel;

  int effectAt(int level) => level * effectPerLevel;

  bool isMaxed(int level) => level >= maxLevel;

  /// Fraction of this locus that is already expressed, 0..1.
  double completion(int level) => (level / maxLevel).clamp(0.0, 1.0);
}

/// The five loci the bio-dome can splice.
class GeneLocusData {
  GeneLocusData._();

  static const Color cyan = Color(0xFF5AC8FA);
  static const Color purple = Color(0xFFBD00FF);
  static const Color pink = Color(0xFFFF2A85);
  static const Color teal = Color(0xFF2DD4BF);
  static const Color gold = Color(0xFFFFD700);

  static const GeneLocus actn3 = GeneLocus(
    id: 'actn3',
    symbol: 'ACTN3',
    title: 'Sprinterská rychlost',
    description:
        'Navyšuje syntézu alfa-aktininu-3 v rychlých vláknech typu IIx. Zkracuje dobu došlapu pro extrémní kmit a výbušnost ze startovních bloků.',
    emblem: GeneEmblem.fastTwitch,
    color: cyan,
    rnaCost: 3,
    glycogenCost: 1,
    effectPerLevel: 8,
    effectUnit: '%',
    effectLabel: 'frekvence odrazu rychlých vláken',
    spliceHeadline: 'ACTN3 (RYCHLÁ VLÁKNA)',
    statContribution: <String, int>{'speed': 2, 'reaction': 1},
  );

  static const GeneLocus ppar = GeneLocus(
    id: 'ppar',
    symbol: 'PPARGC1A',
    title: 'Mitochondriální hustota',
    description:
        'Stimuluje mitochondriální biogenezi. Optimalizuje aerobní dýchání, snižuje úbytek staminy a urychluje regeneraci tkáně.',
    emblem: GeneEmblem.mitochondrion,
    color: purple,
    rnaCost: 2,
    glycogenCost: 2,
    effectPerLevel: 6,
    effectUnit: '%',
    effectLabel: 'úspora staminy pod zátěží',
    spliceHeadline: 'PPARGC1A (MITOCHONDRIE)',
    statContribution: <String, int>{'endurance': 2},
  );

  static const GeneLocus mct1 = GeneLocus(
    id: 'mct1',
    symbol: 'MCT1',
    title: 'Laktátový transportér',
    description:
        'Zvyšuje expresi pump odplavujících laktát ze svalové tkáně. Posouvá laktátový práh a oddaluje riziko křečí.',
    emblem: GeneEmblem.lactatePump,
    color: pink,
    rnaCost: 4,
    glycogenCost: 1,
    effectPerLevel: 12,
    effectUnit: '%',
    effectLabel: 'rychlost odbourávání laktátu',
    spliceHeadline: 'MCT1 (ODVOD LAKTÁTU)',
    statContribution: <String, int>{'endurance': 1, 'technique': 1},
  );

  static const GeneLocus ace = GeneLocus(
    id: 'ace',
    symbol: 'ACE',
    title: 'Srdeční efektivita',
    description:
        'Zvyšuje kapacitu levé komory a optimalizuje plicní alveoly. Snižuje nárůst únavy na středních tratích.',
    emblem: GeneEmblem.heart,
    color: teal,
    rnaCost: 3,
    glycogenCost: 2,
    effectPerLevel: 4,
    effectUnit: '%',
    effectLabel: 'zpomalení nástupu únavy',
    spliceHeadline: 'ACE (SRDEČNÍ EFEKTIVITA)',
    statContribution: <String, int>{'endurance': 1, 'mental': 1},
  );

  static const GeneLocus mstn = GeneLocus(
    id: 'mstn',
    symbol: 'MSTN',
    title: 'Svalová akcelerace',
    description:
        'Moduluje myostatinový signální protein pro vyšší myofibrilární syntézu. Zvyšuje propulzní sílu v drive fázi.',
    emblem: GeneEmblem.myofibril,
    color: gold,
    rnaCost: 4,
    glycogenCost: 2,
    effectPerLevel: 5,
    effectUnit: '%',
    effectLabel: 'akcelerace v drive fázi',
    spliceHeadline: 'MSTN (SVALOVÁ AKCELERACE)',
    statContribution: <String, int>{'power': 2},
  );

  static const List<GeneLocus> all = <GeneLocus>[actn3, ppar, mct1, ace, mstn];

  /// Stat points the whole genome contributes at the given levels.
  static Map<String, int> statBonusFor(Map<String, int> levels) {
    final Map<String, int> total = <String, int>{};
    for (final GeneLocus locus in all) {
      final int level = levels[locus.id] ?? 0;
      if (level <= 0) continue;
      locus.statContribution.forEach((String stat, int perLevel) {
        total[stat] = (total[stat] ?? 0) + perLevel * level;
      });
    }
    return total;
  }
}
