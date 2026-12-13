import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../models/talent_node.dart';
import 'talent_tree_theme.dart';

/// Turns a flat list of [TalentNode]s into a constellation.
///
/// The layout is derived from the prerequisite graph, not from list order, so
/// adding or reshaping a branch does not require touching any coordinates.
@immutable
class TalentConstellation {
  const TalentConstellation({
    required this.branch,
    required this.palette,
    required this.placements,
    required this.links,
    required this.bounds,
  });

  final TalentBranch branch;
  final TalentPalette palette;
  final List<TalentNodePlacement> placements;
  final List<TalentLink> links;

  /// Tight box around every node card, used to fit the tree into the viewport.
  final Rect bounds;

  /// Ranks the athlete owns across this branch (not just unlocked nodes) — a
  /// maxed-out branch reads 38/38 rather than 14/14.
  int get unlockedCount =>
      placements.fold(0, (int sum, TalentNodePlacement p) => sum + p.node.rank);

  int get total => placements.fold(
    0,
    (int sum, TalentNodePlacement p) => sum + p.node.maxRank,
  );

  double get completion => total == 0 ? 0 : unlockedCount / total;

  /// How many nodes have at least one rank.
  int get openedNodes =>
      placements.where((TalentNodePlacement p) => p.node.isUnlocked).length;

  TalentNodePlacement? placementOf(String id) {
    for (final TalentNodePlacement p in placements) {
      if (p.node.id == id) return p;
    }
    return null;
  }

  /// The node the athlete should look at next.
  ///
  /// Opening new ground beats reinforcing owned talents, and within each group
  /// the cheapest, shallowest option wins — that keeps the suggestion moving
  /// outwards instead of parking on one rail.
  TalentNodePlacement? nextSuggestion(int availablePoints) {
    TalentNodePlacement? fresh;
    TalentNodePlacement? upgrade;

    bool better(TalentNodePlacement? best, TalentNodePlacement p) {
      if (best == null) return true;
      final int a = p.node.nextRankCost;
      final int b = best.node.nextRankCost;
      if (a != b) return a < b;
      return p.depth < best.depth;
    }

    for (final TalentNodePlacement p in placements) {
      if (p.node.isMaxed) continue;
      final String? prereq = p.node.prerequisiteId;
      if (prereq != null && !(placementOf(prereq)?.node.isUnlocked ?? false)) {
        continue;
      }
      if (p.node.nextRankCost > availablePoints) continue;

      if (p.node.isUnlocked) {
        if (better(upgrade, p)) upgrade = p;
      } else if (better(fresh, p)) {
        fresh = p;
      }
    }
    return fresh ?? upgrade;
  }

  /// Locked prerequisites between the root and [id], outermost last.
  ///
  /// Deep talents are otherwise a guessing game: this is what lets the detail
  /// panel say "this costs 9 points across 3 nodes" instead of just "locked".
  List<TalentNode> lockedPathTo(String id) {
    final List<TalentNode> chain = <TalentNode>[];
    final Set<String> seen = <String>{};
    String? cursor = id;
    while (cursor != null && seen.add(cursor)) {
      final TalentNodePlacement? placement = placementOf(cursor);
      if (placement == null) break;
      if (!placement.node.isUnlocked) chain.add(placement.node);
      cursor = placement.node.prerequisiteId;
    }
    return chain.reversed.toList();
  }

  /// Total points needed to open every locked node on the way to [id].
  int lockedPathCost(String id) => lockedPathTo(
    id,
  ).fold(0, (int sum, TalentNode n) => sum + n.costForRank(1));

  static const double _rowGap = 202;
  static const double _topMargin = 100;
  static const double _laneSpread = 296;
  static const double _bow = 46;
  static const double _spineWiggle = 26;

