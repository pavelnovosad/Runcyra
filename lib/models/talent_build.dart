import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'talent_node.dart';

/// How many ultimates an athlete can carry into a race.
///
/// Without a cap every unlocked ultimate fires at once, which makes unlocking
/// them a formality instead of a choice. Three slots turn the tree's capstones
/// into a loadout decision.
const int kMaxEquippedSkills = 3;

/// Coins charged per refunded rank when respeccing a single talent.
const int kRefundCoinCostPerRank = 25;

/// The set of ultimates the athlete takes into a race.
@immutable
class TalentLoadout {
  const TalentLoadout(this.equipped);

  const TalentLoadout.empty() : equipped = const <String>[];

  /// Skill ids, in slot order. Never longer than [kMaxEquippedSkills].
  final List<String> equipped;

  bool get isFull => equipped.length >= kMaxEquippedSkills;

  int get freeSlots => kMaxEquippedSkills - equipped.length;

  bool contains(String skillId) => equipped.contains(skillId);

  /// Adds [skillId] if there is room; returns the same loadout when full or
  /// when the skill is already equipped.
  TalentLoadout equip(String skillId) {
    if (contains(skillId) || isFull) return this;
    return TalentLoadout(<String>[...equipped, skillId]);
  }

  TalentLoadout unequip(String skillId) {
    if (!contains(skillId)) return this;
    return TalentLoadout(
      equipped.where((String id) => id != skillId).toList(growable: false),
    );
  }

  TalentLoadout toggle(String skillId) =>
      contains(skillId) ? unequip(skillId) : equip(skillId);

  /// Drops anything the athlete no longer owns — a respec or reset can take a
  /// capstone away underneath an equipped slot.
  TalentLoadout prunedTo(Set<String> availableSkillIds) {
    final List<String> kept = equipped
        .where(availableSkillIds.contains)
        .toList(growable: false);
    return kept.length == equipped.length ? this : TalentLoadout(kept);
  }

  /// Fills empty slots from [availableSkillIds], preserving current order.
  /// Used when migrating a save that predates the slot system.
  TalentLoadout autoFilledFrom(Iterable<String> availableSkillIds) {
    final List<String> next = <String>[...equipped];
    for (final String id in availableSkillIds) {
      if (next.length >= kMaxEquippedSkills) break;
      if (!next.contains(id)) next.add(id);
    }
    return TalentLoadout(next);
  }
}

/// Whether a single rank can be handed back, and why not when it cannot.
@immutable
class RefundVerdict {
  const RefundVerdict._({
    required this.allowed,
    required this.coinCost,
    required this.refundedPoints,
    this.blockedBy,
  });

  const RefundVerdict.allowed({
    required int coinCost,
    required int refundedPoints,
  }) : this._(
         allowed: true,
         coinCost: coinCost,
         refundedPoints: refundedPoints,
       );

  const RefundVerdict.blocked(String reason)
    : this._(allowed: false, coinCost: 0, refundedPoints: 0, blockedBy: reason);

  final bool allowed;
  final int coinCost;
  final int refundedPoints;

  /// Human-readable reason the refund is refused.
  final String? blockedBy;
}

/// Rules for handing ranks back one at a time.
class TalentRespec {
  TalentRespec._();

  /// Can the athlete drop one rank of [node]?
  ///
  /// Dropping the last rank would orphan any unlocked child, so that case is
  /// refused rather than silently leaving the tree inconsistent.
  static RefundVerdict verdict({
    required TalentNode node,
    required Iterable<TalentNode> allNodes,
    required int coins,
  }) {
    if (node.rank <= 0) {
      return const RefundVerdict.blocked('Tento talent nemáš odemčený.');
    }
    if (coins < kRefundCoinCostPerRank) {
      return RefundVerdict.blocked(
        'Vrácení hodnosti stojí $kRefundCoinCostPerRank mincí.',
      );
    }
    if (node.rank == 1) {
      final TalentNode? blocking = allNodes.cast<TalentNode?>().firstWhere(
        (TalentNode? n) =>
            n != null && n.prerequisiteId == node.id && n.isUnlocked,
        orElse: () => null,
      );
      if (blocking != null) {
        return RefundVerdict.blocked(
          'Nejdřív vrať navazující talent: ${blocking.title}',
        );
      }
    }
    return RefundVerdict.allowed(
      coinCost: kRefundCoinCostPerRank,
      refundedPoints: node.costForRank(node.rank),
    );
  }
}

