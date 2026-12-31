import 'package:flutter/material.dart';

import '../../localization/czech_plurals.dart';
import '../../models/talent_build.dart';
import 'talent_tree_theme.dart';
import '../../localization/app_strings.dart';
import '../../theme/app_theme.dart';

/// Saved builds, with the exact price of switching to each one.
///
/// Respeccing costs coins, so a preset has to say up front what it will take
/// rather than surprising the athlete after the fact.
class TalentPresetsSheet extends StatelessWidget {
  const TalentPresetsSheet({
    super.key,
    required this.presets,
    required this.palette,
    required this.planFor,
    required this.onApply,
    required this.onDelete,
    required this.onSaveCurrent,
    required this.currentRankTotal,
  });

  final List<TalentBuildPreset> presets;
  final TalentPalette palette;

  /// Cost of switching from the live build to a preset.
  final BuildSwitchPlan Function(TalentBuildPreset preset) planFor;
  final ValueChanged<TalentBuildPreset> onApply;
  final ValueChanged<TalentBuildPreset> onDelete;
  final VoidCallback onSaveCurrent;
  final int currentRankTotal;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF050912),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
        border: Border(
          top: BorderSide(color: palette.core.withValues(alpha: 0.35)),
        ),
      ),
      padding: EdgeInsets.fromLTRB(
        18,
        14,
        18,
        18 + MediaQuery.paddingOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Center(
            child: Container(
              width: 42,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: <Widget>[
              Icon(Icons.bookmarks_rounded, size: 15, color: palette.spark),
              const SizedBox(width: 9),
              Expanded(
                child: Semantics(
                  header: true,
                  headingLevel: 3,
                  child: Text(
                    'SAVED BUILDS'.tr(context),
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.88),
                      fontSize: 11,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1.6,
                    ),
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: onSaveCurrent,
                icon: Icon(Icons.add_rounded, size: 16, color: palette.core),
                label: Text(
                  'SAVE CURRENT'.tr(context),
                  style: TextStyle(
                    color: palette.core,
                    fontSize: 10,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.6,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          if (presets.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 22),
              child: Text(
                (currentRankTotal == 0
                        ? 'Nothing to save yet — spend a few points to save a build.'
                        : 'Save your current build so you can return to it anytime.')
                    .tr(context),
                style: TextStyle(
                  color: AppTheme.textSecondary,
                  fontSize: 12,
                  height: 1.45,
                ),
              ),
            )
          else
            Flexible(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: (presets.length * 88.0).clamp(76.0, 360.0),
                ),
                child: ListView.separated(
                  itemCount: presets.length,
                  separatorBuilder: (BuildContext context, int index) =>
                      const SizedBox(height: 10),
                  itemBuilder: (BuildContext context, int index) => _PresetTile(
                    preset: presets[index],
                    plan: planFor(presets[index]),
                    palette: palette,
                    onApply: () => onApply(presets[index]),
                    onDelete: () => onDelete(presets[index]),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _PresetTile extends StatelessWidget {
  const _PresetTile({
    required this.preset,
    required this.plan,
    required this.palette,
    required this.onApply,
    required this.onDelete,
  });

  final TalentBuildPreset preset;
  final BuildSwitchPlan plan;
  final TalentPalette palette;
  final VoidCallback onApply;
  final VoidCallback onDelete;

  String get _costLine {
    if (plan.isNoOp) return 'This is your current build.'.tr();
    final List<String> parts = <String>[];
    if (plan.ranksAdded > 0) {
      parts.add(
        '+{ranks} for {pts}'
            .tr()
            .replaceAll('{ranks}', ranksWord(plan.ranksAdded))
            .replaceAll('{pts}', pointsWord(plan.pointsSpent)),
      );
    }
    if (plan.ranksRemoved > 0) {
      parts.add(
        '−{n} for {coins}'
            .tr()
            .replaceAll('{n}', '${plan.ranksRemoved}')
            .replaceAll('{coins}', coinsWord(plan.coinCost)),
      );
    }
    return parts.join(' · ');
  }

  String? get _blocker {
    if (plan.isNoOp || plan.isAffordable) return null;
    final List<String> missing = <String>[];
    if (!plan.hasEnoughPoints) missing.add(pointsWord(plan.missingPoints));
    if (!plan.hasEnoughCoins) missing.add(coinsWord(plan.missingCoins));
    return 'Missing {items}'.tr().replaceAll('{items}', missing.join(' + '));
  }

  @override
  Widget build(BuildContext context) {
    final bool canApply = !plan.isNoOp && plan.isAffordable;
    final String? blocker = _blocker;

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.03),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: plan.isNoOp
              ? palette.core.withValues(alpha: 0.40)
              : Colors.white.withValues(alpha: 0.07),
        ),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  preset.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '{ranks} · {slots} equipped'.trWith({
                    'ranks': ranksWord(preset.totalRanks),
                    'slots': preset.equipped.length,
                  }),
                  style: TextStyle(
                    color: AppTheme.textMuted,
                    fontSize: 9.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  blocker ?? _costLine,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: blocker != null
                        ? const Color(0xFFFCA5A5)
                        : palette.spark.withValues(alpha: 0.9),
                    fontSize: 10,
                    height: 1.3,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          IconButton(
            tooltip: 'Delete build'.tr(context),
            visualDensity: VisualDensity.compact,
            onPressed: onDelete,
            icon: Icon(
              Icons.delete_outline_rounded,
              size: 18,
              color: Colors.white.withValues(alpha: 0.35),
            ),
          ),
          FilledButton(
            onPressed: canApply ? onApply : null,
            style: FilledButton.styleFrom(
              backgroundColor: palette.core,
              foregroundColor: AppTheme.onSurfaceForBackground(palette.core),
              disabledBackgroundColor: Colors.white.withValues(alpha: 0.05),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(11),
              ),
            ).withDualContrastFocus(),
            child: Text(
              (plan.isNoOp ? 'ACTIVE' : 'LOAD').tr(context),
              style: TextStyle(
                color: canApply
                    ? AppTheme.onSurfaceForBackground(palette.core)
                    : Colors.white30, // wcag-inactive: disabled control
                fontSize: 10.5,
                fontWeight: FontWeight.w900,
                letterSpacing: 0.7,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
