import 'package:flutter/material.dart';
import '../../localization/app_strings.dart';
import '../../services/analytics/ventilatory_threshold_engine_service.dart';

/// Minimalist Apple/OLED style card presenting the athlete's metabolic thresholds (VT1 & VT2)
/// and optimal FatMax endurance pacing.
class MetabolicThresholdCard extends StatelessWidget {
  final VentilatoryThresholdProfile profile;
  final VoidCallback? onRetestPressed;
  final VoidCallback? onSharePressed;

  const MetabolicThresholdCard({
    super.key,
    required this.profile,
    this.onRetestPressed,
    this.onSharePressed,
  });

  // Apple/OLED Neon Palette
  static const Color _bgCard = Color(0xFF12151D);
  static const Color _vt1Cyan = Color(0xFF00D2FF);
  static const Color _vt2Coral = Color(0xFFFF3B30);
  static const Color _fatGold = Color(0xFFFFB800);
  static const Color _textMuted = Color(0xFF8E8E93);
  static const Color _borderSubtle = Color(0x0FFFFFFF);

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: _bgCard,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: _borderSubtle, width: 1.0),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.65),
            blurRadius: 36,
            offset: const Offset(0, 14),
          ),
          BoxShadow(
            color: _vt1Cyan.withValues(alpha: 0.05),
            blurRadius: 40,
            spreadRadius: -10,
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(28),
        child: Padding(
          padding: const EdgeInsets.all(22.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildHeader(context),
              const SizedBox(height: 20),
              _buildTwinThresholdPillars(context),
              const SizedBox(height: 18),
              _buildFatMaxBanner(context),
              const SizedBox(height: 16),
              _buildActionableRecommendation(context),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Row(
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: const BoxDecoration(
                color: _vt1Cyan,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(color: _vt1Cyan, blurRadius: 6, spreadRadius: 1),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              'METABOLIC CERTIFICATE'.tr(context),
              style: TextStyle(
                color: _textMuted,
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.2,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.04),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.white.withValues(alpha: 0.07)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.bolt_rounded, size: 12, color: _vt1Cyan),
              const SizedBox(width: 4),
              Text(
                'TYMEWEAR ENGINE',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.85),
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.6,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildTwinThresholdPillars(BuildContext context) {
    return Row(
      children: [
        // VT1 Aerobic Ceiling
        Expanded(
          child: _buildThresholdColumn(
            label: 'AEROBIC CEILING'.tr(context),
            subLabel: 'First threshold (VT1)'.tr(context),
            pace: profile.vt1.paceMinPerKm,
            hrBpm: profile.vt1.heartRateBpm.round(),
            veLmin: profile.vt1.minuteVentilationLmin,
            color: _vt1Cyan,
            zoneTag: 'End of Zone 2'.tr(context),
            description: 'End of pure fat burning'.tr(context),
          ),
        ),
        const SizedBox(width: 14),
        // Vertical Divider with subtle gradient
        Container(
          width: 1,
          height: 148,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Colors.white.withValues(alpha: 0.0),
                Colors.white.withValues(alpha: 0.12),
                Colors.white.withValues(alpha: 0.0),
              ],
            ),
          ),
        ),
        const SizedBox(width: 14),
        // VT2 Anaerobic Threshold
        Expanded(
          child: _buildThresholdColumn(
            label: 'ANAEROBIC THRESHOLD'.tr(context),
            subLabel: 'Second threshold (VT2 / RCP)'.tr(context),
            pace: profile.vt2.paceMinPerKm,
            hrBpm: profile.vt2.heartRateBpm.round(),
            veLmin: profile.vt2.minuteVentilationLmin,
            color: _vt2Coral,
            zoneTag: 'Lactate break'.tr(context),
            description: 'Metabolic acidosis (40-60 min)'.tr(context),
          ),
        ),
      ],
    );
  }

  Widget _buildThresholdColumn({
    required String label,
    required String subLabel,
    required String pace,
    required int hrBpm,
    required double veLmin,
    required Color color,
    required String zoneTag,
    required String description,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.22), width: 1.0),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: color,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.8,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  zoneTag,
                  style: TextStyle(
                    color: color,
                    fontSize: 9,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          // Dominant Pace display
          Text(
            pace,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 26,
              fontWeight: FontWeight.w900,
              letterSpacing: -0.5,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 8),
          // Heart rate and ventilation badges
          Row(
            children: [
              Icon(Icons.favorite_rounded, size: 13, color: color),
              const SizedBox(width: 4),
              Text(
                '$hrBpm bpm',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '•  ${veLmin.toStringAsFixed(1)} L/m',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.65),
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            description,
            style: TextStyle(
              color: _textMuted,
              fontSize: 10.5,
              fontWeight: FontWeight.w400,
              height: 1.25,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFatMaxBanner(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: _fatGold.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _fatGold.withValues(alpha: 0.20)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: _fatGold.withValues(alpha: 0.14),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.local_fire_department_rounded,
              size: 16,
              color: _fatGold,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'FATMAX (PEAK FAT OXIDATION)'.tr(context),
                      style: const TextStyle(
                        color: _fatGold,
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.6,
                      ),
                    ),
                    Text(
                      '{g} g fat/h'
                          .tr(context)
                          .replaceAll(
                            '{g}',
                            profile.fatMax.fatOxidationGramsPerHour
                                .toStringAsFixed(1),
                          ),
                      style: const TextStyle(
                        color: _fatGold,
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  'Optimal endurance base pace: {pace} ({hr} bpm).'
                      .tr(context)
                      .replaceAll('{pace}', profile.fatMax.paceMinPerKm)
                      .replaceAll(
                        '{hr}',
                        '${profile.fatMax.heartRateBpm.round()}',
                      ),
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.8),
                    fontSize: 11,
                    fontWeight: FontWeight.w400,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionableRecommendation(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.03),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.05)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.tips_and_updates_outlined,
            size: 16,
            color: _vt1Cyan,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              profile.recommendation,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.85),
                fontSize: 12,
                fontWeight: FontWeight.w400,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
