import 'package:flutter/material.dart';
import '../../localization/app_strings.dart';
import '../../theme/app_theme.dart';

/// Minimalist horizontal dual-color Live HUD widget visualizing real-time substrate combustion
/// (Fat % vs Carbohydrate %) and glycogen depletion during exercise.
///
/// Designed in modern Apple/OLED style with tabular figures, subtle glow, and zone state badges.
class LiveFuelingWidget extends StatelessWidget {
  final double fatPercent; // 0.0 to 100.0
  final double choPercent; // 0.0 to 100.0
  final double? fatGramsPerHour;
  final double? choGramsPerHour;
  final bool
  isAboveVt2; // True when runner crossed anaerobic threshold (acidosis)
  final bool
  isAboveVt1; // True when runner crossed aerobic ceiling (Z2 ceiling)
  final double currentPaceSecPerKm;

  const LiveFuelingWidget({
    super.key,
    required this.fatPercent,
    required this.choPercent,
    this.fatGramsPerHour,
    this.choGramsPerHour,
    this.isAboveVt2 = false,
    this.isAboveVt1 = false,
    this.currentPaceSecPerKm = 0.0,
  });

  static const Color _fatGold = Color(0xFFFFB800);
  static const Color _choCoral = Color(0xFFFF3B30);
  static const Color _bgCapsule = Color(0xFF0F1219);
  static const Color _borderSubtle = Color(0x1AFFFFFF);

  @override
  Widget build(BuildContext context) {
    // Normalize percentages to sum to 100
    final total = fatPercent + choPercent;
    final normalizedFat = total > 0 ? (fatPercent / total) : 0.5;
    final normalizedCho = total > 0 ? (choPercent / total) : 0.5;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: _bgCapsule,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isAboveVt2
              ? _choCoral.withValues(alpha: 0.45)
              : (isAboveVt1 ? _fatGold.withValues(alpha: 0.25) : _borderSubtle),
          width: 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.4),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
          if (isAboveVt2)
            BoxShadow(
              color: _choCoral.withValues(alpha: 0.18),
              blurRadius: 20,
              spreadRadius: -2,
            ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildZoneHeader(),
          const SizedBox(height: 8),
          _buildSegmentedBar(normalizedFat, normalizedCho),
          const SizedBox(height: 6),
          _buildGramRatesRow(),
        ],
      ),
    );
  }

  Widget _buildZoneHeader() {
    String zoneName;
    Color zoneColor;
    IconData zoneIcon;

    if (isAboveVt2) {
      zoneName = 'ANAEROBIC ACIDOSIS (PURE GLYCOGEN)'.tr();
      zoneColor = _choCoral;
      zoneIcon = Icons.warning_amber_rounded;
    } else if (isAboveVt1) {
      zoneName = 'TRANSITION ZONE (LACTATE BUFFERING)'.tr();
      zoneColor = const Color(0xFFFF9500);
      zoneIcon = Icons.speed_rounded;
    } else {
      zoneName = 'AEROBIC BASE (OPTIMAL FAT OXIDATION)'.tr();
      zoneColor = const Color(0xFF00D2FF);
      zoneIcon = Icons.eco_rounded;
    }

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Row(
          children: [
            Icon(zoneIcon, size: 12, color: zoneColor),
            const SizedBox(width: 5),
            Text(
              zoneName,
              style: TextStyle(
                color: zoneColor,
                fontSize: 9.5,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.5,
              ),
            ),
          ],
        ),
        Text(
          'TYMEWEAR LIVE',
          style: TextStyle(
            color: AppTheme.textTertiary,
            fontSize: 9,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.8,
          ),
        ),
      ],
    );
  }

  Widget _buildSegmentedBar(double fatFrac, double choFrac) {
    return Container(
      constraints: const BoxConstraints(minHeight: 24),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Row(
          children: [
            // Fat segment
            Expanded(
              flex: (fatFrac * 1000).round().clamp(1, 1000),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                curve: Curves.easeOutCubic,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      _fatGold.withValues(alpha: 0.95),
                      _fatGold.withValues(alpha: 0.75),
                    ],
                  ),
                ),
                alignment: Alignment.center,
                child: (fatFrac >= 0.15)
                    ? Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const ExcludeSemantics(
                            child: Text('🧈', style: TextStyle(fontSize: 10)),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            'Tuky ${(fatFrac * 100).round()}%',
                            style: const TextStyle(
                              color: Colors.black,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w900,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                        ],
                      )
                    : const SizedBox.shrink(),
              ),
            ),
            // Carbohydrate segment
            Expanded(
              flex: (choFrac * 1000).round().clamp(1, 1000),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                curve: Curves.easeOutCubic,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      _choCoral.withValues(alpha: 0.75),
                      _choCoral.withValues(alpha: 0.95),
                    ],
                  ),
                ),
                alignment: Alignment.center,
                child: (choFrac >= 0.15)
                    ? Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const ExcludeSemantics(
                            child: Text('🍚', style: TextStyle(fontSize: 10)),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            'Sacharidy ${(choFrac * 100).round()}%',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w900,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                        ],
                      )
                    : const SizedBox.shrink(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildGramRatesRow() {
    final fatGh = fatGramsPerHour ?? (fatPercent * 0.8);
    final choGh = choGramsPerHour ?? (choPercent * 1.5);

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Row(
          children: [
            const Icon(Icons.circle, size: 6, color: _fatGold),
            const SizedBox(width: 4),
            Text(
              '${fatGh.toStringAsFixed(0)} g/h',
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.75),
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
        Row(
          children: [
            const Icon(Icons.circle, size: 6, color: _choCoral),
            const SizedBox(width: 4),
            Text(
              '${choGh.toStringAsFixed(0)} g/h',
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.75),
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ],
    );
  }
}
