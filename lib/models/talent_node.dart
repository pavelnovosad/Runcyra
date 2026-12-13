import 'dart:ui' show Offset;
import 'package:flutter/foundation.dart';

/// Which of the three academy trees a node belongs to.
enum TalentBranch { speed, endurance, mental }

/// Where a node sits inside its tree. Drives layout, entrance stagger and the
/// visual weight of the node (a capstone reads louder than a level-2 pick).
enum TalentTier { root, hub, minor, major, capstone }

/// A single unlockable talent.
///
/// Talents are *ranked*: a passive module can be pushed to three ranks, an
/// ultimate is a single all-or-nothing unlock. [rank] stays mutable because the
/// screen mutates it in place while the athlete spends points; everything else
/// is immutable.
class TalentNode {
  TalentNode({
    required this.id,
    required this.title,
    required this.description,
    required this.statKey,
    required this.statBonus,
    required this.cost,
    required this.icon,
    this.prerequisiteId,
  });

  final String id;
  final String title;
  final String description;
  final String statKey;
  final int statBonus;
  final int cost;
  final String icon;
  final String? prerequisiteId;

  /// 0 = locked. Grows up to [maxRank].
  int rank = 0;

  /// Active (castable) skills are marked by convention in their id.
  bool get isActiveSkill => id.contains('active');

  /// Ultimates fire once; passives can be reinforced twice more.
  int get maxRank => isActiveSkill ? 1 : 3;

  bool get isUnlocked => rank > 0;

  bool get isMaxed => rank >= maxRank;

  /// Point price of stepping from `rank` to `rank + 1`. Each reinforcement
  /// costs one point more than the last, so deep specialisation is a choice.
  int costForRank(int targetRank) => cost + (targetRank - 1).clamp(0, maxRank);

  /// Price of the next available step, or 0 when the talent is maxed.
  int get nextRankCost => isMaxed ? 0 : costForRank(rank + 1);

  /// Stat gain of one specific rank: the first rank lands the headline bonus,
  /// reinforcements add half of it (rounded up).
  int bonusForRank(int targetRank) =>
      targetRank <= 1 ? statBonus : (statBonus / 2).ceil();

  /// Gain of the next available step, or 0 when the talent is maxed.
  int get nextRankBonus => isMaxed ? 0 : bonusForRank(rank + 1);

  /// Everything this talent currently contributes to its stat.
  int get investedBonus {
    int total = 0;
    for (int r = 1; r <= rank; r++) {
      total += bonusForRank(r);
    }
    return total;
  }

  /// Everything the athlete has spent on this talent so far.
  int get investedCost {
    int total = 0;
    for (int r = 1; r <= rank; r++) {
      total += costForRank(r);
    }
    return total;
  }

  /// Maximum stat gain if the talent were pushed all the way.
  int get maxBonus {
    int total = 0;
    for (int r = 1; r <= maxRank; r++) {
      total += bonusForRank(r);
    }
    return total;
  }
}

/// Runtime placement of a node inside the constellation canvas.
@immutable
class TalentNodePlacement {
  const TalentNodePlacement({
    required this.node,
    required this.center,
    required this.tier,
    required this.depth,
    required this.lane,
  });

  final TalentNode node;

  /// Centre of the node in *canvas* coordinates (not screen pixels).
  final Offset center;
  final TalentTier tier;

  /// 0 for the root, growing towards the capstone. Drives entrance stagger.
  final int depth;

  /// -1 left rail, 0 spine, 1 right rail. Drives the bow of the connectors.
  final int lane;
}

/// A parent -> child link inside the constellation.
@immutable
class TalentLink {
  const TalentLink({
    required this.parent,
    required this.child,
    required this.from,
    required this.to,
  });

  final TalentNode parent;
  final TalentNode child;
  final Offset from;
  final Offset to;

  bool get isEnergised => parent.isUnlocked && child.isUnlocked;
  bool get isCharging => parent.isUnlocked && !child.isUnlocked;
}
