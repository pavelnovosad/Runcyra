import 'dart:math' as math;

import '../../models/game_mode_athlete.dart';
import '../../models/talent_ascension.dart';
import '../../models/talent_build.dart';
import '../../models/talent_node.dart';
import '../../models/talent_projection.dart';
import '../../models/talent_resonance.dart';
import '../../widgets/talent/talent_stat_console.dart';
import '../../widgets/talent/talent_tree_layout.dart';

/// What a single spend changed, so the screen knows which celebrations to play.
class InvestOutcome {
  const InvestOutcome({
    required this.applied,
    this.firstRank = false,
    this.gain = 0,
    this.newRank = 0,
    this.blockedBy,
    this.unlockedResonance,
    this.unlockedAscension,
  });

  const InvestOutcome.blocked(String reason)
    : this(applied: false, blockedBy: reason);

  final bool applied;
  final bool firstRank;
  final int gain;
  final int newRank;
  final String? blockedBy;
  final TalentResonance? unlockedResonance;
  final TalentAscension? unlockedAscension;
}

/// Everything the talent nexus knows and can change, with no Flutter in it.
///
/// The screen was carrying the whole point economy, the resonance and ascension
/// bookkeeping, the loadout and the presets alongside its animations and
/// layout. Splitting the rules out keeps the widget about rendering, and makes
/// every rule directly testable without pumping a frame.
class TalentTreeState {
  /// Builds the constellations from [branches] so the layout and the rules can
  /// never disagree about which nodes belong to which branch.
  TalentTreeState({
    required this.athlete,
    required this.branches,
    required this.skillIdByNodeId,
  }) : constellations = <TalentConstellation>[
         for (int i = 0; i < branches.length; i++)
           TalentConstellation.build(TalentBranch.values[i], branches[i]),
       ],
       _rawSpeed = athlete.speed,
       _rawPower = athlete.power,
       _rawTechnique = athlete.technique,
       _rawEndurance = athlete.endurance,
       _rawReaction = athlete.reaction,
       _rawMental = athlete.mental,
       points = athlete.talentPoints,
       nodesById = <String, TalentNode>{
         for (final List<TalentNode> branch in branches)
           for (final TalentNode node in branch) node.id: node,
       };

  static const int statCap = 99;

  final GameModeAthlete athlete;
  final List<List<TalentNode>> branches;
  final List<TalentConstellation> constellations;

  /// Talent node id -> the skill id the Unity runtime expects.
  final Map<String, String> skillIdByNodeId;
  final Map<String, TalentNode> nodesById;

  /// Attributes are accumulated *unclamped* and only clamped when read.
  ///
  /// Clamping on the way in loses information: an athlete who maxes a branch
  /// past 99 and later respecs would get less back than they put in, ending up
  /// permanently weaker than before they spent anything.
  int _rawSpeed;
  int _rawPower;
  int _rawTechnique;
  int _rawEndurance;
  int _rawReaction;
  int _rawMental;

  int get speed => _clamp(_rawSpeed);
  int get power => _clamp(_rawPower);
  int get technique => _clamp(_rawTechnique);
  int get endurance => _clamp(_rawEndurance);
  int get reaction => _clamp(_rawReaction);
  int get mental => _clamp(_rawMental);

  static int _clamp(int value) => value.clamp(1, statCap);

  int points;
  int coins = 0;
  bool dirty = false;

  TalentLoadout loadout = const TalentLoadout.empty();
  List<TalentBuildPreset> presets = <TalentBuildPreset>[];

  /// Bonus ids already baked into the current stats.
  final Set<String> activeResonances = <String>{};
  final Set<String> activeAscensions = <String>{};

  // ── Stats ─────────────────────────────────────────────────────────────────
  int statOf(String key) {
    switch (key) {
      case 'speed':
        return speed;
      case 'power':
        return power;
      case 'technique':
        return technique;
      case 'endurance':
        return endurance;
      case 'reaction':
        return reaction;
      case 'mental':
        return mental;
      default:
        return 0;
    }
  }

  void applyStat(String key, int delta) {
    switch (key) {
      case 'speed':
        _rawSpeed += delta;
        break;
      case 'power':
        _rawPower += delta;
        break;
      case 'technique':
        _rawTechnique += delta;
        break;
      case 'endurance':
        _rawEndurance += delta;
        break;
      case 'reaction':
        _rawReaction += delta;
        break;
      case 'mental':
        _rawMental += delta;
        break;
    }
  }

  /// True when a stat is already at the cap, so further investment in it is
  /// stored but not felt.
  bool isCapped(String key) => statOf(key) >= statCap;

  int get overall =>
      ((speed + power + technique + endurance + reaction + mental) / 6).round();

  TalentStats get stats => TalentStats(
    speed: speed.toDouble(),
    power: power.toDouble(),
    technique: technique.toDouble(),
    endurance: endurance.toDouble(),
    reaction: reaction.toDouble(),
    mental: mental.toDouble(),
  );

