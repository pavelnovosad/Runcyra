import 'package:flutter/material.dart';
import '../cyra/cyra_focusable_tap.dart';

import '../../localization/app_strings.dart';
import '../../models/talent_ascension.dart';
import 'talent_tree_theme.dart';
import '../../theme/app_theme.dart';

/// Cross-branch progression: what breadth has already earned, and what the
/// weakest branch still has to reach.
class TalentAscensionStrip extends StatelessWidget {
  const TalentAscensionStrip({
    super.key,
    required this.weakestCompletion,
    required this.activeIds,
    required this.onTapTier,
  });

  /// Completion of the least-developed branch, 0..1 — the gate for every tier.
  final double weakestCompletion;
  final Set<String> activeIds;
  final ValueChanged<TalentAscension> onTapTier;

  @override
  Widget build(BuildContext context) {
    final TalentAscension? next = TalentAscensionData.next(weakestCompletion);
    final int earned = TalentAscensionData.achievedAt(weakestCompletion).length;

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: <Color>[
            TalentPalette.speed.core.withValues(alpha: 0.07),
            TalentPalette.endurance.core.withValues(alpha: 0.07),
            TalentPalette.mental.core.withValues(alpha: 0.07),
          ],
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: earned > 0
              ? Colors.white.withValues(alpha: 0.18)
              : Colors.white.withValues(alpha: 0.07),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Icon(
                Icons.workspaces_rounded,
                size: 13,
                color: Colors.white70,
              ),
              const SizedBox(width: 7),
              Flexible(
                child: Text(
                  'BRANCH CONVERGENCE'.tr(context),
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
                '$earned/${TalentAscensionData.all.length}',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.55),
                  fontSize: 10,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
          const SizedBox(height: 9),
          Row(
            children: <Widget>[
              for (int i = 0; i < TalentAscensionData.all.length; i++)
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(
                      right: i == TalentAscensionData.all.length - 1 ? 0 : 5,
                    ),
                    child: _Tier(
                      ascension: TalentAscensionData.all[i],
                      active: activeIds.contains(TalentAscensionData.all[i].id),
                      weakestCompletion: weakestCompletion,
                      previousThreshold: i == 0
                          ? 0
                          : TalentAscensionData
                                .all[i - 1]
                                .minCompletionPerBranch,
                      onTap: () => onTapTier(TalentAscensionData.all[i]),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            next == null
                ? 'All three constellations are maxed out.'.tr(context)
                : '{title} · weakest branch needs {target}% (now {now}%)'
                      .tr(context)
                      .replaceAll('{title}', next.title)
                      .replaceAll(
                        '{target}',
                        '${(next.minCompletionPerBranch * 100).round()}',
                      )
                      .replaceAll(
                        '{now}',
                        '${(weakestCompletion * 100).round()}',
                      ),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: AppTheme.textSecondary,
              fontSize: 9.5,
              height: 1.35,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _Tier extends StatelessWidget {
  const _Tier({
    required this.ascension,
    required this.active,
    required this.weakestCompletion,
    required this.previousThreshold,
    required this.onTap,
  });

  final TalentAscension ascension;
  final bool active;
  final double weakestCompletion;
  final double previousThreshold;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final double span = ascension.minCompletionPerBranch - previousThreshold;
    final double fill = span <= 0
        ? 1
        : ((weakestCompletion - previousThreshold) / span).clamp(0.0, 1.0);

    return Tooltip(
      message: '${ascension.title}\n${ascension.description}',
      excludeFromSemantics: true,
      child: CyraFocusableTap(
        useMaterialInk: true,
        expand: true,
        semanticLabel: cyraJoinSemanticParts([
          ascension.title,
          ascension.description,
        ]),
        excludeSemantics: true,
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: fill,
                minHeight: 7,
                backgroundColor: AppTheme.progressTrack,
                valueColor: AlwaysStoppedAnimation<Color>(
                  active ? Colors.white : Colors.white.withValues(alpha: 0.45),
                ),
                semanticsLabel: ascension.title,
              ),
            ),
            const SizedBox(height: 5),
            Text(
              'K${ascension.tier}',
              style: TextStyle(
                color: active
                    ? Colors.white
                    : Colors.white.withValues(alpha: fill > 0 ? 0.5 : 0.28),
                fontSize: 8,
                fontWeight: FontWeight.w900,
                letterSpacing: 0.4,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
