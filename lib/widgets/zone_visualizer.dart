import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'common/accessible_visual_encoding.dart';

import '../localization/app_strings.dart';
import '../models/user_zones.dart';
import '../models/zone_data.dart';
import '../services/preferences/unit_preferences_service.dart';
import '../theme/app_theme.dart';

/// Advanced zone visualizer with proportional bar design
/// Each zone shows a 100% width bar with proportional fill based on time spent
class ZoneVisualizer extends StatelessWidget {
  final int? currentZone;
  final String
  type; // 'hr' for heart rate, 'pace' for pace, 'speed' for cycling
  final ZoneBreakdown? zoneBreakdown;
  final List<ZoneDistribution>? zoneDistributions;
  final UserZoneConfig? userZoneConfig;
  final bool isCyclingPower;
  final List<ZoneHeaderMetric> headerMetrics;
  final bool embedded;

  const ZoneVisualizer({
    super.key,
    this.currentZone,
    required this.type,
    this.zoneBreakdown,
    this.zoneDistributions,
    this.userZoneConfig,
    this.isCyclingPower = false,
    this.headerMetrics = const [],
    this.embedded = false,
  });

  @override
  Widget build(BuildContext context) {
    final isHR = type == 'hr';
    final isPace = type == 'pace';
    final isPower = type == 'power';

    final distributions = zoneDistributions ?? _deriveDistributions();
    final dominantZone = distributions.isEmpty
        ? null
        : (List<ZoneDistribution>.from(
            distributions,
          )..sort((a, b) => b.percentage.compareTo(a.percentage))).first;
    final accentColor = isHR
        ? const Color(0xFFE53935)
        : isPace
        ? const Color(0xFF2563EB)
        : isPower
        ? const Color(0xFF7C3AED)
        : const Color(0xFFF59E0B);
    final totalMinutes = distributions.fold<int>(
      0,
      (sum, item) => sum + item.duration.inMinutes,
    );
    final activeZones = distributions
        .where((item) => item.percentage > 0)
        .length;
    final balanceScore = _balanceScore(distributions, dominantZone);

    return LayoutBuilder(
      builder: (context, constraints) {
        final isCompact = constraints.maxWidth < 380;

        final content = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (!embedded || dominantZone != null) ...[
              _buildHeroSection(
                context: context,
                accentColor: accentColor,
                dominantZone: dominantZone,
                totalMinutes: totalMinutes,
                activeZones: activeZones,
                isCompact: isCompact,
              ),
              const SizedBox(height: 12),
            ],
            if (headerMetrics.isNotEmpty) ...[
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: headerMetrics
                    .map(
                      (metric) => _buildHeaderMetric(
                        metric,
                        accentColor,
                        isCompact: isCompact,
                      ),
                    )
                    .toList(),
              ),
              const SizedBox(height: 14),
            ],
            if (distributions.isNotEmpty) ...[
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFFF2F2F7),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: Colors.black.withValues(alpha: 0.05),
                    width: 0.8,
                  ),
                ),
                child: isCompact
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Center(
                            child: ZoneDonutChart(
                              distributions: distributions,
                              size: 114,
                              strokeWidth: 18,
                            ),
                          ),
                          const SizedBox(height: 16),
                          _buildOverviewPanel(
                            distributions,
                            dominantZone,
                            accentColor,
                            totalMinutes,
                            activeZones,
                            balanceScore,
                            isCompact: isCompact,
                          ),
                        ],
                      )
                    : Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          ZoneDonutChart(
                            distributions: distributions,
                            size: 114,
                            strokeWidth: 18,
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: _buildOverviewPanel(
                              distributions,
                              dominantZone,
                              accentColor,
                              totalMinutes,
                              activeZones,
                              balanceScore,
                              isCompact: isCompact,
                            ),
                          ),
                        ],
                      ),
              ),
              const SizedBox(height: 14),
              _buildDistributionBar(
                distributions,
                accentColor,
                isCompact: isCompact,
              ),
              const SizedBox(height: 14),
              _buildIntensityRail(distributions, accentColor),
              const SizedBox(height: 18),
              ...distributions.map(
                (d) => _buildZoneRow(d, isCompact: isCompact),
              ),
            ] else ...[
              _buildEmptyState(),
            ],
          ],
        );

        if (embedded) {
          return content;
        }

        return Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: Colors.black.withValues(alpha: 0.06),
              width: 0.8,
            ),
          ),
          padding: const EdgeInsets.all(18),
          child: content,
        );
      },
    );
  }

  Widget _buildHeroSection({
    required BuildContext context,
    required Color accentColor,
    required ZoneDistribution? dominantZone,
    required int totalMinutes,
    required int activeZones,
    required bool isCompact,
  }) {
    if (embedded && dominantZone == null) {
      return const SizedBox.shrink();
    }

    final title = type == 'hr'
        ? 'Heart Rate Zones'.tr()
        : type == 'pace'
        ? 'Pace Zones'.tr()
        : type == 'power'
        ? 'Power Zones'.tr()
        : 'Speed Zones'.tr();
    final subtitle = dominantZone == null
        ? 'No activity stream available yet'.tr()
        : 'Most time in {zone}'.trWith({'zone': dominantZone.name});

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF2F2F7),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: Colors.black.withValues(alpha: 0.05),
          width: 0.8,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: accentColor.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: accentColor.withValues(alpha: 0.22),
                width: 0.8,
              ),
            ),
            child: Icon(
              type == 'hr'
                  ? Icons.favorite_rounded
                  : type == 'pace'
                  ? Icons.speed_rounded
                  : type == 'power'
                  ? Icons.bolt_rounded
                  : Icons.directions_bike_rounded,
              size: 20,
              color: accentColor,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (!embedded) ...[
                  Text(
                    title,
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF1C1C1E),
                    ),
                    maxLines: isCompact ? 2 : 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                ],
                Text(
                  subtitle,
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xFF6C6C70),
                    fontWeight: FontWeight.w500,
                  ),
                  maxLines: isCompact ? 2 : 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _buildHeroChip(
                      label: 'Load',
                      value: totalMinutes == 0 ? '--' : '$totalMinutes min',
                      accentColor: accentColor,
                      isCompact: isCompact,
                    ),
                    _buildHeroChip(
                      label: 'Active zones',
                      value: '$activeZones / 5',
                      accentColor: accentColor,
                      isCompact: isCompact,
                    ),
                    _buildHeroChip(
                      label: 'Focus',
                      value: _intensityDescriptor(dominantZone),
                      accentColor: accentColor,
                      isCompact: isCompact,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeroChip({
    required String label,
    required String value,
    required Color accentColor,
    required bool isCompact,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: Colors.black.withValues(alpha: 0.06),
          width: 0.8,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 10,
              color: Color(0xFF6C6C70),
              fontWeight: FontWeight.w600,
            ),
            maxLines: isCompact ? 2 : 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 3),
          Text(
            value,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: Color(0xFF1C1C1E),
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  Widget _buildHeaderMetric(
    ZoneHeaderMetric metric,
    Color accentColor, {
    required bool isCompact,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFF2F2F7),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: Colors.black.withValues(alpha: 0.05),
          width: 0.8,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            metric.label,
            style: const TextStyle(
              fontSize: 10,
              color: Color(0xFF6C6C70),
              fontWeight: FontWeight.w700,
              letterSpacing: 0.5,
            ),
            maxLines: isCompact ? 2 : 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 4),
          Text(
            metric.value,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: Color(0xFF1C1C1E),
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            softWrap: false,
          ),
        ],
      ),
    );
  }

  Widget _buildOverviewPanel(
    List<ZoneDistribution> distributions,
    ZoneDistribution? dominantZone,
    Color accentColor,
    int totalMinutes,
    int activeZones,
    int balanceScore, {
    required bool isCompact,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: Colors.black.withValues(alpha: 0.06),
          width: 0.8,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Zone snapshot'.tr(),
            style: const TextStyle(
              color: AppTheme.shellMuted,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _buildMiniStat(
                  'Tracked',
                  '$totalMinutes min',
                  accentColor,
                  isCompact: isCompact,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _buildMiniStat(
                  'Top zone',
                  dominantZone == null ? '--' : 'Z${dominantZone.zone}',
                  dominantZone?.color ?? accentColor,
                  isCompact: isCompact,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _buildMiniStat(
                  'Spread',
                  '$activeZones zones',
                  accentColor,
                  isCompact: isCompact,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _buildMiniStat(
                  'Balance',
                  '$balanceScore/100',
                  accentColor,
                  isCompact: isCompact,
                ),
              ),
            ],
          ),
          if (dominantZone != null) ...[
            const SizedBox(height: 12),
            Text(
              '{zone} held {percentage}% of the session.'.trWith({
                'zone': dominantZone.name,
                'percentage': dominantZone.percentage.toStringAsFixed(0),
              }),
              style: const TextStyle(
                fontSize: 12,
                color: AppTheme.shellMuted,
                height: 1.3,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildMiniStat(
    String label,
    String value,
    Color accentColor, {
    required bool isCompact,
  }) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: accentColor.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: accentColor.withValues(alpha: 0.16)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 10,
              color: AppTheme.shellMuted,
              fontWeight: FontWeight.w700,
            ),
            maxLines: isCompact ? 2 : 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w900,
              color: Color(0xFF1C1C1E),
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            softWrap: false,
          ),
        ],
      ),
    );
  }

  List<ZoneDistribution> _deriveDistributions() {
    if (zoneBreakdown == null || zoneBreakdown!.blocks.isEmpty) {
      return [];
    }

    final totals = zoneBreakdown!.zoneTotals;
    final percentages = zoneBreakdown!.zonePercentages;
    final totalSeconds = zoneBreakdown!.totalTime.inSeconds;
    if (totalSeconds == 0) return [];

    final zones = userZoneConfig?.hrZones ?? _defaultHRZones();
    final isPace = type == 'pace';
    final isSpeed = type == 'speed';
    final isPower = type == 'power';
    final powerZones = _powerZonesForConfig();

    return List.generate(5, (index) {
      final zone = index + 1;
      final duration = totals[zone] ?? Duration.zero;
      if (duration.inSeconds == 0) return null;

      final percentage = percentages[zone] ?? 0.0;
      final zoneConfig = zones.firstWhere(
        (z) => z.zone == zone,
        orElse: () => _defaultHRZones().first,
      );

      String rangeLabel;
      Color color;
      String name;

      if (isSpeed) {
        name = _speedZoneName(zone);
        color = _speedZoneColor(zone);
        rangeLabel = _speedZoneRange(zone);
      } else if (isPace) {
        final paceZones = userZoneConfig?.paceZones ?? _defaultPaceZones();
        final paceZone = paceZones.firstWhere(
          (z) => z.zone == zone,
          orElse: () => paceZones.first,
        );
        name = paceZone.name;
        color = paceZone.color;
        rangeLabel = paceZone.paceRange;
      } else if (isPower) {
        final powerZone = powerZones.firstWhere(
          (z) => z.zone == zone,
          orElse: () => _defaultPowerZones().first,
        );
        name = powerZone.name;
        color = powerZone.color;
        rangeLabel = powerZone.powerRange;
      } else {
        name = zoneConfig.name;
        color = zoneConfig.color;
        rangeLabel = zoneConfig.hrRange;
      }

      return ZoneDistribution(
        zone: zone,
        name: name,
        duration: duration,
        percentage: percentage,
        color: color,
        rangeLabel: rangeLabel,
      );
    }).whereType<ZoneDistribution>().toList();
  }

  List<HRZone> _defaultHRZones() {
    return [
      HRZone(1, 'Recovery', 95, 114, const Color(0xFF2196F3)),
      HRZone(2, 'Endurance', 114, 133, const Color(0xFF4CAF50)),
      HRZone(3, 'Tempo', 133, 152, const Color(0xFFFF9800)),
      HRZone(4, 'Threshold', 152, 171, const Color(0xFFF44336)),
      HRZone(5, 'VO2 Max', 171, 190, const Color(0xFF9C27B0)),
    ];
  }

  List<PaceZone> _defaultPaceZones() {
    return [
      PaceZone(1, 'Recovery', 360, 300, const Color(0xFF2196F3)),
      PaceZone(2, 'Easy', 300, 240, const Color(0xFF4CAF50)),
      PaceZone(3, 'Tempo', 240, 210, const Color(0xFFFF9800)),
      PaceZone(4, 'Threshold', 210, 180, const Color(0xFFF44336)),
      PaceZone(5, 'VO2 Max', 180, 120, const Color(0xFF9C27B0)),
    ];
  }

  List<PowerZone> _defaultPowerZones() {
    return [
      PowerZone(1, 'Active Recovery', 0, 150, const Color(0xFF2196F3)),
      PowerZone(2, 'Endurance', 150, 200, const Color(0xFF4CAF50)),
      PowerZone(3, 'Tempo', 200, 250, const Color(0xFFFF9800)),
      PowerZone(4, 'Threshold', 250, 300, const Color(0xFFF44336)),
      PowerZone(5, 'VO2 Max', 300, 450, const Color(0xFF9C27B0)),
    ];
  }

  List<PowerZone> _powerZonesForConfig() {
    if (userZoneConfig == null) return _defaultPowerZones();

    final cyclingZones = userZoneConfig!.cyclingPowerZones;
    final runningZones = userZoneConfig!.runningPowerZones;

    if (isCyclingPower) {
      if (cyclingZones.isNotEmpty) return cyclingZones;
      if (runningZones.isNotEmpty) return runningZones;
    } else {
      if (runningZones.isNotEmpty) return runningZones;
      if (cyclingZones.isNotEmpty) return cyclingZones;
    }

    return _defaultPowerZones();
  }

  String _speedZoneName(int zone) {
    const names = ['Recovery', 'Endurance', 'Tempo', 'Threshold', 'VO2 Max'];
    return names[zone - 1];
  }

  Color _speedZoneColor(int zone) {
    const colors = [
      Color(0xFF2196F3),
      Color(0xFF4CAF50),
      Color(0xFFFF9800),
      Color(0xFFF44336),
      Color(0xFF9C27B0),
    ];
    return colors[zone - 1];
  }

  String _speedZoneRange(int zone) {
    final units = UnitPreferencesService.instance;
    const bounds = <(double, double?)>[
      (0, 15),
      (15, 22),
      (22, 28),
      (28, 35),
      (35, null),
    ];
    final (low, high) = bounds[zone - 1];
    final lowStr = units.speedInPreferredUnit(low).round();
    if (high == null) {
      return '$lowStr+ ${units.speedUnit}';
    }
    final highStr = units.speedInPreferredUnit(high).round();
    return '$lowStr-$highStr ${units.speedUnit}';
  }

  Widget _buildDistributionBar(
    List<ZoneDistribution> distributions,
    Color accentColor, {
    required bool isCompact,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              'Distribution'.tr(),
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: Color(0xFF1C1C1E),
              ),
            ),
            const Spacer(),
            Text(
              '{n} active zone|{n} active zones|{n} active zones'.trPlural(
                distributions.length,
              ),
              style: const TextStyle(
                fontSize: 11,
                color: AppTheme.shellMuted,
                fontWeight: FontWeight.w600,
              ),
              maxLines: isCompact ? 2 : 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.right,
            ),
          ],
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: const Color(0xFFF2F2F7),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: Colors.black.withValues(alpha: 0.05)),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 32),
              child: Row(
                children: distributions.map((d) {
                  return Expanded(
                    flex: (d.percentage * 100).round().clamp(1, 100),
                    child: Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [d.color.withValues(alpha: 0.85), d.color],
                        ),
                      ),
                      child: Center(
                        child: Text(
                          d.percentage >= 12
                              ? 'Z${d.zone} ${d.percentage.round()}%'
                              : (d.percentage >= 5 ? 'Z${d.zone}' : ''),
                          maxLines: 1,
                          overflow: TextOverflow.fade,
                          softWrap: false,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 12,
          runSpacing: 4,
          children: distributions.map((d) {
            final hatchStyle = switch (d.zone) {
              1 => VisualHatchStyle.stipple,
              2 => VisualHatchStyle.diagonal,
              3 => VisualHatchStyle.crossHatch,
              4 => VisualHatchStyle.diagonal,
              _ => VisualHatchStyle.crossHatch,
            };
            return AccessibleLegendItem(
              swatch: VisualHatchSwatch(
                color: d.color,
                style: hatchStyle,
                size: 12,
                borderRadius: 3,
              ),
              label: 'Z${d.zone} ${d.percentage.round()}%',
              textStyle: const TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w600,
                color: AppTheme.shellMuted,
              ),
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildIntensityRail(
    List<ZoneDistribution> distributions,
    Color accentColor,
  ) {
    final totalPercentage = distributions.fold<double>(
      0,
      (sum, item) => sum + item.percentage,
    );

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF2F2F7),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.black.withValues(alpha: 0.05)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'Intensity ladder'.tr(),
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF1C1C1E),
                ),
              ),
              const Spacer(),
              Text(
                totalPercentage == 0
                    ? '--'
                    : '${totalPercentage.toStringAsFixed(0)}% mapped',
                style: const TextStyle(
                  fontSize: 11,
                  color: AppTheme.shellMuted,
                  fontWeight: FontWeight.w700,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                softWrap: false,
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: List.generate(5, (index) {
              final zone = index + 1;
              final item = distributions.cast<ZoneDistribution?>().firstWhere(
                (entry) => entry?.zone == zone,
                orElse: () => null,
              );
              final color = item?.color ?? Colors.grey.shade300;
              final percentage = item?.percentage ?? 0.0;
              final height = 18 + (percentage * 0.55).clamp(0.0, 54.0);
              return Expanded(
                child: Padding(
                  padding: EdgeInsets.only(right: index == 4 ? 0 : 8),
                  child: Column(
                    children: [
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 220),
                        height: height,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.bottomCenter,
                            end: Alignment.topCenter,
                            colors: [color.withValues(alpha: 0.45), color],
                          ),
                          borderRadius: BorderRadius.circular(14),
                          boxShadow: [
                            BoxShadow(
                              color: color.withValues(alpha: 0.14),
                              blurRadius: 12,
                              offset: const Offset(0, 6),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Z$zone',
                        style: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.shellMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
          ),
        ],
      ),
    );
  }

  Widget _buildZoneRow(ZoneDistribution dist, {required bool isCompact}) {
    final isActive = currentZone == dist.zone;
    final percentage = dist.percentage.clamp(0.0, 100.0);
    final fillWidth = percentage / 100.0;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: isActive
              ? dist.color.withValues(alpha: 0.08)
              : const Color(0xFFF2F2F7),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: isActive
                ? dist.color.withValues(alpha: 0.40)
                : Colors.black.withValues(alpha: 0.05),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [dist.color.withValues(alpha: 0.82), dist.color],
                    ),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Center(
                    child: Text(
                      'Z${dist.zone}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 11,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        dist.name,
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 14,
                          color: isActive
                              ? dist.color
                              : const Color(0xFF1C1C1E),
                        ),
                        maxLines: isCompact ? 2 : 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        dist.rangeLabel,
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppTheme.shellMuted,
                        ),
                        maxLines: isCompact ? 2 : 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                SizedBox(
                  width: isCompact ? 58 : 72,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        dist.formattedDuration,
                        style: const TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 14,
                          color: Color(0xFF1C1C1E),
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        '${percentage.toStringAsFixed(1)}%',
                        style: const TextStyle(
                          fontSize: 10,
                          color: AppTheme.shellMuted,
                          fontWeight: FontWeight.w700,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: Semantics(
                    label: dist.name,
                    value: '${(fillWidth.clamp(0.0, 1.0) * 100).round()}%',
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: Stack(
                        children: [
                          Container(
                            height: 14,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(999),
                              color: const Color(0xFFE5E5EA),
                            ),
                          ),
                          FractionallySizedBox(
                            alignment: Alignment.centerLeft,
                            widthFactor: fillWidth,
                            child: Container(
                              height: 14,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(999),
                                gradient: LinearGradient(
                                  colors: [
                                    dist.color.withValues(alpha: 0.72),
                                    dist.color,
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: dist.color.withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    percentage >= 30
                        ? 'Primary'
                        : percentage >= 15
                        ? 'Support'
                        : 'Touch',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      color: dist.color,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    softWrap: false,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            ExcludeSemantics(
              child: Stack(
                children: [
                  Container(
                    height: 6,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(999),
                      color: dist.color.withValues(alpha: 0.10),
                    ),
                  ),
                  FractionallySizedBox(
                    alignment: Alignment.centerLeft,
                    widthFactor: fillWidth,
                    child: Container(
                      height: 6,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(999),
                        color: dist.color.withValues(alpha: 0.95),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: const Color(0xFFF2F2F7),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: Colors.black.withValues(alpha: 0.05),
          width: 0.8,
        ),
      ),
      child: Column(
        children: [
          const Icon(
            Icons.insights_rounded,
            color: Color(0xFF8E8E93),
            size: 26,
          ),
          const SizedBox(height: 10),
          Text(
            'No zone data available'.tr(),
            style: const TextStyle(
              color: Color(0xFF1C1C1E),
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Connect heart rate, pace, or power streams to unlock this view.'
                .tr(),
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Color(0xFF6C6C70),
              fontSize: 12,
              height: 1.35,
            ),
          ),
        ],
      ),
    );
  }

  int _balanceScore(
    List<ZoneDistribution> distributions,
    ZoneDistribution? dominantZone,
  ) {
    if (distributions.isEmpty || dominantZone == null) return 0;
    final dominantPenalty = dominantZone.percentage.clamp(0.0, 100.0) * 0.7;
    final activeBonus =
        distributions.where((item) => item.percentage > 0).length * 8;
    return (100 - dominantPenalty + activeBonus).round().clamp(18, 100);
  }

  String _intensityDescriptor(ZoneDistribution? dominantZone) {
    if (dominantZone == null) return '--';
    switch (dominantZone.zone) {
      case 1:
        return 'Recovery';
      case 2:
        return 'Aerobic';
      case 3:
        return 'Tempo';
      case 4:
        return 'Threshold';
      case 5:
        return 'VO2';
      default:
        return 'Mixed';
    }
  }
}

class ZoneHeaderMetric {
  final String label;
  final String value;

  const ZoneHeaderMetric({required this.label, required this.value});
}

/// Widget for visualizing zone distribution as a pie/donut chart
class ZoneDonutChart extends StatelessWidget {
  final ZoneBreakdown? zoneBreakdown;
  final List<ZoneDistribution>? distributions;
  final double size;
  final double strokeWidth;

  const ZoneDonutChart({
    super.key,
    this.zoneBreakdown,
    this.distributions,
    this.size = 120,
    this.strokeWidth = 20,
  }) : assert(zoneBreakdown != null || distributions != null);

  @override
  Widget build(BuildContext context) {
    final segments = distributions != null
        ? distributions!
              .where((dist) => dist.percentage > 0)
              .map(
                (dist) => _DonutSegment(
                  label: 'Z${dist.zone}',
                  color: dist.color,
                  percentage: dist.percentage / 100,
                ),
              )
              .toList()
        : zoneBreakdown!.zonePercentages.entries
              .where((entry) => entry.value > 0)
              .map(
                (entry) => _DonutSegment(
                  label: 'Z${entry.key}',
                  color: _getZoneColor(entry.key),
                  percentage: entry.value / 100,
                ),
              )
              .toList();
    final totalTime = distributions != null
        ? distributions!.fold<Duration>(
            Duration.zero,
            (sum, dist) => sum + dist.duration,
          )
        : zoneBreakdown!.totalTime;

    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Semantics(
            image: true,
            label:
                'Zone distribution donut chart, ${segments.length} active zones, total ${totalTime.inMinutes} minutes',
            child: CustomPaint(
              size: Size(size, size),
              painter: _DonutPainter(
                segments: segments,
                strokeWidth: strokeWidth,
              ),
            ),
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _formatTotalTime(totalTime),
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF1C1C1E),
                ),
              ),
              Text(
                'Total'.tr(),
                style: const TextStyle(fontSize: 10, color: Color(0xFF6C6C70)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Color _getZoneColor(int zone) {
    const colors = [
      Color(0xFF2196F3),
      Color(0xFF4CAF50),
      Color(0xFFFF9800),
      Color(0xFFF44336),
      Color(0xFF9C27B0),
    ];
    return colors[zone - 1];
  }

  String _formatTotalTime(Duration duration) {
    final hours = duration.inHours;
    final mins = duration.inMinutes.remainder(60);
    if (hours > 0) {
      return '${hours}h ${mins}m';
    }
    return '${mins}m';
  }
}

class _DonutSegment {
  final String label;
  final Color color;
  final double percentage;

  _DonutSegment({
    required this.label,
    required this.color,
    required this.percentage,
  });
}

class _DonutPainter extends CustomPainter {
  final List<_DonutSegment> segments;
  final double strokeWidth;

  _DonutPainter({required this.segments, required this.strokeWidth});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width - strokeWidth) / 2;
    const startAngle = -math.pi / 2;

    double currentAngle = startAngle;

    for (final segment in segments) {
      final sweepAngle = 2 * math.pi * segment.percentage;
      final paint = Paint()
        ..color = segment.color
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.butt;

      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        currentAngle,
        sweepAngle,
        false,
        paint,
      );

      // Crisp radial divider between adjacent slices (SC 1.4.1)
      if (segments.length > 1) {
        final innerR = radius - strokeWidth / 2;
        final outerR = radius + strokeWidth / 2;
        canvas.drawLine(
          Offset(
            center.dx + math.cos(currentAngle) * innerR,
            center.dy + math.sin(currentAngle) * innerR,
          ),
          Offset(
            center.dx + math.cos(currentAngle) * outerR,
            center.dy + math.sin(currentAngle) * outerR,
          ),
          Paint()
            ..color = Colors.white
            ..strokeWidth = 1.6,
        );
      }

      // Inline Z1-Z5 label pill on arcs >= 10%
      if (segment.percentage >= 0.10) {
        final midAngle = currentAngle + sweepAngle / 2;
        final labelPos = Offset(
          center.dx + math.cos(midAngle) * radius,
          center.dy + math.sin(midAngle) * radius,
        );
        drawLabelPill(
          canvas,
          labelPos,
          segment.label,
          backgroundColor: Colors.black.withValues(alpha: 0.70),
          textColor: Colors.white,
          fontSize: 8.0,
        );
      }

      currentAngle += sweepAngle;
    }
  }

  @override
  bool shouldRepaint(covariant _DonutPainter oldDelegate) {
    return oldDelegate.segments != segments;
  }
}
