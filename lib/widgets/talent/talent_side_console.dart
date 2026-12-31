import 'package:flutter/material.dart';
import '../../localization/app_strings.dart';
import '../cyra/cyra_focusable_tap.dart';

import '../../models/talent_projection.dart';
import '../../models/talent_resonance.dart';
import 'talent_projection_card.dart';
import 'talent_resonance_bar.dart';
import 'talent_stat_console.dart';
import 'talent_tree_theme.dart';
import '../../theme/app_theme.dart';

/// Biometric console: radar plus the six attribute rails.
///
/// Used as a permanent side rail on wide layouts and inside a bottom sheet on
/// phones, so both form factors show exactly the same read-out.
class TalentSideConsole extends StatelessWidget {
  const TalentSideConsole({
    super.key,
    required this.stats,
    required this.preview,
    required this.palette,
    required this.ambient,
    required this.overall,
    required this.availablePoints,
    required this.highlightKey,
    required this.onAllocate,
    required this.projection,
    required this.projectionPreview,
    required this.resonanceLadder,
    required this.branchCompletion,
    required this.onTapResonance,
    required this.loadoutBar,
    required this.ascensionStrip,
    this.padding = const EdgeInsets.all(16),
  });

  final TalentStats stats;
  final TalentStats? preview;
  final TalentPalette palette;
  final Animation<double> ambient;
  final int overall;
  final int availablePoints;
  final String? highlightKey;
  final ValueChanged<String> onAllocate;
  final TalentProjection projection;
  final TalentProjection? projectionPreview;
  final List<TalentResonance> resonanceLadder;
  final double branchCompletion;
  final ValueChanged<TalentResonance> onTapResonance;

  /// Race slots for owned ultimates.
  final Widget loadoutBar;

  /// Cross-branch convergence ladder.
  final Widget ascensionStrip;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 5,
                height: 16,
                decoration: BoxDecoration(
                  color: palette.core,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
              const SizedBox(width: 8),
              Semantics(
                header: true,
                headingLevel: 3,
                child: Text(
                  'BIOMETRIC RADAR'.tr(context),
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.85),
                    fontSize: 10.5,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1.6,
                  ),
                ),
              ),
              const Spacer(),
              Text(
                'OVR $overall',
                style: TextStyle(
                  color: palette.spark,
                  fontSize: 11,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 250,
            child: TalentStatRadar(
              stats: stats,
              preview: preview,
              palette: palette,
              ambient: ambient,
            ),
          ),
          const SizedBox(height: 10),
          TalentResonanceBar(
            palette: palette,
            ladder: resonanceLadder,
            completion: branchCompletion,
            ambient: ambient,
            onTapTier: onTapResonance,
          ),
          const SizedBox(height: 10),
          ascensionStrip,
          const SizedBox(height: 10),
          loadoutBar,
          const SizedBox(height: 10),
          TalentProjectionCard(
            current: projection,
            preview: projectionPreview,
            palette: palette,
          ),
          const SizedBox(height: 10),
          TalentStatDeck(
            stats: stats,
            availablePoints: availablePoints,
            highlightKey: highlightKey,
            palette: palette,
            onAllocate: onAllocate,
          ),
          const SizedBox(height: 6),
          Text(
            (availablePoints > 0
                    ? 'You can assign free points directly to attributes or invest them in the talent tree.'
                    : 'Earn points by racing, training, and advancing in the academy.')
                .tr(context),
            style: TextStyle(
              color: AppTheme.textMuted,
              fontSize: 10,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }
}

/// Floating camera rail: jump to the next pick, toggle the overview and zoom.
class TalentCameraControls extends StatelessWidget {
  const TalentCameraControls({
    super.key,
    required this.palette,
    required this.overview,
    required this.hasSuggestion,
    required this.onJumpToSuggestion,
    required this.onToggleOverview,
    required this.onZoomIn,
    required this.onZoomOut,
    required this.onToggleListMode,
  });

  final TalentPalette palette;
  final bool overview;
  final bool hasSuggestion;
  final VoidCallback onJumpToSuggestion;
  final VoidCallback onToggleOverview;
  final VoidCallback onZoomIn;
  final VoidCallback onZoomOut;

  /// Switches to the linear, screen-reader friendly rendering.
  final VoidCallback onToggleListMode;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        TalentCameraButton(
          icon: Icons.my_location_rounded,
          tooltip: 'Jump to next suggested talent'.tr(context),
          palette: palette,
          highlight: hasSuggestion,
          onTap: onJumpToSuggestion,
        ),
        const SizedBox(height: 8),
        TalentCameraButton(
          icon: overview ? Icons.zoom_in_map_rounded : Icons.fit_screen_rounded,
          tooltip: (overview ? 'Back to detail' : 'Show full tree').tr(context),
          palette: palette,
          toggled: overview,
          onTap: onToggleOverview,
        ),
        const SizedBox(height: 8),
        TalentCameraButton(
          icon: Icons.add_rounded,
          tooltip: 'Zoom in'.tr(context),
          palette: palette,
          onTap: onZoomIn,
        ),
        const SizedBox(height: 8),
        TalentCameraButton(
          icon: Icons.remove_rounded,
          tooltip: 'Zoom out'.tr(context),
          palette: palette,
          onTap: onZoomOut,
        ),
        const SizedBox(height: 8),
        TalentCameraButton(
          icon: Icons.format_list_bulleted_rounded,
          tooltip: 'Show as list'.tr(context),
          palette: palette,
          onTap: onToggleListMode,
        ),
      ],
    );
  }
}

class TalentCameraButton extends StatelessWidget {
  const TalentCameraButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.palette,
    required this.onTap,
    this.highlight = false,
    this.toggled,
  });

  final IconData icon;
  final String tooltip;
  final TalentPalette palette;
  final VoidCallback onTap;
  final bool highlight;
  final bool? toggled;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      excludeFromSemantics: true,
      child: CyraFocusableTap(
        useMaterialInk: true,
        semanticLabel: tooltip,
        toggled: toggled,
        onTap: onTap,
        borderRadius: BorderRadius.circular(13),
        child: Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.45),
            borderRadius: BorderRadius.circular(13),
            border: Border.all(
              color: highlight
                  ? palette.core.withValues(alpha: 0.55)
                  : Colors.white.withValues(alpha: 0.10),
            ),
            boxShadow: highlight
                ? <BoxShadow>[
                    BoxShadow(
                      color: palette.glow.withValues(alpha: 0.18),
                      blurRadius: 12,
                    ),
                  ]
                : null,
          ),
          child: Icon(
            icon,
            size: 17,
            color: highlight
                ? palette.spark
                : Colors.white.withValues(alpha: 0.7),
          ),
        ),
      ),
    );
  }
}
