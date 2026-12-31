import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

import '../../localization/app_strings.dart';
import '../../models/talent_node.dart';
import 'talent_glyph.dart';
import 'talent_node_card.dart';
import 'talent_tree_layout.dart';
import 'talent_tree_theme.dart';
import '../../theme/app_theme.dart';

/// Linear, scrollable rendering of a branch.
///
/// The constellation is a pan/zoom canvas, which is effectively unreachable
/// with a screen reader or a keyboard. This is the same data as a plain list —
/// every node in prerequisite order, fully focusable — so the tree is usable
/// without the canvas at all.
class TalentListView extends StatelessWidget {
  const TalentListView({
    super.key,
    required this.constellation,
    required this.ambient,
    required this.availablePoints,
    required this.selectedId,
    required this.onSelect,
    required this.isUnlocked,
  });

  final TalentConstellation constellation;
  final Animation<double> ambient;
  final int availablePoints;
  final String? selectedId;
  final ValueChanged<TalentNodePlacement> onSelect;
  final bool Function(String id) isUnlocked;

  TalentNodeState _stateOf(TalentNode node) {
    if (node.isMaxed) return TalentNodeState.unlocked;
    final String? prereq = node.prerequisiteId;
    if (prereq != null && !isUnlocked(prereq)) return TalentNodeState.locked;
    if (node.nextRankCost > availablePoints) {
      return TalentNodeState.tooExpensive;
    }
    return node.isUnlocked
        ? TalentNodeState.upgradable
        : TalentNodeState.available;
  }

  @override
  Widget build(BuildContext context) {
    final List<TalentNodePlacement> ordered =
        List<TalentNodePlacement>.from(constellation.placements)
          ..sort((TalentNodePlacement a, TalentNodePlacement b) {
            final int byDepth = a.depth.compareTo(b.depth);
            return byDepth != 0 ? byDepth : a.lane.compareTo(b.lane);
          });

    return Semantics(
      role: SemanticsRole.radioGroup,
      container: true,
      explicitChildNodes: true,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 96),
        itemCount: ordered.length,
        separatorBuilder: (BuildContext context, int index) =>
            const SizedBox(height: 8),
        itemBuilder: (BuildContext context, int index) => _Row(
          placement: ordered[index],
          palette: constellation.palette,
          state: _stateOf(ordered[index].node),
          ambient: ambient,
          selected: selectedId == ordered[index].node.id,
          onTap: () => onSelect(ordered[index]),
        ),
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({
    required this.placement,
    required this.palette,
    required this.state,
    required this.ambient,
    required this.selected,
    required this.onTap,
  });

  final TalentNodePlacement placement;
  final TalentPalette palette;
  final TalentNodeState state;
  final Animation<double> ambient;
  final bool selected;
  final VoidCallback onTap;

  String get _status {
    final TalentNode node = placement.node;
    switch (state) {
      case TalentNodeState.unlocked:
        return node.maxRank > 1
            ? 'MAX ${node.rank}/${node.maxRank}'
            : 'ACTIVE'.tr();
      case TalentNodeState.available:
        return '{pts} Pt · unlock'.trWith({'pts': node.nextRankCost});
      case TalentNodeState.upgradable:
        return '{pts} Pt · upgrade to {rank}'.trWith({
          'pts': node.nextRankCost,
          'rank': node.rank + 1,
        });
      case TalentNodeState.tooExpensive:
        return 'Need points ({pts} Pt)'.trWith({'pts': node.nextRankCost});
      case TalentNodeState.locked:
        return 'Locked by previous node'.tr();
    }
  }

  @override
  Widget build(BuildContext context) {
    final TalentNode node = placement.node;
    final bool lit = node.isUnlocked;

    return Material(
      color: Colors.transparent,
      child: Semantics(
        button: false,
        selected: selected,
        checked: selected,
        inMutuallyExclusiveGroup: true,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
            decoration: BoxDecoration(
              color: selected
                  ? palette.core.withValues(alpha: 0.12)
                  : Colors.white.withValues(alpha: 0.028),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: selected
                    ? palette.core.withValues(alpha: 0.55)
                    : Colors.white.withValues(alpha: 0.06),
              ),
            ),
            child: Row(
              children: <Widget>[
                // Indentation carries the tree depth that the canvas showed
                // spatially.
                SizedBox(width: placement.depth * 10.0),
                TalentGlyph(
                  node: node,
                  palette: palette,
                  ambient: ambient,
                  size: 34,
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        node.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: lit
                              ? Colors.white
                              : Colors.white.withValues(alpha: 0.8),
                          fontSize: 12.5,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '+${lit ? node.investedBonus : node.statBonus} '
                        '${TalentStatPalette.label(node.statKey)} · $_status',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: AppTheme.textSecondary,
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                if (node.isActiveSkill)
                  const Icon(
                    Icons.bolt_rounded,
                    size: 15,
                    color: Color(0xFFFF6B6B),
                  ),
                const SizedBox(width: 4),
                Icon(
                  lit ? Icons.verified_rounded : Icons.chevron_right_rounded,
                  size: 17,
                  color: lit
                      ? palette.core
                      : Colors.white.withValues(alpha: 0.3),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
