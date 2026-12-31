import 'package:flutter/material.dart';

import '../../localization/app_strings.dart';
import '../../models/talent_projection.dart';
import 'talent_tree_theme.dart';
import '../../theme/app_theme.dart';

/// Race-time projection for the current build, with a live preview of what the
/// selected talent would change.
///
/// Points only feel expensive once they are priced in seconds.
class TalentProjectionCard extends StatelessWidget {
  const TalentProjectionCard({
    super.key,
    required this.current,
    required this.preview,
    required this.palette,
  });

  final TalentProjection current;

  /// Projection if the selected talent's next rank were bought.
  final TalentProjection? preview;
  final TalentPalette palette;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.42),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.07)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(Icons.timer_outlined, size: 13, color: palette.spark),
              const SizedBox(width: 7),
              Text(
                'PERFORMANCE PROJECTION'.tr(context),
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.8),
                  fontSize: 9,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.6,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              Expanded(
                child: _ProjectionTile(
                  label: '100 M',
                  value: TalentProjection.formatSeconds(current.sprint100m),
                  // Lower is better on a clock, so the sign is inverted on
                  // purpose: a faster projection reads as a gain.
                  delta: preview == null
                      ? null
                      : preview!.sprint100m - current.sprint100m,
                  lowerIsBetter: true,
                  decimals: 2,
                  unit: ' s',
                  palette: palette,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _ProjectionTile(
                  label: '1500 M',
                  value: TalentProjection.formatSeconds(current.middle1500m),
                  delta: preview == null
                      ? null
                      : preview!.middle1500m - current.middle1500m,
                  lowerIsBetter: true,
                  decimals: 1,
                  unit: ' s',
                  palette: palette,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          _IndexRail(
            label: 'EXPLOSIVENESS'.tr(context),
            value: current.explosiveness,
            previewValue: preview?.explosiveness,
            color: const Color(0xFFF43F5E),
          ),
          const SizedBox(height: 6),
          _IndexRail(
            label: 'STAMINA',
            value: current.stamina,
            previewValue: preview?.stamina,
            color: const Color(0xFFF59E0B),
          ),
        ],
      ),
    );
  }
}

class _ProjectionTile extends StatelessWidget {
  const _ProjectionTile({
    required this.label,
    required this.value,
    required this.delta,
    required this.lowerIsBetter,
    required this.decimals,
    required this.unit,
    required this.palette,
  });

  final String label;
  final String value;
  final double? delta;
  final bool lowerIsBetter;
  final int decimals;
  final String unit;
  final TalentPalette palette;

  @override
  Widget build(BuildContext context) {
    final double? d = delta;
    final bool improves =
        d != null && (lowerIsBetter ? d < -0.0005 : d > 0.0005);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.03),
        borderRadius: BorderRadius.circular(11),
        border: Border.all(
          color: improves
              ? palette.core.withValues(alpha: 0.4)
              : Colors.white.withValues(alpha: 0.05),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            label,
            style: TextStyle(
              color: AppTheme.textTertiary,
              fontSize: 8,
              fontWeight: FontWeight.w900,
              letterSpacing: 1.1,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 15,
              fontWeight: FontWeight.w900,
            ),
          ),
          if (improves)
            Text(
              TalentProjection.formatDelta(d, decimals: decimals, unit: unit),
              style: TextStyle(
                color: palette.spark,
                fontSize: 9.5,
                fontWeight: FontWeight.w900,
              ),
            ),
        ],
      ),
    );
  }
}

class _IndexRail extends StatelessWidget {
  const _IndexRail({
    required this.label,
    required this.value,
    required this.previewValue,
    required this.color,
  });

  final String label;
  final double value;
  final double? previewValue;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final double gain = ((previewValue ?? value) - value).clamp(0, 100);

    return Row(
      children: <Widget>[
        SizedBox(
          width: 68,
          child: Text(
            label,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.5),
              fontSize: 8,
              fontWeight: FontWeight.w900,
              letterSpacing: 0.8,
            ),
          ),
        ),
        Expanded(
          child: Semantics(
            label: label,
            value:
                '${value.round()} / 100${gain > 0 ? ', +${gain.round()}' : ''}',
            child: SizedBox(
              height: 6,
              child: LayoutBuilder(
                builder: (BuildContext context, BoxConstraints constraints) {
                  final double total = constraints.maxWidth;
                  return Stack(
                    children: <Widget>[
                      Container(
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.05),
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                      if (gain > 0)
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 420),
                          width: ((value + gain) / 100).clamp(0.0, 1.0) * total,
                          decoration: BoxDecoration(
                            color: color.withValues(alpha: 0.35),
                            borderRadius: BorderRadius.circular(3),
                          ),
                        ),
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 420),
                        curve: Curves.easeOutCubic,
                        width: (value / 100).clamp(0.0, 1.0) * total,
                        decoration: BoxDecoration(
                          color: color,
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        SizedBox(
          width: 26,
          child: Text(
            value.round().toString(),
            textAlign: TextAlign.right,
            style: TextStyle(
              color: color,
              fontSize: 11,
              fontWeight: FontWeight.w900,
            ),
          ),
        ),
      ],
    );
  }
}
