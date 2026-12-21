import 'package:flutter/material.dart';
import '../../models/user_zones.dart';
import '../../models/zone_data.dart';
import '../../utils/formatters.dart';

/// Service for calculating zone distributions from time-series data
class ZoneCalculationService {
  /// Calculate HR zone distribution from per-second HR data
  List<ZoneDistribution> calculateHRZoneDistribution(
    List<int> hrBySecond,
    UserZoneConfig config,
  ) {
    if (hrBySecond.isEmpty) return [];

    final totals = <int, Duration>{};
    for (int i = 1; i <= 5; i++) {
      totals[i] = Duration.zero;
    }

    // Count seconds in each zone
    for (final hr in hrBySecond) {
      final zone = _getZoneForHR(hr, config);
      totals[zone] = totals[zone]! + const Duration(seconds: 1);
    }

    final totalSeconds = hrBySecond.length;
    return _buildZoneDistributions(totals, totalSeconds, config.hrZones, true);
  }

  /// Calculate pace zone distribution from per-second pace data
  List<ZoneDistribution> calculatePaceZoneDistribution(
    List<double> paceBySecond,
    UserZoneConfig config,
  ) {
    if (paceBySecond.isEmpty) return [];

    final totals = <int, Duration>{};
    for (int i = 1; i <= 5; i++) {
      totals[i] = Duration.zero;
    }

    // Count seconds in each zone (valid pace only)
    for (final pace in paceBySecond) {
      if (pace <= 0 || pace > 3600) continue; // Skip invalid values
      final zone = _getZoneForPace(pace, config);
      totals[zone] = totals[zone]! + const Duration(seconds: 1);
    }

    final totalSeconds = paceBySecond.where((p) => p > 0 && p <= 3600).length;
    if (totalSeconds == 0) return [];

    return _buildZoneDistributions(
      totals,
      totalSeconds,
      config.paceZones,
      false,
    );
  }

  /// Calculate power zone distribution from per-second power data.
  List<ZoneDistribution> calculatePowerZoneDistribution(
    List<double> powerBySecond,
    UserZoneConfig config, {
    required bool isCycling,
  }) {
    if (powerBySecond.isEmpty) return [];

    final zones = _getPowerZones(config, isCycling);
    if (zones.isEmpty) return [];

    final totals = <int, Duration>{};
    for (final zone in zones) {
      totals[zone.zone] = Duration.zero;
    }

    for (final power in powerBySecond) {
      if (power < 0) continue;
      final zone = _getZoneForPower(power, zones);
      totals[zone] =
          (totals[zone] ?? Duration.zero) + const Duration(seconds: 1);
    }

    final totalSeconds = powerBySecond.where((p) => p >= 0).length;
    if (totalSeconds == 0) return [];

    return _buildPowerZoneDistributions(totals, totalSeconds, zones);
  }

  /// Determine HR zone from BPM value
  int getZoneForHR(int hr, UserZoneConfig config) {
    return _getZoneForHR(hr, config);
  }

  /// Determine pace zone from pace value (seconds per km)
  int getZoneForPace(double paceSecondsPerKm, UserZoneConfig config) {
    return _getZoneForPace(paceSecondsPerKm, config);
  }

  /// Determine power zone from watts.
  int getZoneForPower(
    double powerWatts,
    UserZoneConfig config, {
    required bool isCycling,
  }) {
    final zones = _getPowerZones(config, isCycling);
    if (zones.isEmpty) return 1;
    return _getZoneForPower(powerWatts, zones);
  }

  /// Calculate speed zone distribution from per-second speed data (cycling)
  List<ZoneDistribution> calculateSpeedZoneDistribution(
    List<double> speedBySecond,
    UserZoneConfig config,
  ) {
    if (speedBySecond.isEmpty) return [];

    final totals = <int, Duration>{};
    for (int i = 1; i <= 5; i++) {
      totals[i] = Duration.zero;
    }

    for (final speed in speedBySecond) {
      // Zero means standing still (a pause or a stop light), not an easy zone.
      if (speed <= 0) continue;
      int zone;
      if (speed >= 35) {
        zone = 5;
      } else if (speed >= 28) {
        zone = 4;
      } else if (speed >= 22) {
        zone = 3;
      } else if (speed >= 15) {
        zone = 2;
      } else {
        zone = 1;
      }
      totals[zone] = totals[zone]! + const Duration(seconds: 1);
    }

    final totalSeconds = speedBySecond.where((s) => s > 0).length;
    if (totalSeconds == 0) return [];

    return _buildSpeedZoneDistributions(totals, totalSeconds);
  }