  /// Builds the constellation for [nodes] (one full branch).
  factory TalentConstellation.build(
    TalentBranch branch,
    List<TalentNode> nodes,
  ) {
    final Map<String, TalentNode> byId = <String, TalentNode>{
      for (final TalentNode n in nodes) n.id: n,
    };
    final Map<String, List<TalentNode>> childrenOf =
        <String, List<TalentNode>>{};
    TalentNode? root;
    for (final TalentNode n in nodes) {
      final String? prereq = n.prerequisiteId;
      if (prereq == null) {
        root ??= n;
      } else {
        childrenOf.putIfAbsent(prereq, () => <TalentNode>[]).add(n);
      }
    }
    root ??= nodes.first;

    int chainLength(TalentNode start) {
      int best = 1;
      for (final TalentNode child
          in childrenOf[start.id] ?? const <TalentNode>[]) {
        best = math.max(best, 1 + chainLength(child));
      }
      return best;
    }

    // Longest branch owns the spine; the rest alternate around it.
    final List<TalentNode> rootChildren = List<TalentNode>.from(
      childrenOf[root.id] ?? const <TalentNode>[],
    );
    final List<TalentNode> byLength = List<TalentNode>.from(rootChildren)
      ..sort(
        (TalentNode a, TalentNode b) =>
            chainLength(b).compareTo(chainLength(a)),
      );
    final Map<String, int> laneOf = <String, int>{};
    if (byLength.isNotEmpty) {
      laneOf[byLength.first.id] = 0;
      int side = -1;
      for (final TalentNode child in rootChildren) {
        if (laneOf.containsKey(child.id)) continue;
        laneOf[child.id] = side;
        side = side == -1 ? 1 : -1;
      }
    }

    final List<TalentNodePlacement> placements = <TalentNodePlacement>[];
    final List<TalentLink> links = <TalentLink>[];

    Offset positionFor(int lane, int depth) {
      final double centreX = TalentTreeMetrics.canvas.width / 2;
      final double y = _topMargin + depth * _rowGap;
      if (lane == 0) {
        return Offset(centreX + _spineWiggle * math.sin(depth * 1.9), y);
      }
      final double bow = _bow * math.sin(math.pi * depth / 5.4);
      return Offset(centreX + lane * (_laneSpread + bow), y);
    }

    TalentTier tierFor(TalentNode node, int depth, int lane) {
      if (depth == 0) return TalentTier.root;
      if (node.isActiveSkill) return TalentTier.capstone;
      if (depth == 1 && lane == 0) return TalentTier.hub;
      return depth >= 3 ? TalentTier.major : TalentTier.minor;
    }

    void walk(TalentNode node, int depth, int lane) {
      final Offset pos = positionFor(lane, depth);
      placements.add(
        TalentNodePlacement(
          node: node,
          center: pos,
          tier: tierFor(node, depth, lane),
          depth: depth,
          lane: lane,
        ),
      );
      for (final TalentNode child
          in childrenOf[node.id] ?? const <TalentNode>[]) {
        final int childLane = depth == 0 ? (laneOf[child.id] ?? 0) : lane;
        links.add(
          TalentLink(
            parent: node,
            child: child,
            from: pos,
            to: positionFor(childLane, depth + 1),
          ),
        );
        walk(child, depth + 1, childLane);
      }
    }

    walk(root, 0, 0);

    // Anything unreachable from the root still deserves a slot rather than
    // vanishing silently.
    for (final TalentNode n in nodes) {
      if (placements.any((TalentNodePlacement p) => p.node.id == n.id)) {
        continue;
      }
      final int fallbackDepth = placements.length % 5;
      placements.add(
        TalentNodePlacement(
          node: n,
          center: positionFor(0, fallbackDepth),
          tier: TalentTier.minor,
          depth: fallbackDepth,
          lane: 0,
        ),
      );
    }

    final Size card = TalentTreeMetrics.nodeCard;
    double minX = double.infinity, minY = double.infinity, maxX = 0, maxY = 0;
    for (final TalentNodePlacement p in placements) {
      minX = math.min(minX, p.center.dx - card.width / 2);
      minY = math.min(minY, p.center.dy - card.height / 2);
      maxX = math.max(maxX, p.center.dx + card.width / 2);
      maxY = math.max(maxY, p.center.dy + card.height / 2);
    }

    // Keep unresolved ids out of the link list.
    links.removeWhere((TalentLink l) => !byId.containsKey(l.child.id));

    return TalentConstellation(
      branch: branch,
      palette: TalentPalette.of(branch),
      placements: placements,
      links: links,
      bounds: Rect.fromLTRB(minX - 40, minY - 40, maxX + 40, maxY + 40),
    );
  }
}
