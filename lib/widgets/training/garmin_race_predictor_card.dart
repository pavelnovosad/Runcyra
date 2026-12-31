import 'dart:ui' as ui;
import '../cyra/modal_semantics_scope.dart';
import 'package:flutter/material.dart';
import '../../models/training_session.dart';
import '../../models/user_profile.dart';
import '../../services/preferences/unit_preferences_service.dart';
import '../../services/training/garmin_race_time_predictor_service.dart';
import '../../services/haptic_service.dart';
import '../cyra/cyra_focusable_tap.dart';
import '../../localization/app_strings.dart';

/// Luxury Bento Card showcasing Garmin-grade Race Time Predictions
/// for 5K, 10K, Half Marathon and Marathon with trend indicators.
class GarminRacePredictorCard extends StatelessWidget {
  final List<TrainingSession> allSessions;
  final UserProfile? profile;
  final VoidCallback? onTap;

  const GarminRacePredictorCard({
    super.key,
    required this.allSessions,
    this.profile,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final summary = GarminRaceTimePredictorService.instance.predict(
      allSessions: allSessions,
      profile: profile,
    );

    return ValueListenableBuilder<bool>(
      valueListenable: UnitPreferencesService.instance.isImperialNotifier,
      builder: (context, _, _) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: const Color(0xFF141416),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.08),
            width: 0.8,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.35),
              blurRadius: 16,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header Row
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: const Color(0xFFFF9F0A).withValues(alpha: 0.12),
                        border: Border.all(
                          color: const Color(0xFFFF9F0A).withValues(alpha: 0.3),
                          width: 0.8,
                        ),
                      ),
                      child: const Center(
                        child: Icon(
                          Icons.timer_outlined,
                          color: Color(0xFFFF9F0A),
                          size: 16,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'RACE TIME PREDICTIONS'.tr(context),
                          style: const TextStyle(
                            color: Color(0xFF8E8E93),
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.6,
                          ),
                        ),
                        const Text(
                          'Garmin Race Predictor (VDOT)',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.2,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                // Calibrated VO2max Pill
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFF38BDF8).withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: const Color(0xFF38BDF8).withValues(alpha: 0.3),
                      width: 0.8,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.speed_rounded,
                        color: Color(0xFF38BDF8),
                        size: 12,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        'VO2 ${summary.effectiveVo2max.toStringAsFixed(1)}',
                        style: const TextStyle(
                          color: Color(0xFF38BDF8),
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          fontFeatures: [ui.FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // 2x2 Bento Grid of Predictions
            Row(
              children: [
                Expanded(
                  child: _buildDistanceTile(
                    context,
                    prediction: summary.fiveKm,
                    accentColor: const Color(0xFF38BDF8),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _buildDistanceTile(
                    context,
                    prediction: summary.tenKm,
                    accentColor: const Color(0xFF30D158),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: _buildDistanceTile(
                    context,
                    prediction: summary.halfMarathon,
                    accentColor: const Color(0xFFFF9F0A),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _buildDistanceTile(
                    context,
                    prediction: summary.marathon,
                    accentColor: const Color(0xFFFF453A),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 12),

            // Footer note on weekly mileage calibration
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Volume: {dist} / week'
                      .tr(context)
                      .replaceAll(
                        '{dist}',
                        UnitPreferencesService.instance.formatDistance(
                          summary.recentWeeklyMileageKm,
                          decimals: 1,
                        ),
                      ),
                  style: const TextStyle(
                    color: Color(0xFF8E8E93),
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                    fontFeatures: [ui.FontFeature.tabularFigures()],
                  ),
                ),
                CyraFocusableTap(
                  onTap: () {
                    HapticService.selection();
                    _showPredictorExplanationModal(context, summary);
                  },
                  child: Row(
                    children: [
                      Text(
                        'Calculation details'.tr(context),
                        style: const TextStyle(
                          color: Color(0xFF38BDF8),
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(width: 2),
                      const Icon(
                        Icons.chevron_right_rounded,
                        size: 14,
                        color: Color(0xFF38BDF8),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDistanceTile(
    BuildContext context, {
    required RacePredictionResult prediction,
    required Color accentColor,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      decoration: BoxDecoration(
        color: const Color(0xFF1E1E22),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.06),
          width: 0.8,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                prediction.distance.shortLabel,
                style: TextStyle(
                  color: accentColor,
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.5,
                ),
              ),
              if (prediction.trendDeltaSeconds != 0)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 1.5,
                  ),
                  decoration: BoxDecoration(
                    color: prediction.isImproved
                        ? const Color(0xFF30D158).withValues(alpha: 0.12)
                        : const Color(0xFFFF9F0A).withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    prediction.formattedTrendDelta,
                    style: TextStyle(
                      color: prediction.isImproved
                          ? const Color(0xFF30D158)
                          : const Color(0xFFFF9F0A),
                      fontSize: 9.5,
                      fontWeight: FontWeight.w700,
                      fontFeatures: const [ui.FontFeature.tabularFigures()],
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 5),
          Text(
            prediction.formattedTime,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 19,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
              fontFeatures: [ui.FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 2),
          Text(
            prediction.formattedPace,
            style: const TextStyle(
              color: Color(0xFF8E8E93),
              fontSize: 11,
              fontWeight: FontWeight.w600,
              fontFeatures: [ui.FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }

  void _showPredictorExplanationModal(
    BuildContext context,
    GarminRacePredictorSummary summary,
  ) {
    showCyraModalBottomSheet(
      context: context,
      semanticLabel: 'Race predictor algorithm'.tr(context),
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      enableVerticalScroll: true,
      builder: (ctx) {
        return Container(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 34),
          decoration: const BoxDecoration(
            color: Color(0xFF141416),
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.white24,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Semantics(
                header: true,
                headingLevel: 2,
                child: const Text(
                  'Algoritmus Garmin Race Predictor',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.3,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Race predictions combine Jack Daniels\' VDOT equation and Pete Riegel\'s fatigue power law, calibrated to your real 4-week running volume ({dist}/week).'
                    .tr(ctx)
                    .replaceAll(
                      '{dist}',
                      UnitPreferencesService.instance.formatDistance(
                        summary.recentWeeklyMileageKm,
                        decimals: 1,
                      ),
                    ),
                style: const TextStyle(
                  color: Color(0xFF8E8E93),
                  fontSize: 13,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 16),
              _buildModalMetricRow(
                'Estimated VO2max'.tr(ctx),
                '${summary.effectiveVo2max.toStringAsFixed(1)} ml/kg/min',
              ),
              const SizedBox(height: 8),
              _buildModalMetricRow(
                '4-week average'.tr(ctx),
                '{dist} / week'
                    .tr(ctx)
                    .replaceAll(
                      '{dist}',
                      UnitPreferencesService.instance.formatDistance(
                        summary.recentWeeklyMileageKm,
                        decimals: 1,
                      ),
                    ),
              ),
              const SizedBox(height: 8),
              _buildModalMetricRow(
                'Model confidence'.tr(ctx),
                '${summary.fiveKm.confidencePercent}%',
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: TextButton(
                  style: TextButton.styleFrom(
                    backgroundColor: Colors.white.withValues(alpha: 0.08),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  onPressed: () => Navigator.pop(ctx),
                  child: Text(
                    'Got it'.tr(ctx),
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildModalMetricRow(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: Color(0xFF8E8E93),
            fontSize: 13,
            fontWeight: FontWeight.w500,
          ),
        ),
        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 13,
            fontWeight: FontWeight.w700,
            fontFeatures: [ui.FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}
