import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../models/talent_build.dart';
import '../../models/talent_node.dart';
import 'talent_glyph.dart';
import 'talent_tree_theme.dart';
import '../../localization/app_strings.dart';

/// The three race slots and what is currently in them.
///
/// Ultimates are only useful once they are equipped, so the loadout has to be
/// visible from the tree rather than hidden behind a menu.
class TalentLoadoutBar extends StatelessWidget {
  const TalentLoadoutBar({
    super.key,
    required this.loadout,
    required this.skillNodes,
    required this.skillIdByNodeId,
    required this.ambient,
    required this.onTapSlot,
    required this.onTapEmpty,
  });

  final TalentLoadout loadout;

  /// Every owned ultimate node, keyed lookup for the equipped ids.
  final List<TalentNode> skillNodes;
  final Map<String, String> skillIdByNodeId;
  final Animation<double> ambient;

  /// Called with the node occupying a filled slot.
  final ValueChanged<TalentNode> onTapSlot;

  /// Called when an empty slot is tapped.
  final VoidCallback onTapEmpty;

  TalentNode? _nodeForSkill(String skillId) {
    for (final TalentNode node in skillNodes) {
      if (skillIdByNodeId[node.id] == skillId) return node;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 9, 12, 10),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.42),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Icon(
                Icons.bolt_rounded,
                size: 13,
                color: Color(0xFFFF6B6B),
              ),
              const SizedBox(width: 7),
              Flexible(
                child: Text(
                  'ZÁVODNÍ SLOTY',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.82),
                    fontSize: 9,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1.6,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '${loadout.equipped.length}/$kMaxEquippedSkills',
                style: TextStyle(
                  color: loadout.isFull
                      ? const Color(0xFFFF6B6B)
                      : Colors.white.withValues(alpha: 0.5),
                  fontSize: 10,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
          const SizedBox(height: 9),
          Row(
            children: <Widget>[
              for (int i = 0; i < kMaxEquippedSkills; i++)
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(
                      right: i == kMaxEquippedSkills - 1 ? 0 : 7,
                    ),
                    child: _Slot(
                      node: i < loadout.equipped.length
                          ? _nodeForSkill(loadout.equipped[i])
                          : null,
                      ambient: ambient,
                      onTapFilled: onTapSlot,
                      onTapEmpty: onTapEmpty,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Slot extends StatelessWidget {
  const _Slot({
    required this.node,
    required this.ambient,
    required this.onTapFilled,
    required this.onTapEmpty,
  });

  final TalentNode? node;
  final Animation<double> ambient;
  final ValueChanged<TalentNode> onTapFilled;
  final VoidCallback onTapEmpty;

  @override
  Widget build(BuildContext context) {
    final TalentNode? filled = node;
    final TalentPalette palette = filled == null
        ? TalentPalette.speed
        : TalentPalette.of(_branchOf(filled.id));

    return Semantics(
      button: true,
      label: filled == null ? 'Assign race talent slot' : filled.title,
      excludeSemantics: filled == null,
      onTap: filled == null ? onTapEmpty : () => onTapFilled(filled),
      child: InkWell(
        onTap: filled == null ? onTapEmpty : () => onTapFilled(filled),
        borderRadius: BorderRadius.circular(12),
        child: Container(
          height: 58,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          decoration: BoxDecoration(
            color: filled == null
                ? Colors.white.withValues(alpha: 0.03)
                : palette.core.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: filled == null
                  ? Colors.white.withValues(alpha: 0.10)
                  : palette.core.withValues(alpha: 0.5),
              style: filled == null ? BorderStyle.solid : BorderStyle.solid,
            ),
          ),
          child: filled == null
              ? Center(
                  child: Icon(
                    Icons.add_rounded,
                    size: 18,
                    color: Colors.white.withValues(alpha: 0.25),
                  ),
                )
              : Row(
                  children: <Widget>[
                    TalentGlyph(
                      node: filled,
                      palette: palette,
                      ambient: ambient,
                      size: 30,
                      showRankRing: false,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        filled.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 8.5,
                          height: 1.15,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }

  /// Ultimate ids carry their branch prefix, so the palette comes for free.
  static TalentBranch _branchOf(String nodeId) {
    if (nodeId.startsWith('end_')) return TalentBranch.endurance;
    if (nodeId.startsWith('men_')) return TalentBranch.mental;
    return TalentBranch.speed;
  }
}

/// Compact indicator used inside the node card / detail panel to show that an
/// ultimate is currently equipped.
class EquippedBadge extends StatelessWidget {
  const EquippedBadge({super.key, required this.ambient});

  final Animation<double> ambient;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: ambient,
      builder: (BuildContext context, Widget? child) {
        final double pulse = 0.5 + 0.5 * math.sin(ambient.value * 2 * math.pi);
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
          decoration: BoxDecoration(
            color: const Color(
              0xFFFF6B6B,
            ).withValues(alpha: 0.14 + 0.10 * pulse),
            borderRadius: BorderRadius.circular(6),
            border: Border.all(
              color: const Color(
                0xFFFF6B6B,
              ).withValues(alpha: 0.45 + 0.35 * pulse),
            ),
          ),
          child: child,
        );
      },
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(Icons.bolt_rounded, size: 10, color: Color(0xFFFF6B6B)),
          SizedBox(width: 4),
          Text(
            'VE SLOTU'.tr(),
            style: TextStyle(
              color: Color(0xFFFF6B6B),
              fontSize: 8,
              fontWeight: FontWeight.w900,
              letterSpacing: 0.8,
            ),
          ),
        ],
      ),
    );
  }
}
