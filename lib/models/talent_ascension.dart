import 'package:flutter/foundation.dart';

import 'talent_node.dart';

/// A bonus that only fires when the athlete has invested across *all three*
/// branches.
///
/// Branch resonance rewards going deep; without a counterweight a spread build
/// is strictly worse than a focused one. Ascension is that counterweight: it
/// pays for breadth, so both playstyles have a ceiling worth chasing.
@immutable
class TalentAscension {
  const TalentAscension({
    required this.tier,
    required this.minCompletionPerBranch,
    required this.title,
    required this.description,
    required this.bonuses,
  });

  final int tier;

  /// Minimum completion (0..1) required in every branch.
  final double minCompletionPerBranch;
  final String title;
  final String description;

  /// Stat key -> bonus.
  final Map<String, int> bonuses;

  String get id => 'ascension_t$tier';

  int get totalBonus => bonuses.values.fold(0, (int sum, int v) => sum + v);
}

class TalentAscensionData {
  TalentAscensionData._();

  static const List<TalentAscension> all = <TalentAscension>[
    TalentAscension(
      tier: 1,
      minCompletionPerBranch: 0.15,
      title: 'Všestranný základ',
      description:
          'Rychlost, kondice i hlava táhnou za jeden provaz. Tělo přestalo mít slabé místo.',
      bonuses: <String, int>{'technique': 3, 'mental': 2},
    ),
    TalentAscension(
      tier: 2,
      minCompletionPerBranch: 0.35,
      title: 'Kombinovaná adaptace',
      description:
          'Trénink v jedné oblasti se začal přelévat do ostatních. Adaptace se násobí.',
      bonuses: <String, int>{'speed': 3, 'endurance': 3, 'technique': 3},
    ),
    TalentAscension(
      tier: 3,
      minCompletionPerBranch: 0.60,
      title: 'Desetibojařská syntéza',
      description:
          'Žádná disciplína už není cizí. Přenos mezi schopnostmi je téměř úplný.',
      bonuses: <String, int>{
        'speed': 4,
        'power': 4,
        'endurance': 4,
        'mental': 4,
      },
    ),
    TalentAscension(
      tier: 4,
      minCompletionPerBranch: 0.85,
      title: 'Úplná konvergence',
      description:
          'Všechny tři konstelace hoří naráz. Atlet přestal mít strop v jedné ose.',
      bonuses: <String, int>{
        'speed': 5,
        'power': 5,
        'technique': 5,
        'endurance': 5,
        'reaction': 5,
        'mental': 5,
      },
    ),
  ];

  /// Tiers earned when the *weakest* branch reaches their threshold.
  static List<TalentAscension> achievedAt(double weakestBranchCompletion) => all
      .where(
        (TalentAscension a) =>
            weakestBranchCompletion + 1e-9 >= a.minCompletionPerBranch,
      )
      .toList();

  /// The next tier to chase, or null when everything is earned.
  static TalentAscension? next(double weakestBranchCompletion) {
    for (final TalentAscension a in all) {
      if (weakestBranchCompletion + 1e-9 < a.minCompletionPerBranch) return a;
    }
    return null;
  }
}

/// Convenience for computing the weakest branch across a set of constellations.
double weakestCompletion(Iterable<double> completions) {
  double weakest = 1;
  bool any = false;
  for (final double c in completions) {
    any = true;
    if (c < weakest) weakest = c;
  }
  return any ? weakest : 0;
}

/// Ids of the ultimates the athlete currently owns, in tree order.
List<String> ownedSkillIds(
  Iterable<TalentNode> nodes,
  Map<String, String> skillIdByNodeId,
) {
  return <String>[
    for (final TalentNode node in nodes)
      if (node.isUnlocked && skillIdByNodeId.containsKey(node.id))
        skillIdByNodeId[node.id]!,
  ];
}
