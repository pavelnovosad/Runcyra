import '../../theme/app_theme.dart';
import 'dart:ui' as ui;
import '../cyra/modal_semantics_scope.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/training_session.dart';
import '../../services/preferences/unit_preferences_service.dart';
import '../../services/training/aerobic_decoupling_service.dart';
import '../cyra/cyra_focusable_tap.dart';
import '../../localization/app_strings.dart';

/// Clean, high-density Apple Bento card analyzing Cardiovascular Aerobic Decoupling (Pw:HR / Pace:HR).
///
/// Grounded in Joe Friel's sports science:
/// - Compares Efficiency Factor (Speed : Heart Rate) between 1st half and 2nd half.
/// - Decoupling < 3.5%: Excellent aerobic endurance foundation (zero/minimal drift).
/// - Decoupling 3.5–5.0%: Normal expected cardiovascular fatigue.
/// - Decoupling > 5.0%: Significant cardiac drift (dehydration, glycogen depletion, overheating).
///
/// If no heart rate was recorded, this widget gracefully returns `SizedBox.shrink()`
/// to preserve calm density without visual clutter.
class AerobicDecouplingCard extends StatelessWidget {
  final TrainingSession session;

  const AerobicDecouplingCard({super.key, required this.session});

  static final Expando<_CachedDecouplingResult> _decouplingCache =
      Expando<_CachedDecouplingResult>('aerobic_decoupling_cache');

  static const Color _bgCard = Color(0xFF141416);
  static const Color _borderSubtle = Color(
    0x14FFFFFF,
  ); // rgba(255,255,255,0.08)
  static const Color _textSecondary = Color(0xFF8E8E93);
  static const Color _greenCoupled = Color(0xFF30D158);
  static const Color _yellowMild = Color(0xFFFFD60A);
  static const Color _redDrift = Color(0xFFFF453A);
  static const Color _cyanNegative = Color(0xFF38BDF8);

