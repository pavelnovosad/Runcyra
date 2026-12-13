import 'dart:math' as math;
import 'package:flutter/material.dart';

/// The 3 physiological capacities monitored by the Half-Life Regression (HLR) Engine.
enum AthleticCapacityType {
  speed,
  lactate,
  aerobicBase;

  String get czechTitle {
    switch (this) {
      case AthleticCapacityType.speed:
        return 'Rychlost & neuromuskulární paměť';
      case AthleticCapacityType.lactate:
        return 'Laktátový nárazník / Práh';
      case AthleticCapacityType.aerobicBase:
        return 'Aerobní základna & VO2max';
    }
  }

  String get shortName {
    switch (this) {
      case AthleticCapacityType.speed:
        return 'Rychlostní paměť';
      case AthleticCapacityType.lactate:
        return 'Laktátový nárazník';
      case AthleticCapacityType.aerobicBase:
        return 'Aerobní základna';
    }
  }

  /// Physiological half-life in days (h) based on sports science literature.
  int get halfLifeDays {
    switch (this) {
      case AthleticCapacityType.speed:
        return 4; // Fast-twitch motor unit recruitment & elasticity fades fastest
      case AthleticCapacityType.lactate:
        return 8; // Acidosis buffering enzymes (MCT1/MCT4 transporters)
      case AthleticCapacityType.aerobicBase:
        return 14; // Capillarization and mitochondrial density decay slowest
    }
  }

  Color get color {
    switch (this) {
      case AthleticCapacityType.speed:
        return const Color(0xFFFF9500); // Apple vivid orange / speed
      case AthleticCapacityType.lactate:
        return const Color(0xFFFF2D55); // Apple crimson / high intensity
      case AthleticCapacityType.aerobicBase:
        return const Color(0xFF30D158); // Apple emerald / aerobic endurance
    }
  }

  IconData get icon {
    switch (this) {
      case AthleticCapacityType.speed:
        return Icons.bolt_rounded;
      case AthleticCapacityType.lactate:
        return Icons.speed_rounded;
      case AthleticCapacityType.aerobicBase:
        return Icons.favorite_rounded;
    }
  }

  String defaultRecommendation() {
    switch (this) {
      case AthleticCapacityType.speed:
        return 'Doporučeno zítra: 4× 60m rovinky nebo 6× 100m stupňovaně';
      case AthleticCapacityType.lactate:
        return 'Doporučeno: 3× 2km v tempu 10k nebo 20min souvislý tempový běh';
      case AthleticCapacityType.aerobicBase:
        return 'Doporučeno: 75min lehký vytrvalostní běh v Zóně 2';
    }
  }

  String absentStimulusUnitName() {
    switch (this) {
      case AthleticCapacityType.speed:
        return 'bez sprintů';
      case AthleticCapacityType.lactate:
        return 'bez tempa';
      case AthleticCapacityType.aerobicBase:
        return 'bez dlouhého běhu';
    }
  }
}

/// Status of an individual physiological capacity computed by HLR ($p = 2^{-\Delta t / h}$).
class CapacityStatus {
  final AthleticCapacityType type;

  /// Current retention percentage (0.0 to 1.0, e.g. 0.68 for 68%).
  final double retention;

  /// Days elapsed since the last relevant stimulus workout.
  final int daysSinceLastStimulus;

  /// The timestamp of the last qualifying workout session.
  final DateTime? lastStimulusDate;

  /// Specific personalized recommendation text.
  final String recommendation;

  const CapacityStatus({
    required this.type,
    required this.retention,
    required this.daysSinceLastStimulus,
    this.lastStimulusDate,
    required this.recommendation,
  });

  /// Factory calculating retention based on scientific Half-Life equation:
  /// p = 2 ^ (-delta_t / h)
  factory CapacityStatus.calculate({
    required AthleticCapacityType type,
    required int daysSinceLastStimulus,
    DateTime? lastStimulusDate,
    String? customRecommendation,
  }) {
    final h = type.halfLifeDays;
    final exponent = -daysSinceLastStimulus / h;
    final retention = math.pow(2.0, exponent).toDouble().clamp(0.05, 1.0);

    return CapacityStatus(
      type: type,
      retention: retention,
      daysSinceLastStimulus: daysSinceLastStimulus,
      lastStimulusDate: lastStimulusDate,
      recommendation: customRecommendation ?? type.defaultRecommendation(),
    );
  }

