import 'talent_node.dart';

/// A branch-wide synergy that fires once the athlete has invested enough ranks
/// into one constellation.
///
/// Resonance is what makes going deep in a single branch a real decision:
/// spreading points thin still buys the individual talents, but only focused
/// investment lights the branch up and pays the synergy bonus.
class TalentResonance {
  const TalentResonance({
    required this.branch,
    required this.tier,
    required this.threshold,
    required this.title,
    required this.description,
    required this.primaryStat,
    required this.primaryBonus,
    this.secondaryStat,
    this.secondaryBonus = 0,
  });

  final TalentBranch branch;

  /// 1-based position inside the branch ladder.
  final int tier;

  /// Fraction of the branch's total ranks required, 0..1.
  final double threshold;

  final String title;
  final String description;
  final String primaryStat;
  final int primaryBonus;
  final String? secondaryStat;
  final int secondaryBonus;

  String get id => '${branch.name}_r$tier';

  /// Stat deltas this resonance contributes, keyed by stat.
  Map<String, int> get bonuses => <String, int>{
    primaryStat: primaryBonus,
    if (secondaryStat != null && secondaryBonus > 0)
      secondaryStat!: secondaryBonus,
  };

  int get totalBonus => primaryBonus + secondaryBonus;
}

/// The resonance ladders of the three academy branches.
class TalentResonanceData {
  TalentResonanceData._();

  static const List<TalentResonance> speed = <TalentResonance>[
    TalentResonance(
      branch: TalentBranch.speed,
      tier: 1,
      threshold: 0.25,
      title: 'Kalibrace bloků',
      description: 'Startovní mechanika sedí. Nervosvalový přenos je čistší.',
      primaryStat: 'speed',
      primaryBonus: 2,
    ),
    TalentResonance(
      branch: TalentBranch.speed,
      tier: 2,
      threshold: 0.50,
      title: 'Synchronizace kroku',
      description: 'Kadence a délka kroku se přestaly přetahovat.',
      primaryStat: 'speed',
      primaryBonus: 4,
      secondaryStat: 'power',
      secondaryBonus: 2,
    ),
    TalentResonance(
      branch: TalentBranch.speed,
      tier: 3,
      threshold: 0.75,
      title: 'Kinetická rezonance',
      description: 'Každý odraz vrací víc energie, než kolik jsi do něj dal.',
      primaryStat: 'power',
      primaryBonus: 6,
      secondaryStat: 'speed',
      secondaryBonus: 3,
    ),
    TalentResonance(
      branch: TalentBranch.speed,
      tier: 4,
      threshold: 1.0,
      title: 'Balistická transcendence',
      description: 'Celá větev hoří. Maximální rychlost překračuje tvůj model.',
      primaryStat: 'speed',
      primaryBonus: 10,
      secondaryStat: 'power',
      secondaryBonus: 5,
    ),
  ];

  static const List<TalentResonance> endurance = <TalentResonance>[
    TalentResonance(
      branch: TalentBranch.endurance,
      tier: 1,
      threshold: 0.25,
      title: 'Laktátová clona',
      description: 'Zakyselení přichází později a odchází rychleji.',
      primaryStat: 'endurance',
      primaryBonus: 2,
    ),
    TalentResonance(
      branch: TalentBranch.endurance,
      tier: 2,
      threshold: 0.50,
      title: 'Kapilární síť',
      description: 'Kyslík se dostane tam, kam dřív nedosáhl.',
      primaryStat: 'endurance',
      primaryBonus: 4,
      secondaryStat: 'technique',
      secondaryBonus: 2,
    ),
    TalentResonance(
      branch: TalentBranch.endurance,
      tier: 3,
      threshold: 0.75,
      title: 'Mitochondriální rezonance',
      description: 'Buněčná elektrárna běží na jiném provozním režimu.',
      primaryStat: 'endurance',
      primaryBonus: 6,
      secondaryStat: 'mental',
      secondaryBonus: 3,
    ),
    TalentResonance(
      branch: TalentBranch.endurance,
      tier: 4,
      threshold: 1.0,
      title: 'Aerobní transcendence',
      description: 'Strop VO2max se posunul. Tempo držíš, dokud se rozhodneš.',
      primaryStat: 'endurance',
      primaryBonus: 10,
      secondaryStat: 'technique',
      secondaryBonus: 5,
    ),
  ];

  static const List<TalentResonance> mental = <TalentResonance>[
    TalentResonance(
      branch: TalentBranch.mental,
      tier: 1,
      threshold: 0.25,
      title: 'Předstartovní klid',
      description: 'Hluk stadionu přestal být informací.',
      primaryStat: 'mental',
      primaryBonus: 2,
    ),
    TalentResonance(
      branch: TalentBranch.mental,
      tier: 2,
      threshold: 0.50,
      title: 'Reakční ostří',
      description: 'Výstřel a první krok se překrývají.',
      primaryStat: 'reaction',
      primaryBonus: 4,
      secondaryStat: 'mental',
      secondaryBonus: 2,
    ),
    TalentResonance(
      branch: TalentBranch.mental,
      tier: 3,
      threshold: 0.75,
      title: 'Rezonance flow',
      description: 'Závod se zpomalil, ty ne.',
      primaryStat: 'mental',
      primaryBonus: 6,
      secondaryStat: 'technique',
      secondaryBonus: 3,
    ),
    TalentResonance(
      branch: TalentBranch.mental,
      tier: 4,
      threshold: 1.0,
      title: 'Mentální transcendence',
      description: 'Tlak už není protivník. Je to palivo.',
      primaryStat: 'mental',
      primaryBonus: 10,
      secondaryStat: 'reaction',
      secondaryBonus: 5,
    ),
  ];

  static List<TalentResonance> forBranch(TalentBranch branch) {
    switch (branch) {
      case TalentBranch.speed:
        return speed;
      case TalentBranch.endurance:
        return endurance;
      case TalentBranch.mental:
        return mental;
    }
  }

  static List<TalentResonance> get all => <TalentResonance>[
    ...speed,
    ...endurance,
    ...mental,
  ];

  /// Resonances unlocked at a given [completion] (0..1) of a branch.
  static List<TalentResonance> achievedIn(
    TalentBranch branch,
    double completion,
  ) {
    return forBranch(
      branch,
    ).where((TalentResonance r) => completion + 1e-9 >= r.threshold).toList();
  }
}
