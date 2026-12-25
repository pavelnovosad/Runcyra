import 'package:flutter/material.dart';
import '../services/preferences/unit_preferences_service.dart';
import '../utils/formatters.dart';

/// User's custom zone configuration
class UserZoneConfig {
  final int maxHeartRate;
  final int restingHeartRate;
  final PaceZoneConfig paceZoneConfig;
  final List<HRZone> hrZones;
  final List<PaceZone> paceZones;
  final List<PowerZone> runningPowerZones;
  final List<PowerZone> cyclingPowerZones;
  final bool autoCalibrate;

  const UserZoneConfig({
    this.maxHeartRate = 190,
    this.restingHeartRate = 60,
    PaceZoneConfig? paceZoneConfig,
    List<HRZone>? hrZones,
    List<PaceZone>? paceZones,
    List<PowerZone>? runningPowerZones,
    List<PowerZone>? cyclingPowerZones,
    this.autoCalibrate = false,
  }) : paceZoneConfig = paceZoneConfig ?? const PaceZoneConfig(),
       hrZones = hrZones ?? const [],
       paceZones = paceZones ?? const [],
       runningPowerZones = runningPowerZones ?? const [],
       cyclingPowerZones = cyclingPowerZones ?? const [];

  /// Default HR zones based on max HR
  factory UserZoneConfig.withDefaults({int maxHR = 190}) {
    return UserZoneConfig(
      maxHeartRate: maxHR,
      paceZoneConfig: PaceZoneConfig.fromUnitPreference(),
      autoCalibrate: false,
      hrZones: [
        HRZone(1, 'Recovery', 95, 114, const Color(0xFF2196F3)),
        HRZone(2, 'Endurance', 114, 133, const Color(0xFF4CAF50)),
        HRZone(3, 'Tempo', 133, 152, const Color(0xFFFF9800)),
        HRZone(4, 'Threshold', 152, 171, const Color(0xFFF44336)),
        HRZone(5, 'VO2 Max', 171, 190, const Color(0xFF9C27B0)),
      ],
      paceZones: [
        PaceZone(1, 'Recovery', 360, 300, const Color(0xFF2196F3)), // > 6:00/km
        PaceZone(2, 'Easy', 300, 240, const Color(0xFF4CAF50)), // 5:00-6:00/km
        PaceZone(3, 'Tempo', 240, 210, const Color(0xFFFF9800)), // 3:30-4:00/km
        PaceZone(
          4,
          'Threshold',
          210,
          180,
          const Color(0xFFF44336),
        ), // 3:00-3:30/km
        PaceZone(5, 'VO2 Max', 180, 120, const Color(0xFF9C27B0)), // < 3:00/km
      ],
      runningPowerZones: [
        PowerZone(1, 'Active Recovery', 0, 200, const Color(0xFF2196F3)),
        PowerZone(2, 'Aerobic', 200, 250, const Color(0xFF4CAF50)),
        PowerZone(3, 'Tempo', 250, 300, const Color(0xFFFF9800)),
        PowerZone(4, 'Threshold', 300, 350, const Color(0xFFF44336)),
        PowerZone(5, 'Anaerobic', 350, 500, const Color(0xFF9C27B0)),
      ],
      cyclingPowerZones: [
        PowerZone(1, 'Active Recovery', 0, 150, const Color(0xFF2196F3)),
        PowerZone(2, 'Endurance', 150, 200, const Color(0xFF4CAF50)),
        PowerZone(3, 'Tempo', 200, 250, const Color(0xFFFF9800)),
        PowerZone(4, 'Threshold', 250, 300, const Color(0xFFF44336)),
        PowerZone(5, 'VO2 Max', 300, 450, const Color(0xFF9C27B0)),
      ],
    );
  }

  Map<String, dynamic> toJson() => {
    'maxHeartRate': maxHeartRate,
    'restingHeartRate': restingHeartRate,
    'paceZoneConfig': paceZoneConfig.toJson(),
    'hrZones': hrZones.map((z) => z.toJson()).toList(),
    'paceZones': paceZones.map((z) => z.toJson()).toList(),
    'runningPowerZones': runningPowerZones.map((z) => z.toJson()).toList(),
    'cyclingPowerZones': cyclingPowerZones.map((z) => z.toJson()).toList(),
    'autoCalibrate': autoCalibrate,
  };