  @override
  Widget build(BuildContext context) {
    final data = _resolveDecouplingData(session);
    if (data == null) {
      return const SizedBox.shrink();
    }

    final decouplingPct = data.decouplingPercent;
    final driftBpm = data.heartRateDriftBpm;
    final hr1 = data.firstHalfHeartRate;
    final hr2 = data.secondHalfHeartRate;
    final pace1 = data.firstHalfPaceSeconds;
    final pace2 = data.secondHalfPaceSeconds;

    final Color statusColor;
    final String statusLabel;
    final String coachTakeaway;

    if (decouplingPct < 0.0) {
      statusColor = _cyanNegative;
      statusLabel = 'Negative drift'.tr(context);
      coachTakeaway =
          'Excellent running economy. Your heart worked even more efficiently in the second half.'
              .tr(context);
    } else if (decouplingPct <= 3.5) {
      statusColor = _greenCoupled;
      statusLabel = 'Stable base (< 3.5%)'.tr(context);
      coachTakeaway =
          'Excellent cardiovascular stability. Stroke volume stayed steady with no signs of dehydration or fatigue.'
              .tr(context);
    } else if (decouplingPct <= 5.0) {
      statusColor = _yellowMild;
      statusLabel = 'Mild drift (3.5–5.0%)'.tr(context);
      coachTakeaway =
          'Normal mild drift. Heart rate crept up slightly in the second half, consistent with expected fatigue.'
              .tr(context);
    } else {
      statusColor = _redDrift;
      statusLabel = 'Cardiac drift (> 5.0%)'.tr(context);
      coachTakeaway =
          'Significant heart-rate drift (+{bpm} bpm at the same pace). Typical sign of dehydration, heat, or glycogen depletion.'
              .tr(context)
              .replaceAll('{bpm}', '${driftBpm.round()}');
    }

    final sign = decouplingPct > 0 ? '+' : '';
    final driftSign = driftBpm > 0 ? '+' : '';

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _bgCard,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _borderSubtle, width: 0.8),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.25),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          // Header: Micro-label and Science Info Button
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Container(
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(
                      color: statusColor.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(7),
                    ),
                    child: Icon(
                      Icons.monitor_heart_rounded,
                      size: 14,
                      color: statusColor,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'AEROBIC STABILITY (PW:HR DECOUPLING)'.tr(context),
                    style: const TextStyle(
                      color: _textSecondary,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.6,
                    ),
                  ),
                ],
              ),
              CyraFocusableTap(
                semanticLabel: 'More information'.tr(context),
                onTap: () {
                  HapticFeedback.lightImpact();
                  _showScienceExplainerModal(context);
                },
                child: Container(
                  width: 28,
                  height: 28,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.05),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.info_outline_rounded,
                    color: _textSecondary,
                    size: 15,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Main Metric Row: Decoupling % and Status Badge
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                '$sign${decouplingPct.toStringAsFixed(1)} %',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.5,
                  fontFeatures: const [ui.FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(width: 10),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 3.5,
                ),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: statusColor.withValues(alpha: 0.3),
                    width: 0.6,
                  ),
                ),
                child: Text(
                  statusLabel,
                  style: TextStyle(
                    color: statusColor,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Symmetrical 1st half vs. 2nd half comparison card
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: const Color(0xFF1C1C1E),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.06),
                width: 0.8,
              ),
            ),
            child: Row(
              children: [
                // 1. Polovina
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '1ST HALF'.tr(context),
                        style: const TextStyle(
                          color: _textSecondary,
                          fontSize: 9.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.4,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${hr1.round()} bpm',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          fontFeatures: [ui.FontFeature.tabularFigures()],
                        ),
                      ),
                      if (pace1 != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          UnitPreferencesService.instance
                              .formatPaceSecondsPerKm(pace1),
                          style: const TextStyle(
                            color: _textSecondary,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            fontFeatures: [ui.FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),

                // Arrow Divider
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 8),
                  child: Icon(
                    Icons.arrow_forward_rounded,
                    color: Color(0xFF636366),
                    size: 16,
                  ),
                ),

                // 2. Polovina
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '2ND HALF'.tr(context),
                        style: const TextStyle(
                          color: _textSecondary,
                          fontSize: 9.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.4,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Text(
                            '${hr2.round()} bpm',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              fontFeatures: [ui.FontFeature.tabularFigures()],
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            '($driftSign${driftBpm.round()})',
                            style: TextStyle(
                              color: statusColor,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              fontFeatures: const [
                                ui.FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ],
                      ),
                      if (pace2 != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          UnitPreferencesService.instance
                              .formatPaceSecondsPerKm(pace2),
                          style: const TextStyle(
                            color: _textSecondary,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            fontFeatures: [ui.FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),

          // Practical Coach Takeaway
          Text(
            coachTakeaway,
            style: const TextStyle(
              color: Color(0xFFB0B0B5),
              fontSize: 12,
              height: 1.35,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  static _DecouplingData? _resolveDecouplingData(TrainingSession session) {
    final cached = _decouplingCache[session];
    if (cached != null) {
      return cached.result;
    }
    final computed = _computeDecouplingData(session);
    _decouplingCache[session] = _CachedDecouplingResult(computed);
    return computed;
  }

  static _DecouplingData? _computeDecouplingData(TrainingSession session) {
    // 1. Try second-by-second measurement first
    final measured = const AerobicDecouplingService().analyze(session);
    if (measured != null) {
      double? pace1;
      double? pace2;
      if (measured.firstHalfEfficiency > 0) {
        // speed is km/h, convert to pace in s/km
        final speedMps1 =
            (measured.firstHalfEfficiency * measured.firstHalfHeartRate) / 3.6;
        if (speedMps1 > 0) pace1 = 1000.0 / speedMps1;
      }
      if (measured.secondHalfEfficiency > 0) {
        final speedMps2 =
            (measured.secondHalfEfficiency * measured.secondHalfHeartRate) /
            3.6;
        if (speedMps2 > 0) pace2 = 1000.0 / speedMps2;
      }

      return _DecouplingData(
        decouplingPercent: measured.decouplingPercent,
        heartRateDriftBpm: measured.heartRateDriftBpm,
        firstHalfHeartRate: measured.firstHalfHeartRate,
        secondHalfHeartRate: measured.secondHalfHeartRate,
        firstHalfPaceSeconds: pace1,
        secondHalfPaceSeconds: pace2,
      );
    }

    // 2. Fallback: split laps calculation
    final splits = session.splitsData?.splits;
    if (splits != null && splits.length >= 2) {
      final validSplits = splits
          .where(
            (s) =>
                s.avgHeartRate != null && s.avgHeartRate! > 0 && s.distance > 0,
          )
          .toList();
      if (validSplits.length >= 2) {
        final mid = validSplits.length ~/ 2;
        final half1 = validSplits.sublist(0, mid);
        final half2 = validSplits.sublist(mid);

        double totalDist1 = 0;
        double totalSecs1 = 0;
        double totalHrWeight1 = 0;
        for (final s in half1) {
          totalDist1 += s.distance;
          totalSecs1 += s.time.inSeconds;
          totalHrWeight1 += s.avgHeartRate! * s.distance;
        }

        double totalDist2 = 0;
        double totalSecs2 = 0;
        double totalHrWeight2 = 0;
        for (final s in half2) {
          totalDist2 += s.distance;
          totalSecs2 += s.time.inSeconds;
          totalHrWeight2 += s.avgHeartRate! * s.distance;
        }

        if (totalDist1 > 0 &&
            totalSecs1 > 0 &&
            totalDist2 > 0 &&
            totalSecs2 > 0) {
          final hr1 = totalHrWeight1 / totalDist1;
          final hr2 = totalHrWeight2 / totalDist2;
          final speed1 = (totalDist1 * 1000.0) / totalSecs1; // m/s
          final speed2 = (totalDist2 * 1000.0) / totalSecs2; // m/s

          final ef1 = speed1 / hr1;
          final ef2 = speed2 / hr2;
          if (ef1 > 0) {
            final decoupling = ((ef1 - ef2) / ef1) * 100.0;
            return _DecouplingData(
              decouplingPercent: decoupling,
              heartRateDriftBpm: hr2 - hr1,
              firstHalfHeartRate: hr1,
              secondHalfHeartRate: hr2,
              firstHalfPaceSeconds: totalSecs1 / totalDist1,
              secondHalfPaceSeconds: totalSecs2 / totalDist2,
            );
          }
        }
      }
    }

    return null;
  }

  void _showScienceExplainerModal(BuildContext context) {
    showCyraModalBottomSheet<void>(
      context: context,
      semanticLabel: 'Aerobic decoupling'.tr(context),
      backgroundColor: const Color(0xFF141416),
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.25),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Semantics(
                  header: true,
                  headingLevel: 2,
                  child: Text(
                    'What is Aerobic Decoupling?'.tr(ctx),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.3,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Aerobic decoupling compares the ratio between your speed and heart rate in the first vs. second half of a workout (Joe Friel / TrainingPeaks methodology).\n\n• < 3.5% (Green): Excellent endurance base. Your cardiac output stayed rock steady.\n• 3.5–5.0% (Yellow): Normal mild drift reflecting expected fatigue.\n• > 5.0% (Red): Significant cardiovascular drift. Your heart had to beat faster to maintain the same speed — a classic sign of dehydration, overheating, or muscle glycogen depletion.'
                      .tr(ctx),
                  style: const TextStyle(
                    color: Color(0xFFB0B0B5),
                    fontSize: 13,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () => Navigator.pop(ctx),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF1C1C1E),
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: BorderSide(
                          color: Colors.white.withValues(alpha: 0.1),
                          width: 0.8,
                        ),
                      ),
                    ).withDualContrastFocus(),
                    child: Text('Got it'.tr(ctx)),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _CachedDecouplingResult {
  final _DecouplingData? result;
  const _CachedDecouplingResult(this.result);
}

class _DecouplingData {
  final double decouplingPercent;
  final double heartRateDriftBpm;
  final double firstHalfHeartRate;
  final double secondHalfHeartRate;
  final double? firstHalfPaceSeconds;
  final double? secondHalfPaceSeconds;

  const _DecouplingData({
    required this.decouplingPercent,
    required this.heartRateDriftBpm,
    required this.firstHalfHeartRate,
    required this.secondHalfHeartRate,
    this.firstHalfPaceSeconds,
    this.secondHalfPaceSeconds,
  });
}