  TalentProjection get projection => TalentProjection.from(
    speed: speed,
    power: power,
    technique: technique,
    endurance: endurance,
    reaction: reaction,
    mental: mental,
  );

  /// Radar ghost preview of what [node]'s next rank would do.
  TalentStats? previewStatsFor(TalentNode? node) {
    if (node == null || node.isMaxed) return null;
    return stats.bumped(node.statKey, node.nextRankBonus.toDouble());
  }

  TalentProjection? previewProjectionFor(TalentNode? node) {
    final TalentStats? preview = previewStatsFor(node);
    if (preview == null) return null;
    return TalentProjection.from(
      speed: preview.speed.round(),
      power: preview.power.round(),
      technique: preview.technique.round(),
      endurance: preview.endurance.round(),
      reaction: preview.reaction.round(),
      mental: preview.mental.round(),
    );
  }

  GameModeAthlete get updatedAthlete => athlete.copyWith(
    speed: speed,
    power: power,
    technique: technique,
    endurance: endurance,
    reaction: reaction,
    mental: mental,
    talentPoints: points,
  );

  // ── Synergies ─────────────────────────────────────────────────────────────
  List<String> get ownedSkillIds => <String>[
    for (final List<TalentNode> branch in branches)
      for (final TalentNode node in branch)
        if (node.isUnlocked && skillIdByNodeId.containsKey(node.id))
          skillIdByNodeId[node.id]!,
  ];

  List<TalentNode> get ultimateNodes => <TalentNode>[
    for (final List<TalentNode> branch in branches)
      for (final TalentNode node in branch)
        if (skillIdByNodeId.containsKey(node.id)) node,
  ];

  double get weakestBranchCompletion => weakestCompletion(
    constellations.map((TalentConstellation c) => c.completion),
  );

  List<TalentResonance> get earnedResonances => <TalentResonance>[
    for (final TalentConstellation c in constellations)
      ...TalentResonanceData.achievedIn(c.branch, c.completion),
  ];

  List<TalentAscension> get earnedAscensions =>
      TalentAscensionData.achievedAt(weakestBranchCompletion);

  /// Records what the loaded build already earned *without* applying it — the
  /// saved stats already contain those bonuses.
  void adoptEarnedBonusesAsBaseline() {
    activeResonances
      ..clear()
      ..addAll(earnedResonances.map((TalentResonance r) => r.id));
    activeAscensions
      ..clear()
      ..addAll(earnedAscensions.map((TalentAscension a) => a.id));
  }

  /// Applies or refunds resonance bonuses so the stats always match the build.
  TalentResonance? reconcileResonances() {
    final List<TalentResonance> earned = earnedResonances;
    final Set<String> earnedIds = earned
        .map((TalentResonance r) => r.id)
        .toSet();

    TalentResonance? headline;
    for (final TalentResonance r in earned) {
      if (activeResonances.add(r.id)) {
        r.bonuses.forEach(applyStat);
        if (headline == null || r.tier > headline.tier) headline = r;
      }
    }
    for (final TalentResonance r in TalentResonanceData.all) {
      if (earnedIds.contains(r.id) || !activeResonances.remove(r.id)) continue;
      r.bonuses.forEach((String key, int value) => applyStat(key, -value));
    }
    return headline;
  }

  TalentAscension? reconcileAscensions() {
    final List<TalentAscension> earned = earnedAscensions;
    final Set<String> earnedIds = earned
        .map((TalentAscension a) => a.id)
        .toSet();

    TalentAscension? headline;
    for (final TalentAscension a in earned) {
      if (activeAscensions.add(a.id)) {
        a.bonuses.forEach(applyStat);
        if (headline == null || a.tier > headline.tier) headline = a;
      }
    }
    for (final TalentAscension a in TalentAscensionData.all) {
      if (earnedIds.contains(a.id) || !activeAscensions.remove(a.id)) continue;
      a.bonuses.forEach((String key, int value) => applyStat(key, -value));
    }
    return headline;
  }

  /// Share of [branch]'s resonance ladder that is already active.
  double resonanceShareOf(TalentBranch branch) {
    final List<TalentResonance> ladder = TalentResonanceData.forBranch(branch);
    if (ladder.isEmpty) return 0;
    final int active = ladder
        .where((TalentResonance r) => activeResonances.contains(r.id))
        .length;
    return active / ladder.length;
  }

  // ── Spending ──────────────────────────────────────────────────────────────
  bool allocateStat(String key) {
    if (points <= 0 || isCapped(key)) return false;
    points--;
    applyStat(key, 1);
    dirty = true;
    return true;
  }