  /// True if capacity has decayed below the 75% critical intervention threshold.
  bool get isDecayed => retention < 0.75;

  /// Percentage integer (0 to 100).
  int get percentageInt => (retention * 100).round();

  /// Formatted Czech summary (e.g. "68 % (5 dní bez sprintů)").
  String get formattedStatusSnippet =>
      '$percentageInt % ($daysSinceLastStimulus dní ${type.absentStimulusUnitName()})';

  Map<String, dynamic> toJson() => {
    'type': type.index,
    'retention': retention,
    'daysSinceLastStimulus': daysSinceLastStimulus,
    'lastStimulusDate': lastStimulusDate?.toIso8601String(),
    'recommendation': recommendation,
  };

  factory CapacityStatus.fromJson(Map<String, dynamic> json) {
    return CapacityStatus(
      type:
          AthleticCapacityType.values[(json['type'] as int? ?? 0).clamp(
            0,
            AthleticCapacityType.values.length - 1,
          )],
      retention: (json['retention'] as num?)?.toDouble() ?? 1.0,
      daysSinceLastStimulus: json['daysSinceLastStimulus'] as int? ?? 0,
      lastStimulusDate: json['lastStimulusDate'] != null
          ? DateTime.tryParse(json['lastStimulusDate'] as String)
          : null,
      recommendation: json['recommendation'] as String? ?? '',
    );
  }
}

/// Overall physiological decay state of the runner.
class AthleticDecayState {
  final CapacityStatus speed;
  final CapacityStatus lactate;
  final CapacityStatus aerobicBase;
  final DateTime evaluatedAt;

  const AthleticDecayState({
    required this.speed,
    required this.lactate,
    required this.aerobicBase,
    required this.evaluatedAt,
  });

  factory AthleticDecayState.optimal() {
    return AthleticDecayState(
      speed: CapacityStatus.calculate(
        type: AthleticCapacityType.speed,
        daysSinceLastStimulus: 0,
      ),
      lactate: CapacityStatus.calculate(
        type: AthleticCapacityType.lactate,
        daysSinceLastStimulus: 0,
      ),
      aerobicBase: CapacityStatus.calculate(
        type: AthleticCapacityType.aerobicBase,
        daysSinceLastStimulus: 0,
      ),
      evaluatedAt: DateTime.now(),
    );
  }

  /// List of all three capacities.
  List<CapacityStatus> get allCapacities => [speed, lactate, aerobicBase];

  /// List of capacities that have decayed below 75%.
  List<CapacityStatus> get decayedCapacities =>
      allCapacities.where((c) => c.isDecayed).toList();

  /// True if at least one physiological capacity is below 75%.
  bool get hasAnyDecay => decayedCapacities.isNotEmpty;

  /// The capacity in the most critical need of stimulation (lowest retention %).
  CapacityStatus? get mostUrgentCapacity {
    if (allCapacities.isEmpty) return null;
    CapacityStatus lowest = speed;
    for (final c in allCapacities) {
      if (c.retention < lowest.retention) {
        lowest = c;
      }
    }
    return lowest;
  }

  /// Overall composite fitness retention score (weighted average).
  double get overallRetentionScore =>
      (speed.retention * 0.3) +
      (lactate.retention * 0.35) +
      (aerobicBase.retention * 0.35);

  int get overallRetentionPercentage => (overallRetentionScore * 100).round();

  Map<String, dynamic> toJson() => {
    'speed': speed.toJson(),
    'lactate': lactate.toJson(),
    'aerobicBase': aerobicBase.toJson(),
    'evaluatedAt': evaluatedAt.toIso8601String(),
  };

  factory AthleticDecayState.fromJson(Map<String, dynamic> json) {
    return AthleticDecayState(
      speed: CapacityStatus.fromJson(json['speed'] as Map<String, dynamic>),
      lactate: CapacityStatus.fromJson(json['lactate'] as Map<String, dynamic>),
      aerobicBase: CapacityStatus.fromJson(
        json['aerobicBase'] as Map<String, dynamic>,
      ),
      evaluatedAt: json['evaluatedAt'] != null
          ? DateTime.parse(json['evaluatedAt'] as String)
          : DateTime.now(),
    );
  }
}