/// A saved rank distribution the athlete can switch back to.
@immutable
class TalentBuildPreset {
  const TalentBuildPreset({
    required this.name,
    required this.ranks,
    required this.equipped,
    required this.savedAt,
  });

  final String name;

  /// Node id -> rank. Nodes at rank 0 are omitted.
  final Map<String, int> ranks;
  final List<String> equipped;
  final DateTime savedAt;

  int get totalRanks => ranks.values.fold(0, (int sum, int r) => sum + r);

  Map<String, dynamic> toJson() => <String, dynamic>{
    'name': name,
    'ranks': ranks,
    'equipped': equipped,
    'savedAt': savedAt.toIso8601String(),
  };

  static TalentBuildPreset? fromJson(Map<String, dynamic> json) {
    final Object? name = json['name'];
    final Object? ranks = json['ranks'];
    if (name is! String || ranks is! Map) return null;
    return TalentBuildPreset(
      name: name,
      ranks: <String, int>{
        for (final MapEntry<Object?, Object?> e in ranks.entries)
          if (e.key is String && e.value is num)
            e.key! as String: (e.value! as num).toInt(),
      },
      equipped: <String>[
        for (final Object? id
            in (json['equipped'] as List<Object?>? ?? const <Object?>[]))
          if (id is String) id,
      ],
      savedAt:
          DateTime.tryParse(json['savedAt'] as String? ?? '') ?? DateTime.now(),
    );
  }

  static String encodeAll(List<TalentBuildPreset> presets) =>
      jsonEncode(presets.map((TalentBuildPreset p) => p.toJson()).toList());

  static List<TalentBuildPreset> decodeAll(String? raw) {
    if (raw == null || raw.isEmpty) return <TalentBuildPreset>[];
    try {
      final Object? decoded = jsonDecode(raw);
      if (decoded is! List) return <TalentBuildPreset>[];
      return <TalentBuildPreset>[
        for (final Object? entry in decoded)
          if (entry is Map<String, dynamic>)
            if (fromJson(entry) case final TalentBuildPreset preset) preset,
      ];
    } catch (_) {
      return <TalentBuildPreset>[];
    }
  }
}

/// What switching to a preset would cost and whether it is affordable.
@immutable
class BuildSwitchPlan {
  const BuildSwitchPlan({
    required this.ranksRemoved,
    required this.ranksAdded,
    required this.pointsRefunded,
    required this.pointsSpent,
    required this.coinCost,
    required this.availablePoints,
    required this.availableCoins,
  });

  final int ranksRemoved;
  final int ranksAdded;
  final int pointsRefunded;
  final int pointsSpent;
  final int coinCost;
  final int availablePoints;
  final int availableCoins;

  bool get isNoOp => ranksRemoved == 0 && ranksAdded == 0;

  int get pointsAfterRefund => availablePoints + pointsRefunded;

  bool get hasEnoughPoints => pointsSpent <= pointsAfterRefund;

  bool get hasEnoughCoins => coinCost <= availableCoins;

  bool get isAffordable => hasEnoughPoints && hasEnoughCoins;

  int get missingPoints => (pointsSpent - pointsAfterRefund).clamp(0, 1 << 30);

  int get missingCoins => (coinCost - availableCoins).clamp(0, 1 << 30);

  /// Computes the cost of moving [current] ranks to [target].
  factory BuildSwitchPlan.between({
    required Iterable<TalentNode> nodes,
    required Map<String, int> target,
    required int availablePoints,
    required int availableCoins,
  }) {
    int removed = 0;
    int added = 0;
    int refunded = 0;
    int spent = 0;

    for (final TalentNode node in nodes) {
      final int now = node.rank;
      final int want = (target[node.id] ?? 0).clamp(0, node.maxRank);
      if (want == now) continue;

      if (want < now) {
        for (int r = now; r > want; r--) {
          removed++;
          refunded += node.costForRank(r);
        }
      } else {
        for (int r = now + 1; r <= want; r++) {
          added++;
          spent += node.costForRank(r);
        }
      }
    }

    return BuildSwitchPlan(
      ranksRemoved: removed,
      ranksAdded: added,
      pointsRefunded: refunded,
      pointsSpent: spent,
      coinCost: removed * kRefundCoinCostPerRank,
      availablePoints: availablePoints,
      availableCoins: availableCoins,
    );
  }
}