  int _getZoneForHR(int hr, UserZoneConfig config) {
    if (config.hrZones.isEmpty) return 1;
    for (final zone in config.hrZones) {
      if (hr >= zone.minBpm && hr < zone.maxBpm) {
        return zone.zone;
      }
    }
    // Default to nearest zone if outside ranges
    if (hr < config.hrZones.first.minBpm) return 1;
    return 5;
  }

  int _getZoneForPace(double paceSecondsPerKm, UserZoneConfig config) {
    if (config.paceZones.isEmpty) return 1;
    // Pace zones: lower pace number = faster = higher zone
    // Z1: slowest, Z5: fastest
    for (final zone in config.paceZones) {
      // minPace is slower (higher number), maxPace is faster (lower number)
      if (paceSecondsPerKm <= zone.minPace && paceSecondsPerKm > zone.maxPace) {
        return zone.zone;
      }
    }
    // Default
    if (paceSecondsPerKm > config.paceZones.first.minPace) return 1;
    return 5;
  }

  List<ZoneDistribution> _buildZoneDistributions(
    Map<int, Duration> totals,
    int totalSeconds,
    List zones,
    bool isHR,
  ) {
    final result = <ZoneDistribution>[];
    final sortedZones = List.from(zones)
      ..sort((a, b) => a.zone.compareTo(b.zone));

    for (final zone in sortedZones) {
      final duration = totals[zone.zone]!;
      if (duration.inSeconds == 0) continue;

      final percentage = (duration.inSeconds / totalSeconds) * 100;
      String rangeLabel;
      if (isHR) {
        rangeLabel = '${zone.minBpm}-${zone.maxBpm} bpm';
      } else {
        rangeLabel =
            '${_formatPace(zone.minPace)}-${_formatPace(zone.maxPace)} /km';
      }

      result.add(
        ZoneDistribution(
          zone: zone.zone,
          name: zone.name,
          duration: duration,
          percentage: percentage,
          color: zone.color,
          rangeLabel: rangeLabel,
        ),
      );
    }

    return result;
  }

  List<ZoneDistribution> _buildSpeedZoneDistributions(
    Map<int, Duration> totals,
    int totalSeconds,
  ) {
    const zoneNames = [
      'Recovery',
      'Endurance',
      'Tempo',
      'Threshold',
      'VO2 Max',
    ];
    const zoneRanges = ['0-15', '15-22', '22-28', '28-35', '35+'];
    const zoneColors = [
      Color(0xFF2196F3),
      Color(0xFF4CAF50),
      Color(0xFFFF9800),
      Color(0xFFF44336),
      Color(0xFF9C27B0),
    ];

    final result = <ZoneDistribution>[];
    for (int i = 1; i <= 5; i++) {
      final duration = totals[i]!;
      if (duration.inSeconds == 0) continue;

      final percentage = (duration.inSeconds / totalSeconds) * 100;
      result.add(
        ZoneDistribution(
          zone: i,
          name: zoneNames[i - 1],
          duration: duration,
          percentage: percentage,
          color: zoneColors[i - 1],
          rangeLabel: '${zoneRanges[i - 1]} km/h',
        ),
      );
    }

    return result;
  }

  List<PowerZone> _getPowerZones(UserZoneConfig config, bool isCycling) {
    final zones = isCycling
        ? config.cyclingPowerZones
        : config.runningPowerZones;
    if (zones.isNotEmpty) return zones;

    final defaults = UserZoneConfig.withDefaults();
    return isCycling ? defaults.cyclingPowerZones : defaults.runningPowerZones;
  }

  int _getZoneForPower(double powerWatts, List<PowerZone> zones) {
    if (zones.isEmpty) return 1;
    for (final zone in zones) {
      if (powerWatts >= zone.minWatts && powerWatts < zone.maxWatts) {
        return zone.zone;
      }
    }

    if (powerWatts < zones.first.minWatts) return zones.first.zone;
    return zones.last.zone;
  }

  List<ZoneDistribution> _buildPowerZoneDistributions(
    Map<int, Duration> totals,
    int totalSeconds,
    List<PowerZone> zones,
  ) {
    final result = <ZoneDistribution>[];
    final sortedZones = List.from(zones)
      ..sort((a, b) => a.zone.compareTo(b.zone));

    for (final zone in sortedZones) {
      final duration = totals[zone.zone] ?? Duration.zero;
      if (duration.inSeconds == 0) continue;

      final percentage = (duration.inSeconds / totalSeconds) * 100;
      result.add(
        ZoneDistribution(
          zone: zone.zone,
          name: zone.name,
          duration: duration,
          percentage: percentage,
          color: zone.color,
          rangeLabel: zone.powerRange,
        ),
      );
    }

    return result;
  }

  String _formatPace(double secondsPerKm) {
    return RunCyraFormatters.formatPaceSeconds(
      secondsPerKm,
      fallback: '0:00',
      respectUnitPreference: false,
    );
  }
}