  factory UserZoneConfig.fromJson(Map<String, dynamic> json) => UserZoneConfig(
    maxHeartRate: json['maxHeartRate'] as int? ?? 190,
    restingHeartRate: json['restingHeartRate'] as int? ?? 60,
    paceZoneConfig: json['paceZoneConfig'] != null
        ? PaceZoneConfig.fromJson(
            json['paceZoneConfig'] as Map<String, dynamic>,
          )
        : null,
    hrZones: _parseHrZones(json['hrZones']),
    paceZones: _parsePaceZones(json['paceZones']),
    runningPowerZones: _parsePowerZones(json['runningPowerZones']),
    cyclingPowerZones: _parsePowerZones(json['cyclingPowerZones']),
    autoCalibrate: json['autoCalibrate'] as bool? ?? false,
  );

  UserZoneConfig copyWith({
    int? maxHeartRate,
    int? restingHeartRate,
    PaceZoneConfig? paceZoneConfig,
    List<HRZone>? hrZones,
    List<PaceZone>? paceZones,
    List<PowerZone>? runningPowerZones,
    List<PowerZone>? cyclingPowerZones,
    bool? autoCalibrate,
  }) {
    return UserZoneConfig(
      maxHeartRate: maxHeartRate ?? this.maxHeartRate,
      restingHeartRate: restingHeartRate ?? this.restingHeartRate,
      paceZoneConfig: paceZoneConfig ?? this.paceZoneConfig,
      hrZones: hrZones ?? this.hrZones,
      paceZones: paceZones ?? this.paceZones,
      runningPowerZones: runningPowerZones ?? this.runningPowerZones,
      cyclingPowerZones: cyclingPowerZones ?? this.cyclingPowerZones,
      autoCalibrate: autoCalibrate ?? this.autoCalibrate,
    );
  }

  static List<PowerZone> calculateCyclingPowerZones(int ftp) {
    return [
      PowerZone(
        1,
        'Active Recovery',
        0,
        (ftp * 0.55).round(),
        const Color(0xFF2196F3),
      ),
      PowerZone(
        2,
        'Endurance',
        (ftp * 0.56).round(),
        (ftp * 0.75).round(),
        const Color(0xFF4CAF50),
      ),
      PowerZone(
        3,
        'Tempo',
        (ftp * 0.76).round(),
        (ftp * 0.90).round(),
        const Color(0xFFFF9800),
      ),
      PowerZone(
        4,
        'Threshold',
        (ftp * 0.91).round(),
        (ftp * 1.05).round(),
        const Color(0xFFF44336),
      ),
      PowerZone(
        5,
        'VO2 Max+',
        (ftp * 1.06).round(),
        (ftp * 1.50).round(),
        const Color(0xFF9C27B0),
      ),
    ];
  }

  static List<PowerZone> calculateRunningPowerZones(int cp) {
    return [
      PowerZone(1, 'Recovery', 0, (cp * 0.80).round(), const Color(0xFF2196F3)),
      PowerZone(
        2,
        'Aerobic',
        (cp * 0.81).round(),
        (cp * 0.90).round(),
        const Color(0xFF4CAF50),
      ),
      PowerZone(
        3,
        'Threshold (Easy)',
        (cp * 0.91).round(),
        (cp * 1.00).round(),
        const Color(0xFFFF9800),
      ),
      PowerZone(
        4,
        'Threshold (Hard)',
        (cp * 1.01).round(),
        (cp * 1.10).round(),
        const Color(0xFFF44336),
      ),
      PowerZone(
        5,
        'Interval / Power',
        (cp * 1.11).round(),
        (cp * 1.30).round(),
        const Color(0xFF9C27B0),
      ),
    ];
  }
}

List<HRZone> _parseHrZones(dynamic value) {
  if (value is! List) return const <HRZone>[];
  return value
      .whereType<Map>()
      .map((z) => HRZone.fromJson(Map<String, dynamic>.from(z)))
      .toList();
}

List<PaceZone> _parsePaceZones(dynamic value) {
  if (value is! List) return const <PaceZone>[];
  return value
      .whereType<Map>()
      .map((z) => PaceZone.fromJson(Map<String, dynamic>.from(z)))
      .toList();
}

List<PowerZone> _parsePowerZones(dynamic value) {
  if (value is! List) return const <PowerZone>[];
  return value
      .whereType<Map>()
      .map((z) => PowerZone.fromJson(Map<String, dynamic>.from(z)))
      .toList();
}