  /// Buys the next rank of [node]: the first unlocks it, later ones reinforce.
  InvestOutcome invest(TalentNode node) {
    if (node.isMaxed) return const InvestOutcome(applied: false);
    final int cost = node.nextRankCost;
    if (points < cost) return const InvestOutcome(applied: false);

    final String? prereqId = node.prerequisiteId;
    final TalentNode? prereq = prereqId == null ? null : nodesById[prereqId];
    if (prereq != null && !prereq.isUnlocked) {
      return InvestOutcome.blocked(prereq.title);
    }

    final int gain = node.nextRankBonus;
    final bool firstRank = node.rank == 0;

    points -= cost;
    node.rank++;
    dirty = true;
    applyStat(node.statKey, gain);

    final TalentResonance? resonance = reconcileResonances();
    final TalentAscension? ascension = reconcileAscensions();
    pruneLoadout();

    return InvestOutcome(
      applied: true,
      firstRank: firstRank,
      gain: gain,
      newRank: node.rank,
      unlockedResonance: resonance,
      unlockedAscension: ascension,
    );
  }

  /// Hands one rank of [node] back for coins.
  RefundVerdict refundRank(TalentNode node) {
    final RefundVerdict verdict = TalentRespec.verdict(
      node: node,
      allNodes: nodesById.values,
      coins: coins,
    );
    if (!verdict.allowed) return verdict;

    applyStat(node.statKey, -node.bonusForRank(node.rank));
    node.rank--;
    points += verdict.refundedPoints;
    coins -= verdict.coinCost;
    dirty = true;
    reconcileResonances();
    reconcileAscensions();
    pruneLoadout();
    return verdict;
  }

  /// Refunds everything and returns the points handed back.
  int resetAll() {
    int refunded = 0;
    for (final TalentNode node in nodesById.values) {
      if (!node.isUnlocked) continue;
      refunded += node.investedCost;
      applyStat(node.statKey, -node.investedBonus);
      node.rank = 0;
    }
    for (final TalentResonance r in TalentResonanceData.all) {
      if (!activeResonances.remove(r.id)) continue;
      r.bonuses.forEach((String key, int value) => applyStat(key, -value));
    }
    for (final TalentAscension a in TalentAscensionData.all) {
      if (!activeAscensions.remove(a.id)) continue;
      a.bonuses.forEach((String key, int value) => applyStat(key, -value));
    }
    points += refunded;
    loadout = const TalentLoadout.empty();
    dirty = false;
    return refunded;
  }

  // ── Loadout ───────────────────────────────────────────────────────────────
  /// Drops slots whose ultimate is no longer owned.
  ///
  /// Deliberately does not fill free slots: auto-equipping every new ultimate
  /// would take away the choice the slots exist to create.
  void pruneLoadout() {
    final TalentLoadout next = loadout.prunedTo(ownedSkillIds.toSet());
    if (next.equipped.length != loadout.equipped.length) loadout = next;
  }

  bool isEquipped(TalentNode node) {
    final String? skillId = skillIdByNodeId[node.id];
    return skillId != null && loadout.contains(skillId);
  }

  /// Returns false when the slots are full and nothing changed.
  bool toggleEquipped(TalentNode node) {
    final String? skillId = skillIdByNodeId[node.id];
    if (skillId == null || !node.isUnlocked) return false;
    if (!loadout.contains(skillId) && loadout.isFull) return false;
    loadout = loadout.toggle(skillId);
    dirty = true;
    return true;
  }

  // ── Presets ───────────────────────────────────────────────────────────────
  Map<String, int> get currentRanks => <String, int>{
    for (final TalentNode node in nodesById.values)
      if (node.rank > 0) node.id: node.rank,
  };

  int get totalRanks => currentRanks.values.fold(0, (int a, int b) => a + b);

  BuildSwitchPlan planFor(TalentBuildPreset preset) => BuildSwitchPlan.between(
    nodes: nodesById.values,
    target: preset.ranks,
    availablePoints: points,
    availableCoins: coins,
  );

  /// Moves the live build onto [preset]. Returns false when unaffordable.
  bool applyPreset(TalentBuildPreset preset) {
    final BuildSwitchPlan plan = planFor(preset);
    if (plan.isNoOp || !plan.isAffordable) return false;

    // Refund first so the returned points can pay for the new ranks.
    for (final TalentNode node in nodesById.values) {
      final int want = (preset.ranks[node.id] ?? 0).clamp(0, node.maxRank);
      while (node.rank > want) {
        points += node.costForRank(node.rank);
        applyStat(node.statKey, -node.bonusForRank(node.rank));
        node.rank--;
      }
    }
    for (final TalentNode node in nodesById.values) {
      final int want = (preset.ranks[node.id] ?? 0).clamp(0, node.maxRank);
      while (node.rank < want) {
        final int next = node.rank + 1;
        points -= node.costForRank(next);
        applyStat(node.statKey, node.bonusForRank(next));
        node.rank = next;
      }
    }

    coins -= plan.coinCost;
    points = math.max(0, points);
    loadout = TalentLoadout(preset.equipped).prunedTo(ownedSkillIds.toSet());
    dirty = true;
    reconcileResonances();
    reconcileAscensions();
    return true;
  }

  void upsertPreset(TalentBuildPreset preset) {
    presets = <TalentBuildPreset>[
      ...presets.where((TalentBuildPreset p) => p.name != preset.name),
      preset,
    ];
  }

  void removePreset(String name) {
    presets = presets.where((TalentBuildPreset p) => p.name != name).toList();
  }
}
