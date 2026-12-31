import 'dart:ui' as ui;

import 'package:flutter/material.dart' hide Split;

import '../../localization/app_strings.dart';
import '../../models/split_data.dart';
import '../../services/preferences/unit_preferences_service.dart';
import '../../utils/formatters.dart';

@immutable
class LiveSplitBannerData {
  const LiveSplitBannerData({
    required this.kilometerNumber,
    required this.splitPaceText,
    this.deltaSecondsVsAverage,
    this.avgHeartRateBpm,
  });

  final int kilometerNumber;
  final String splitPaceText;
  final int? deltaSecondsVsAverage;
  final int? avgHeartRateBpm;

  factory LiveSplitBannerData.fromSplit(
    Split split, {
    double? sessionAveragePaceSeconds,
  }) {
    final splitPaceSeconds =
        split.computedPaceSecondsPerKm ??
        (split.time.inSeconds > 0 ? split.time.inSeconds.toDouble() : null);

    final String splitPaceText;
    final unit = UnitPreferencesService.instance.isImperial ? '/mi' : '/km';
    if (splitPaceSeconds != null && splitPaceSeconds > 0) {
      splitPaceText = RunCyraFormatters.formatPaceSeconds(
        splitPaceSeconds,
        includeUnit: true,
      );
    } else {
      splitPaceText = '--:-- $unit';
    }

    int? delta;
    if (splitPaceSeconds != null &&
        splitPaceSeconds > 0 &&
        sessionAveragePaceSeconds != null &&
        sessionAveragePaceSeconds > 0) {
      delta = (splitPaceSeconds - sessionAveragePaceSeconds).round();
    }

    final hr = split.avgHeartRate != null && split.avgHeartRate! > 0
        ? split.avgHeartRate!.round()
        : null;

    return LiveSplitBannerData(
      kilometerNumber: split.number,
      splitPaceText: splitPaceText,
      deltaSecondsVsAverage: delta,
      avgHeartRateBpm: hr,
    );
  }
}

/// Floating high-contrast split pill shown for 4 seconds upon completing each km.
class LiveSplitHudBanner extends StatelessWidget {
  const LiveSplitHudBanner({super.key, required this.data});

  final LiveSplitBannerData data;

  @override
  Widget build(BuildContext context) {
    final delta = data.deltaSecondsVsAverage;
    final Color accentColor;
    final String? deltaLabel;
    if (delta == null) {
      accentColor = const Color(0xFF38BDF8);
      deltaLabel = null;
    } else if (delta <= 0) {
      accentColor = const Color(0xFF30D158);
      deltaLabel = delta == 0 ? '0 s' : '$delta s';
    } else {
      accentColor = const Color(0xFFFF9F0A);
      deltaLabel = '+$delta s';
    }

    return ValueListenableBuilder<bool>(
      valueListenable: UnitPreferencesService.instance.isImperialNotifier,
      builder: (context, isImperial, _) {
        final unitLabel = isImperial ? 'MI' : 'KM';
        return Semantics(
          liveRegion: true,
          excludeSemantics: true,
          label:
              '${(isImperial ? 'Mile' : 'Kilometer').tr(context)} ${data.kilometerNumber}, ${'pace'.tr(context)} ${data.splitPaceText}'
              '${deltaLabel != null ? ', ${'delta {delta} vs average'.tr(context).replaceAll('{delta}', deltaLabel)}' : ''}'
              '${data.avgHeartRateBpm != null ? ', ${data.avgHeartRateBpm} bpm' : ''}',
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: const Color(0xFF141416).withValues(alpha: 0.95),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: accentColor.withValues(alpha: 0.55),
                width: 1.0,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.45),
                  blurRadius: 18,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: accentColor.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    '$unitLabel ${data.kilometerNumber}',
                    style: TextStyle(
                      color: accentColor,
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      fontFeatures: const [ui.FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    data.splitPaceText,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      fontFeatures: [ui.FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                if (deltaLabel != null) ...[
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: accentColor.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      deltaLabel,
                      style: TextStyle(
                        color: accentColor,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        fontFeatures: const [ui.FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ],
                if (data.avgHeartRateBpm != null) ...[
                  const SizedBox(width: 8),
                  Text(
                    '${data.avgHeartRateBpm} bpm',
                    style: const TextStyle(
                      color: Color(0xFF9A9AA0),
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      fontFeatures: [ui.FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}