class HRZone {
  final int zone;
  final String name;
  final int minBpm; // absolute BPM values
  final int maxBpm;
  final Color color;

  const HRZone(this.zone, this.name, this.minBpm, this.maxBpm, this.color);

  String get hrRange => '$minBpm-$maxBpm bpm';

  Map<String, dynamic> toJson() => {
    'zone': zone,
    'name': name,
    'minBpm': minBpm,
    'maxBpm': maxBpm,
    'color': color.toARGB32(),
  };

  factory HRZone.fromJson(Map<String, dynamic> json) => HRZone(
    json['zone'] as int,
    json['name'] as String,
    json['minBpm'] as int,
    json['maxBpm'] as int,
    Color(json['color'] as int),
  );

  HRZone copyWith({
    int? zone,
    String? name,
    int? minBpm,
    int? maxBpm,
    Color? color,
  }) {
    return HRZone(
      zone ?? this.zone,
      name ?? this.name,
      minBpm ?? this.minBpm,
      maxBpm ?? this.maxBpm,
      color ?? this.color,
    );
  }
}

class PaceZone {
  final int zone;
  final String name;
  final double minPace; // seconds per km (higher = slower)
  final double maxPace; // seconds per km
  final Color color;

  const PaceZone(this.zone, this.name, this.minPace, this.maxPace, this.color);

  String get paceRange {
    return '${_formatPace(minPace)}-${_formatPace(maxPace)}';
  }

  String _formatPace(double secondsPerKm) {
    return RunCyraFormatters.formatPaceSeconds(
      secondsPerKm,
      fallback: '0:00',
      respectUnitPreference: true,
    );
  }

  Map<String, dynamic> toJson() => {
    'zone': zone,
    'name': name,
    'minPace': minPace,
    'maxPace': maxPace,
    'color': color.toARGB32(),
  };

  factory PaceZone.fromJson(Map<String, dynamic> json) => PaceZone(
    json['zone'] as int,
    json['name'] as String,
    (json['minPace'] as num).toDouble(),
    (json['maxPace'] as num).toDouble(),
    Color(json['color'] as int),
  );

  PaceZone copyWith({
    int? zone,
    String? name,
    double? minPace,
    double? maxPace,
    Color? color,
  }) {
    return PaceZone(
      zone ?? this.zone,
      name ?? this.name,
      minPace ?? this.minPace,
      maxPace ?? this.maxPace,
      color ?? this.color,
    );
  }
}

class PaceZoneConfig {
  final double unit; // 1.0 for km, 1.60934 for miles

  const PaceZoneConfig({this.unit = 1.0});

  factory PaceZoneConfig.fromUnitPreference() => PaceZoneConfig(
    unit: UnitPreferencesService.instance.isImperial ? 1.60934 : 1.0,
  );

  Map<String, dynamic> toJson() => {'unit': unit};

  factory PaceZoneConfig.fromJson(Map<String, dynamic> json) =>
      PaceZoneConfig(unit: (json['unit'] as num?)?.toDouble() ?? 1.0);
}

class PowerZone {
  final int zone;
  final String name;
  final int minWatts;
  final int maxWatts;
  final Color color;

  const PowerZone(
    this.zone,
    this.name,
    this.minWatts,
    this.maxWatts,
    this.color,
  );

  String get powerRange => '$minWatts-$maxWatts W';

  Map<String, dynamic> toJson() => {
    'zone': zone,
    'name': name,
    'minWatts': minWatts,
    'maxWatts': maxWatts,
    'color': color.toARGB32(),
  };

  factory PowerZone.fromJson(Map<String, dynamic> json) => PowerZone(
    json['zone'] as int,
    json['name'] as String,
    json['minWatts'] as int,
    json['maxWatts'] as int,
    Color(json['color'] as int),
  );

  PowerZone copyWith({
    int? zone,
    String? name,
    int? minWatts,
    int? maxWatts,
    Color? color,
  }) {
    return PowerZone(
      zone ?? this.zone,
      name ?? this.name,
      minWatts ?? this.minWatts,
      maxWatts ?? this.maxWatts,
      color ?? this.color,
    );
  }
}

extension ColorExtension on Color {
  int toARGB32() {
    return (a.toInt() << 24) | (r.toInt() << 16) | (g.toInt() << 8) | b.toInt();
  }
}
