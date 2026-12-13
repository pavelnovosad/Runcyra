import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/training_session.dart';
import '../models/user_profile.dart';

enum BenchmarkMetricType { time, distance, points, power }

enum AthleteAgeGroup { u18, u20, senior, masters35, masters45, masters55 }

class PerformanceLevelBand {
  final String name;
  final String shortName;
  final double threshold;
  final Color color;

  const PerformanceLevelBand({
    required this.name,
    required this.shortName,
    required this.threshold,
    required this.color,
  });
}

class DisciplineBenchmark {
  final String discipline;
  final String sport;
  final String category;
  final BenchmarkMetricType metricType;
  final bool higherIsBetter;
  final double noviceMark;
  final double eliteMark;
  final List<String> focusTags;
  final String summary;
  final AthleteAgeGroup ageGroup;
  final AthleteGender gender;

  const DisciplineBenchmark({
    required this.discipline,
    required this.sport,
    required this.category,
    required this.metricType,
    required this.higherIsBetter,
    required this.noviceMark,
    required this.eliteMark,
    required this.focusTags,
    required this.summary,
    required this.ageGroup,
    required this.gender,
  });

  String get benchmarkLabel =>
      '${gender.label} • ${PersonalBestLevelSystem.ageGroupLabel(ageGroup)}';
}

class PerformanceTrendPoint {
  final RecordEntry entry;
  final double value;
  final double normalizedProgress;
  final int levelIndex;

  const PerformanceTrendPoint({
    required this.entry,
    required this.value,
    required this.normalizedProgress,
    required this.levelIndex,
  });
}

class TrainingPrescription {
  final String title;
  final String objective;
  final String primarySession;
  final String supportSession;
  final String recoveryCue;

  const TrainingPrescription({
    required this.title,
    required this.objective,
    required this.primarySession,
    required this.supportSession,
    required this.recoveryCue,
  });
}

class DisciplineMission {
  final String title;
  final String subtitle;

  const DisciplineMission({required this.title, required this.subtitle});
}

class HubMission {
  final String title;
  final String subtitle;
  final String discipline;

  const HubMission({
    required this.title,
    required this.subtitle,
    required this.discipline,
  });
}

class HubSummary {
  final double averageLevel;
  final int averageScore;
  final DisciplineProgressSnapshot? strongest;
  final DisciplineProgressSnapshot? closestUpgrade;
  final DisciplineProgressSnapshot? neglected;
  final DisciplineProgressSnapshot? developmentPlay;
  final List<HubMission> missions;

  const HubSummary({
    required this.averageLevel,
    required this.averageScore,
    required this.strongest,
    required this.closestUpgrade,
    required this.neglected,
    required this.developmentPlay,
    required this.missions,
  });
}

class DisciplineProgressSnapshot {
  final UserProfile profile;
  final DisciplineRecord record;
  final DisciplineBenchmark benchmark;
  final RecordEntry? currentEntry;
  final RecordEntry? previousEntry;
  final double? currentValue;
  final double normalizedProgress;
  final int currentLevelIndex;
  final int? nextLevelIndex;
  final double progressWithinLevel;
  final double? nextTargetValue;
  final double? improvementNeeded;
  final int performanceScore;
  final double betterThanPercent;
  final int? predictedDaysToNext;
  final DateTime? predictedUpgradeDate;
  final List<PerformanceTrendPoint> progression;
  final TrainingPrescription trainingPrescription;
  final DisciplineMission mission;
  final DateTime? lastBreakthroughDate;

  const DisciplineProgressSnapshot({
    required this.profile,
    required this.record,
    required this.benchmark,
    required this.currentEntry,
    required this.previousEntry,
    required this.currentValue,
    required this.normalizedProgress,
    required this.currentLevelIndex,
    required this.nextLevelIndex,
    required this.progressWithinLevel,
    required this.nextTargetValue,
    required this.improvementNeeded,
    required this.performanceScore,
    required this.betterThanPercent,
    required this.predictedDaysToNext,
    required this.predictedUpgradeDate,
    required this.progression,
    required this.trainingPrescription,
    required this.mission,
    required this.lastBreakthroughDate,
  });

  PerformanceLevelBand get currentBand =>
      PersonalBestLevelSystem.levels[currentLevelIndex];

  PerformanceLevelBand? get nextBand => nextLevelIndex == null
      ? null
      : PersonalBestLevelSystem.levels[nextLevelIndex!];

  String get formattedCurrentMark => currentValue == null
      ? currentEntry?.performance ?? '--'
      : PersonalBestLevelSystem.formatValue(benchmark, currentValue!);

  String? get formattedNextTarget => nextTargetValue == null
      ? null
      : PersonalBestLevelSystem.formatValue(benchmark, nextTargetValue!);

  String? get improvementLabel {
    final value = improvementNeeded;
    if (value == null || value <= 0) return null;
    return PersonalBestLevelSystem.formatImprovement(benchmark, value);
  }

  String? get previousDeltaLabel {
    if (currentValue == null || previousEntry == null) return null;
    final previousValue = PersonalBestLevelSystem.parsePerformance(
      benchmark,
      previousEntry!.performance,
    );
    if (previousValue == null) return null;

    final delta = benchmark.higherIsBetter
        ? currentValue! - previousValue
        : previousValue - currentValue!;
    if (delta <= 0) return null;
    return PersonalBestLevelSystem.formatImprovement(benchmark, delta);
  }

  String get nextStepNarrative {
    if (nextBand == null) {
      return 'This event already sits in the top visible band of the ladder.';
    }
    final gap = improvementLabel == null ? '' : ' ${improvementLabel!}';
    return 'Next chase: ${nextBand!.name} at ${formattedNextTarget ?? '--'}.$gap';
  }

  String get scoreLabel => '$performanceScore pts';

  String get percentileLabel =>
      'Better than ${betterThanPercent.toStringAsFixed(0)}%';

  String? get predictionLabel {
    if (predictedDaysToNext == null || predictedUpgradeDate == null) {
      return null;
    }
    return '~$predictedDaysToNext days · ${predictedUpgradeDate!.day}.${predictedUpgradeDate!.month}.${predictedUpgradeDate!.year}';
  }
}

class PersonalBestLevelSystem {
  static const List<String> _disciplineDisplayOrder = <String>[
    '60m',
    '100m',
    '150m',
    '200m',
    '300m',
    '400m',
    '800m',
    '1000m',
    '1500m',
    'Mile',
    '3000m',
    '5000m',
    '10000m',
    '2000m SC',
    '3000m SC',
    '5km Walk',
    '10km Walk',
    '20km Walk',
    '50km Walk',
    'Half Marathon',
    'Marathon',
    '60m Hurdles',
    '100m Hurdles',
    '110m Hurdles',
    '400m Hurdles',
    '4x100m',
    '4x200m',
    '4x400m',
    '4x800m',
    'Distance Medley',
    'Long Jump',
    'Triple Jump',
    'High Jump',
    'Pole Vault',
    'Shot Put',
    'Discus Throw',
    'Hammer Throw',
    'Javelin Throw',
    'Pentathlon',
    'Heptathlon',
    'Decathlon',
    'Bike Power 5s',
    'Bike Power 15s',
    'Bike Power 30s',
    'Bike Power 1m',
    'Bike Power 2m',
    'Bike Power 3m',
    'Bike Power 5m',
    'Bike Power 8m',
    'Bike Power 10m',
    'Bike Power 15m',
    'Bike Power 20m',
    'Bike Power 30m',
    'Bike Power 45m',
    'Bike Power 1h',
    'Bike Power 2h',
  ];

  static const List<PerformanceLevelBand> levels = [
    PerformanceLevelBand(
      name: 'Debut',
      shortName: 'D1',
      threshold: 0.00,
      color: Color(0xFF8F9BB3),
    ),
    PerformanceLevelBand(
      name: 'Foundation',
      shortName: 'F2',
      threshold: 0.10,
      color: Color(0xFF60A5FA),
    ),
    PerformanceLevelBand(
      name: 'Club',
      shortName: 'C3',
      threshold: 0.22,
      color: Color(0xFF22C55E),
    ),
    PerformanceLevelBand(
      name: 'Regional',
      shortName: 'R4',
      threshold: 0.36,
      color: Color(0xFFF59E0B),
    ),
    PerformanceLevelBand(
      name: 'National',
      shortName: 'N5',
      threshold: 0.52,
      color: Color(0xFFFB7185),
    ),
    PerformanceLevelBand(
      name: 'Elite',
      shortName: 'E6',
      threshold: 0.68,
      color: Color(0xFFEF4444),
    ),
    PerformanceLevelBand(
      name: 'International',
      shortName: 'I7',
      threshold: 0.84,
      color: Color(0xFFA855F7),
    ),
    PerformanceLevelBand(
      name: 'World Class',
      shortName: 'W8',
      threshold: 0.96,
      color: Color(0xFFF8FAFC),
    ),
  ];

  static final Map<String, _BenchmarkSeed> _seeds = <String, _BenchmarkSeed>{
    '60m': _time(
      '60m',
      'Sprint',
      10.00,
      6.45,
      ['Start', 'Projection', 'Max velocity'],
      'Explosive acceleration discipline built around reaction, posture and raw speed.',
    ),
    '100m': _time(
      '100m',
      'Sprint',
      17.00,
      9.85,
      ['Drive phase', 'Top speed', 'Relaxation'],
      'Pure sprint ladder tuned around start quality, stiffness and maximal velocity.',
    ),
    '150m': _time(
      '150m',
      'Sprint',
      26.00,
      15.00,
      ['Transition', 'Velocity hold', 'Rhythm'],
      'Extended sprint test where transition efficiency and speed endurance matter more than reaction alone.',
    ),
    '200m': _time(
      '200m',
      'Sprint',
      34.00,
      19.60,
      ['Curve running', 'Elasticity', 'Speed endurance'],
      'Balances curve mechanics, rhythm and the ability to hold velocity through the straight.',
    ),
    '300m': _time(
      '300m',
      'Sprint',
      53.00,
      31.00,
      ['Lactate tolerance', 'Posture', 'Distribution'],
      'Bridges pure sprinting and one-lap strength with a sharp penalty for pacing mistakes.',
    ),
    '400m': _time(
      '400m',
      'Sprint',
      75.00,
      43.50,
      ['Pacing', 'Speed reserve', 'Relaxed form'],
      'One-lap sprint profiling rewards disciplined opening speed and resilience over the final stretch.',
    ),
    '800m': _time(
      '800m',
      'Middle Distance',
      190.00,
      105.00,
      ['Aerobic power', 'Speed reserve', 'Race rhythm'],
      'Hybrid event where tactical rhythm and aerobic power sit on top of genuine sprint ability.',
    ),
    '1000m': _time(
      '1000m',
      'Middle Distance',
      260.00,
      130.00,
      ['Cadence', 'Lactate control', 'Even splits'],
      'Middle-distance bridge event that exposes pacing errors and rewards late-race composure.',
    ),
    '1500m': _time(
      '1500m',
      'Middle Distance',
      450.00,
      212.00,
      ['Economy', 'Threshold', 'Kick timing'],
      'The classic metric for efficient speed endurance and calm, controlled race distribution.',
    ),
    'Mile': _time(
      'Mile',
      'Middle Distance',
      500.00,
      228.00,
      ['Flow', 'Strength', 'Closing speed'],
      'Close to the 1500m but slightly longer, with extra emphasis on strength and posture late.',
    ),
    '3000m': _time(
      '3000m',
      'Long Distance',
      720.00,
      442.00,
      ['Aerobic capacity', 'Rhythm', 'Efficiency'],
      'Fast endurance benchmark where threshold control and efficient mechanics dominate.',
    ),
    '5000m': _time(
      '5000m',
      'Long Distance',
      1500.00,
      770.00,
      ['Threshold', 'Durability', 'Pace discipline'],
      'Long aerobic benchmark built around sustainable pace, fueling habits and repeatable form.',
    ),
    '10000m': _time(
      '10000m',
      'Long Distance',
      3300.00,
      1590.00,
      ['Engine', 'Economy', 'Mental control'],
      'Rewards deep aerobic development and the discipline to stay efficient for a long time under fatigue.',
    ),
    '3000m SC': _time(
      '3000m SC',
      'Steeplechase',
      900.00,
      490.00,
      ['Barrier skill', 'Cadence', 'Strength'],
      'Steeple progression values hurdle efficiency and water jump skill almost as much as aerobic engine.',
    ),
    '2000m SC': _time(
      '2000m SC',
      'Steeplechase',
      600.00,
      320.00,
      ['Timing', 'Barrier rhythm', 'Efficiency'],
      'Shorter steeple profile that rewards fearless barrier timing and efficient hurdling under pressure.',
    ),
    'Half Marathon': _time(
      'Half Marathon',
      'Road',
      9000.00,
      3700.00,
      ['Fueling', 'Threshold', 'Durability'],
      'Road ladder tuned for sustainable threshold pace, fueling discipline and musculoskeletal durability.',
    ),
    'Marathon': _time(
      'Marathon',
      'Road',
      21000.00,
      7500.00,
      ['Fueling', 'Resilience', 'Economy'],
      'The deepest endurance benchmark in the system, heavily shaped by pacing and energy management.',
    ),
    '5km Walk': _time(
      '5km Walk',
      'Race Walk',
      2700.00,
      1080.00,
      ['Technique', 'Cadence', 'Contact discipline'],
      'Race walk ladder rewards legal mechanics, cadence stability and posture under fatigue.',
    ),
    '10km Walk': _time(
      '10km Walk',
      'Race Walk',
      5400.00,
      2280.00,
      ['Legality', 'Aerobic strength', 'Rhythm'],
      'Longer walking benchmark where rhythm discipline and legal mechanics are non-negotiable.',
    ),
    '20km Walk': _time(
      '20km Walk',
      'Race Walk',
      10800.00,
      4600.00,
      ['Posture', 'Technique', 'Efficiency'],
      'Major championship walk profile emphasizing economy and the ability to stay legal while tired.',
    ),
    '50km Walk': _time(
      '50km Walk',
      'Race Walk',
      25200.00,
      12900.00,
      ['Durability', 'Fueling', 'Technique'],
      'Ultra-endurance walking benchmark where efficiency and fueling execution become the deciding edges.',
    ),
    '60m Hurdles': _time(
      '60m Hurdles',
      'Hurdles',
      12.00,
      7.45,
      ['Lead leg', 'Rhythm', 'Reaction'],
      'Short hurdles progression is dominated by first-step aggression and crisp hurdle rhythm.',
    ),
    '100m Hurdles': _time(
      '100m Hurdles',
      'Hurdles',
      18.00,
      12.40,
      ['Cadence', 'Front-side mechanics', 'Relaxation'],
      'High-speed hurdling test where consistent rhythm is worth more than forcing every barrier.',
    ),
    '110m Hurdles': _time(
      '110m Hurdles',
      'Hurdles',
      19.00,
      13.00,
      ['Attack angle', 'Rhythm', 'Sprint carryover'],
      'Benchmarked as a precision speed event where hurdle efficiency must protect sprint velocity.',
    ),
    '400m Hurdles': _time(
      '400m Hurdles',
      'Hurdles',
      80.00,
      47.00,
      ['Stride pattern', 'Composure', 'Lactate control'],
      'Long hurdles progression favors athletes who can preserve rhythm when the race begins to bite.',
    ),
    '4x100m': _time(
      '4x100m',
      'Relay',
      60.00,
      38.00,
      ['Exchanges', 'Acceleration', 'Trust'],
      'Relay ladder values clean exchanges and collective rhythm more than four isolated fast legs.',
    ),
    '4x200m': _time(
      '4x200m',
      'Relay',
      120.00,
      80.00,
      ['Exchanges', 'Lane discipline', 'Speed endurance'],
      'Extended sprint relay that punishes poor baton work and over-aggressive opening legs.',
    ),
    '4x400m': _time(
      '4x400m',
      'Relay',
      280.00,
      178.00,
      ['Distribution', 'Baton flow', 'Team rhythm'],
      'One of the purest team endurance tests, with smooth handoffs carrying huge value.',
    ),
    '4x800m': _time(
      '4x800m',
      'Relay',
      720.00,
      420.00,
      ['Composition', 'Pacing', 'Tactical control'],
      'Middle-distance relay profile where balanced splits beat one heroic and three chaotic legs.',
    ),
    'Distance Medley': _time(
      'Distance Medley',
      'Relay',
      900.00,
      560.00,
      ['Leg balance', 'Transition', 'Strategy'],
      'Multi-rhythm relay that rewards line-up architecture and discipline-specific execution.',
    ),
    'Long Jump': _distance(
      'Long Jump',
      'Jumps',
      3.50,
      8.20,
      ['Run-up', 'Take-off', 'Flight control'],
      'Progression depends on converting runway speed into a stable, attackable take-off.',
    ),
    'Triple Jump': _distance(
      'Triple Jump',
      'Jumps',
      7.50,
      17.30,
      ['Elasticity', 'Rhythm', 'Ground contact'],
      'Triple jump ladder is tuned around rhythm and force transfer across hop, step and jump.',
    ),
    'High Jump': _distance(
      'High Jump',
      'Jumps',
      1.10,
      2.35,
      ['Approach curve', 'Penultimate step', 'Bar clearance'],
      'High jump growth comes from precision in approach geometry and a composed penultimate step.',
    ),
    'Pole Vault': _distance(
      'Pole Vault',
      'Jumps',
      1.80,
      6.10,
      ['Plant', 'Take-off', 'Inversion'],
      'Vault progression heavily rewards technical confidence and timing before raw courage alone.',
    ),
    'Shot Put': _distance(
      'Shot Put',
      'Throws',
      6.00,
      22.00,
      ['Power', 'Block', 'Release angle'],
      'Shot ladder reflects the blend of explosive strength, timing and a violent but precise block.',
    ),
    'Discus Throw': _distance(
      'Discus Throw',
      'Throws',
      18.00,
      72.00,
      ['Orbit', 'Separation', 'Release'],
      'Discus gains are driven by rotational timing, orbit control and a fast release position.',
    ),
    'Hammer Throw': _distance(
      'Hammer Throw',
      'Throws',
      20.00,
      82.00,
      ['Turns', 'Connection', 'Patience'],
      'Hammer progression rewards patience under rotation and clean connection through the turns.',
    ),
    'Javelin Throw': _distance(
      'Javelin Throw',
      'Throws',
      20.00,
      90.00,
      ['Impulse stride', 'Block', 'Whip'],
      'Javelin levels rise when approach rhythm, block quality and release speed synchronize.',
    ),
    'Decathlon': _points(
      'Decathlon',
      'Combined',
      2500.00,
      9000.00,
      ['Breadth', 'Recovery', 'Consistency'],
      'Combined-event scaling values all-around competence and the ability to avoid weak-event collapses.',
    ),
    'Heptathlon': _points(
      'Heptathlon',
      'Combined',
      1800.00,
      7200.00,
      ['Balance', 'Recovery', 'Execution'],
      'Designed for versatile athletes who can keep scoring pressure on every event across two demanding days.',
    ),
    'Pentathlon': _points(
      'Pentathlon',
      'Combined',
      1400.00,
      5000.00,
      ['Versatility', 'Rhythm', 'Composure'],
      'Shorter combined ladder where momentum shifts quickly and execution quality is magnified.',
    ),
    'Bike Power 5s': _power(
      'Bike Power 5s',
      'Power Sprint',
      500.0,
      1750.0,
      ['Neuromuscular snap', 'Torque', 'Peak sprint'],
      'Explosive cycling benchmark for all-out five-second power and immediate force production.',
    ),
    'Bike Power 15s': _power(
      'Bike Power 15s',
      'Power Sprint',
      380.0,
      1150.0,
      ['Launch', 'Acceleration', 'Sprint repeatability'],
      'Short sprint power test that rewards hard launch mechanics and the ability to hold peak force briefly.',
    ),
    'Bike Power 30s': _power(
      'Bike Power 30s',
      'Power Sprint',
      300.0,
      820.0,
      ['Anaerobic capacity', 'Cadence control', 'Speed hold'],
      'Classic anaerobic power marker where riders need both punch and the ability to keep the gear moving.',
    ),
    'Bike Power 1m': _power(
      'Bike Power 1m',
      'Power Sprint',
      220.0,
      620.0,
      ['Lactate tolerance', 'Seated power', 'Sprint endurance'],
      'One-minute power sits at the edge of pure sprinting and starts exposing how well you tolerate acidosis.',
    ),
    'Bike Power 2m': _power(
      'Bike Power 2m',
      'Power Attack',
      190.0,
      520.0,
      ['Attack timing', 'Repeatability', 'Short-climb punch'],
      'Two-minute power is a breakaway and punchy-climb metric that punishes riders with no sustained surge.',
    ),
    'Bike Power 3m': _power(
      'Bike Power 3m',
      'Power Attack',
      175.0,
      470.0,
      ['VO2 power', 'Composure', 'Recovery between surges'],
      'Strong three-minute power reflects aggressive race efforts where aerobic support must carry anaerobic ambition.',
    ),
    'Bike Power 5m': _power(
      'Bike Power 5m',
      'Power Attack',
      155.0,
      410.0,
      ['VO2 max', 'Climb pacing', 'High-end aerobic power'],
      'Five-minute power is a core cycling benchmark for steep climbs, bridging efforts and repeatable VO2 work.',
    ),
    'Bike Power 8m': _power(
      'Bike Power 8m',
      'Power Attack',
      145.0,
      375.0,
      ['Upper-threshold control', 'Cadence discipline', 'Sustained aggression'],
      'Eight-minute power rewards riders who can stay assertive longer than a punch effort without blowing up.',
    ),
    'Bike Power 10m': _power(
      'Bike Power 10m',
      'Power Attack',
      140.0,
      355.0,
      ['Aerobic power', 'Pacing restraint', 'Late-ramp tolerance'],
      'Ten-minute power sits in the grey zone between VO2 and threshold, where pacing discipline matters as much as bravery.',
    ),
    'Bike Power 15m': _power(
      'Bike Power 15m',
      'Power Climb',
      125.0,
      320.0,
      ['Sustained climbing', 'Breathing control', 'Tempo durability'],
      'Fifteen-minute power mirrors sustained climbs and hard time-trial style efforts that require calm pacing.',
    ),
    'Bike Power 20m': _power(
      'Bike Power 20m',
      'Power Climb',
      118.0,
      300.0,
      ['FTP proxy', 'Threshold control', 'Fueling discipline'],
      'Twenty-minute power is the classic field proxy for threshold and a reliable marker of sustainable bike strength.',
    ),
    'Bike Power 30m': _power(
      'Bike Power 30m',
      'Power Climb',
      108.0,
      275.0,
      ['Steady pressure', 'Thermal control', 'Threshold durability'],
      'Thirty-minute power rewards riders who can sit on pressure without drifting into early overpacing.',
    ),
    'Bike Power 45m': _power(
      'Bike Power 45m',
      'Power Climb',
      96.0,
      245.0,
      ['Long climb pacing', 'Nutrition execution', 'Mental steadiness'],
      'Long-form climbing benchmark that reflects how well a rider can defend quality once the effort becomes monotonous.',
    ),
    'Bike Power 1h': _power(
      'Bike Power 1h',
      'Power Climb',
      90.0,
      230.0,
      ['FTP durability', 'Time-trial focus', 'Aerobic resilience'],
      'One-hour power tracks the ability to hold meaningful output for a full threshold-style effort.',
    ),
    'Bike Power 2h': _power(
      'Bike Power 2h',
      'Power Climb',
      72.0,
      185.0,
      ['Endurance economy', 'Fueling', 'Fatigue resistance'],
      'Two-hour power captures durable endurance and how well fueling and pacing protect output deep into a ride.',
    ),
  };

  static List<DisciplineProgressSnapshot> buildSnapshots(UserProfile profile) {
    return buildSnapshotsWithActivities(profile, const <TrainingSession>[]);
  }

  static List<DisciplineProgressSnapshot> buildSnapshotsWithActivities(
    UserProfile profile,
    List<TrainingSession> sessions,
  ) {
    final records = mergeRecordsWithActivities(profile, sessions);
    final snapshots =
        records
            .where((record) => record.entries.isNotEmpty)
            .map((record) => buildSnapshot(profile, record))
            .toList()
          ..sort((left, right) {
            final orderCompare = _disciplineOrderIndex(
              left.record.discipline,
            ).compareTo(_disciplineOrderIndex(right.record.discipline));
            if (orderCompare != 0) return orderCompare;

            final scoreCompare = right.performanceScore.compareTo(
              left.performanceScore,
            );
            if (scoreCompare != 0) return scoreCompare;
            return left.record.discipline.compareTo(right.record.discipline);
          });
    return snapshots;
  }

  static List<DisciplineRecord> mergeRecordsWithActivities(
    UserProfile profile,
    List<TrainingSession> sessions,
  ) {
    final manualByDiscipline = <String, List<RecordEntry>>{};
    for (final record in profile.disciplineRecords) {
      manualByDiscipline[record.discipline] = List<RecordEntry>.from(
        record.entries,
      );
    }

    final derivedByDiscipline = _deriveActivityRecords(sessions);
    final mergedDisciplines = <String>{
      ...manualByDiscipline.keys,
      ...derivedByDiscipline.keys,
    };

    final merged = <DisciplineRecord>[];
    for (final discipline in mergedDisciplines) {
      final entries = _dedupeEntriesForDiscipline(discipline, <RecordEntry>[
        ...?manualByDiscipline[discipline],
        ...?derivedByDiscipline[discipline],
      ]);
      if (entries.isEmpty) continue;
      merged.add(DisciplineRecord(discipline: discipline, entries: entries));
    }
    return merged;
  }

  static List<RecordEntry> _dedupeEntriesForDiscipline(
    String discipline,
    List<RecordEntry> entries,
  ) {
    final seed = _seeds[discipline] ?? _fallbackSeed(discipline);
    final benchmark = DisciplineBenchmark(
      discipline: discipline,
      sport: seed.sport,
      category: seed.category,
      metricType: seed.metricType,
      higherIsBetter: seed.higherIsBetter,
      noviceMark: seed.noviceMark,
      eliteMark: seed.eliteMark,
      focusTags: seed.focusTags,
      summary: seed.summary,
      ageGroup: AthleteAgeGroup.senior,
      gender: AthleteGender.undisclosed,
    );

    final deduped = <RecordEntry>[];
    for (final entry in entries) {
      final alreadyExists = deduped.any((existing) {
        if (existing.date != entry.date) return false;
        final left = parsePerformance(benchmark, existing.performance);
        final right = parsePerformance(benchmark, entry.performance);
        if (left == null || right == null) {
          return existing.performance == entry.performance;
        }
        return (left - right).abs() < 0.01;
      });
      if (!alreadyExists) {
        deduped.add(entry);
      }
    }
    return deduped;
  }

  static Map<String, List<RecordEntry>> _deriveActivityRecords(
    List<TrainingSession> sessions,
  ) {
    final bestByDiscipline = <String, RecordEntry>{};

    for (final session in sessions) {
      if (session.activityType.isRunningLike) {
        _collectRunningBestEfforts(session, bestByDiscipline);
      }
      if (session.activityType.isCyclingLike) {
        _collectCyclingPowerBestEfforts(session, bestByDiscipline);
      }
    }

    return {
      for (final entry in bestByDiscipline.entries) entry.key: [entry.value],
    };
  }

  static void _collectRunningBestEfforts(
    TrainingSession session,
    Map<String, RecordEntry> bestByDiscipline,
  ) {
    // Track distances are included because this is an athletics app, but GPS
    // is only good to a few metres, which is worth a second over 400 m. They
    // are therefore only derived from a stream dense enough to resolve them.
    const targets = <String, double>{
      '400m': 0.4,
      '800m': 0.8,
      '1000m': 1.0,
      'Mile': 1.60934,
      '5000m': 5.0,
      '10000m': 10.0,
      'Half Marathon': 21.0975,
      'Marathon': 42.195,
    };

    const shortestReliableGpsDistanceKm = 1.0;
    final stream = session.distanceBySecond;
    final sessionSeconds = session.duration.inSeconds;
    // Density, not raw length: a long but sparsely sampled stream resolves a
    // track distance no better than a short one, and gating on length alone
    // also blocked the whole-session fallback for a standalone 400 m rep.
    final hasDenseStream =
        stream != null &&
        sessionSeconds > 0 &&
        stream.length >= sessionSeconds * 0.9;

    for (final target in targets.entries) {
      final isTrackDistance = target.value < shortestReliableGpsDistanceKm;
      if (isTrackDistance && stream != null && !hasDenseStream) {
        continue;
      }
      final seconds = bestTimeForDistanceKm(session, target.value);
      if (seconds == null) continue;
      final benchmark = _seeds[target.key] ?? _fallbackSeed(target.key);
      if (!_isPlausibleRunningTime(seconds, benchmark)) continue;
      final entry = RecordEntry(
        performance: formatValue(
          DisciplineBenchmark(
            discipline: target.key,
            sport: 'Running',
            category: benchmark.category,
            metricType: benchmark.metricType,
            higherIsBetter: benchmark.higherIsBetter,
            noviceMark: benchmark.noviceMark,
            eliteMark: benchmark.eliteMark,
            focusTags: benchmark.focusTags,
            summary: benchmark.summary,
            ageGroup: AthleteAgeGroup.senior,
            gender: AthleteGender.undisclosed,
          ),
          seconds,
        ),
        date: session.dateTime,
        location: session.notes?.trim().isNotEmpty == true
            ? session.notes!.trim()
            : 'From activity',
        source: 'activity',
        sessionId: session.id,
      );
      _considerBestEntry(bestByDiscipline, target.key, entry);
    }
  }

  /// Rejects times no human produces, which is how a bad GPS stream announces
  /// itself — a dropout can otherwise "cover" 400 m in a handful of seconds.
  ///
  /// Bounded by the discipline's own elite mark rather than one global speed
  /// limit: a single speed ceiling is distance-blind, so a 38-second 400 m
  /// slipped through and clamped straight to the top of the level ladder.
  static bool _isPlausibleRunningTime(
    double seconds,
    _BenchmarkSeed benchmark,
  ) {
    if (seconds <= 0) return false;
    final eliteMark = benchmark.eliteMark;
    if (eliteMark <= 0) return true;
    // 5% inside the world-class mark is generous headroom for GPS error and
    // still far short of anything a dropout produces.
    return seconds >= eliteMark * 0.95;
  }

  static void _collectCyclingPowerBestEfforts(
    TrainingSession session,
    Map<String, RecordEntry> bestByDiscipline,
  ) {
    const durations = <String, int>{
      'Bike Power 5s': 5,
      'Bike Power 15s': 15,
      'Bike Power 30s': 30,
      'Bike Power 1m': 60,
      'Bike Power 2m': 120,
      'Bike Power 3m': 180,
      'Bike Power 5m': 300,
      'Bike Power 8m': 480,
      'Bike Power 10m': 600,
      'Bike Power 15m': 900,
      'Bike Power 20m': 1200,
      'Bike Power 30m': 1800,
      'Bike Power 45m': 2700,
      'Bike Power 1h': 3600,
      'Bike Power 2h': 7200,
    };

    for (final target in durations.entries) {
      final watts = _bestAveragePowerForDuration(session, target.value);
      if (watts == null) continue;
      final entry = RecordEntry(
        performance: '${watts.round()} W',
        date: session.dateTime,
        location: session.notes?.trim().isNotEmpty == true
            ? session.notes!.trim()
            : 'From activity',
        source: 'activity',
        sessionId: session.id,
      );
      _considerBestEntry(bestByDiscipline, target.key, entry);
    }
  }

  static void _considerBestEntry(
    Map<String, RecordEntry> bestByDiscipline,
    String discipline,
    RecordEntry candidate,
  ) {
    final existing = bestByDiscipline[discipline];
    if (existing == null) {
      bestByDiscipline[discipline] = candidate;
      return;
    }

    final seed = _seeds[discipline] ?? _fallbackSeed(discipline);
    final benchmark = DisciplineBenchmark(
      discipline: discipline,
      sport: seed.sport,
      category: seed.category,
      metricType: seed.metricType,
      higherIsBetter: seed.higherIsBetter,
      noviceMark: seed.noviceMark,
      eliteMark: seed.eliteMark,
      focusTags: seed.focusTags,
      summary: seed.summary,
      ageGroup: AthleteAgeGroup.senior,
      gender: AthleteGender.undisclosed,
    );
    final existingValue = parsePerformance(benchmark, existing.performance);
    final candidateValue = parsePerformance(benchmark, candidate.performance);
    if (existingValue == null || candidateValue == null) return;

    final improved = benchmark.higherIsBetter
        ? candidateValue > existingValue
        : candidateValue < existingValue;
    if (improved) {
      bestByDiscipline[discipline] = candidate;
    }
  }

  /// Fastest continuous [targetDistanceKm] inside a single session, in seconds.
  ///
  /// Reads the per-second distance stream when the session has one, so a
  /// 5 km best effort can be found inside a longer run. Falls back to the
  /// whole-session time when the session is itself about that distance.
  static double? bestTimeForDistanceKm(
    TrainingSession session,
    double targetDistanceKm,
  ) {
    final distanceSeries = session.distanceBySecond;
    if (distanceSeries != null && distanceSeries.length > 2) {
      double? bestSeconds;
      for (var endIndex = 1; endIndex < distanceSeries.length; endIndex++) {
        final endDistance = distanceSeries[endIndex];
        if (endDistance < targetDistanceKm) continue;
        final startDistance = endDistance - targetDistanceKm;
        final startTime = _timeAtCumulativeDistanceKm(
          distanceSeries,
          startDistance,
          upperBoundIndex: endIndex,
        );
        if (startTime == null) continue;
        final windowSeconds = endIndex.toDouble() - startTime;
        if (windowSeconds <= 0) continue;
        if (bestSeconds == null || windowSeconds < bestSeconds) {
          bestSeconds = windowSeconds;
        }
      }
      if (bestSeconds != null) {
        return bestSeconds;
      }
    }

    if (session.distance >= targetDistanceKm &&
        session.distance <= targetDistanceKm * 1.03) {
      return session.duration.inSeconds.toDouble();
    }
    return null;
  }

  static double? _bestAveragePowerForDuration(
    TrainingSession session,
    int durationSeconds,
  ) {
    final power = _cleanPowerSeries(session);
    if (power == null || power.length < durationSeconds) return null;

    double rolling = 0;
    for (var i = 0; i < durationSeconds; i++) {
      rolling += power[i];
    }
    var best = rolling / durationSeconds;

    for (var i = durationSeconds; i < power.length; i++) {
      rolling += power[i] - power[i - durationSeconds];
      final average = rolling / durationSeconds;
      if (average > best) best = average;
    }
    return best > 0 ? best : null;
  }

  static double? _timeAtCumulativeDistanceKm(
    List<double> distanceSeries,
    double targetDistanceKm, {
    required int upperBoundIndex,
  }) {
    if (targetDistanceKm <= 0) return 0;
    if (upperBoundIndex <= 0) return null;

    var low = 0;
    var high = upperBoundIndex;
    while (low < high) {
      final mid = low + ((high - low) >> 1);
      if (distanceSeries[mid] < targetDistanceKm) {
        low = mid + 1;
      } else {
        high = mid;
      }
    }

    final index = low;
    if (index > upperBoundIndex) return null;
    final atIndex = distanceSeries[index];
    if ((atIndex - targetDistanceKm).abs() < 1e-9) {
      return index.toDouble();
    }
    if (index == 0) return 0;

    final previousDistance = distanceSeries[index - 1];
    final segmentDistance = atIndex - previousDistance;
    if (segmentDistance <= 0) {
      return index.toDouble();
    }
    final fraction = (targetDistanceKm - previousDistance) / segmentDistance;
    return (index - 1) + fraction.clamp(0.0, 1.0);
  }

  static List<double>? _cleanPowerSeries(TrainingSession session) {
    final power = session.powerBySecond;
    if (power == null) return null;

    final speed = session.speedBySecond;
    final distance = session.distanceBySecond;
    final cleaned = List<double>.filled(power.length, 0);

    for (var i = 0; i < power.length; i++) {
      final currentPower = power[i];
      final speedKmh = speed != null && i < speed.length ? speed[i] : null;
      final movedDistance = distance != null && i > 0 && i < distance.length
          ? distance[i] - distance[i - 1]
          : null;
      final stationaryBySpeed = speedKmh != null && speedKmh < 0.5;
      final stationaryByDistance =
          movedDistance != null && movedDistance.abs() < 0.00001;

      cleaned[i] = (stationaryBySpeed || stationaryByDistance)
          ? 0
          : currentPower;
    }

    return cleaned;
  }

  static HubSummary buildHubSummary(
    List<DisciplineProgressSnapshot> snapshots,
  ) {
    if (snapshots.isEmpty) {
      return const HubSummary(
        averageLevel: 0,
        averageScore: 0,
        strongest: null,
        closestUpgrade: null,
        neglected: null,
        developmentPlay: null,
        missions: <HubMission>[],
      );
    }

    final strongest = snapshots.first;
    final closestUpgrade = closestUpgradeSnapshot(snapshots);
    final neglected = snapshots
        .where((snapshot) => snapshot.lastBreakthroughDate != null)
        .fold<DisciplineProgressSnapshot?>(null, (current, snapshot) {
          if (current == null) return snapshot;
          return snapshot.lastBreakthroughDate!.isBefore(
                current.lastBreakthroughDate!,
              )
              ? snapshot
              : current;
        });
    final developmentPlay = snapshots.fold<DisciplineProgressSnapshot?>(null, (
      current,
      snapshot,
    ) {
      if (snapshot.nextLevelIndex == null) return current;
      if (current == null) return snapshot;
      final value =
          snapshot.progressWithinLevel + (snapshot.performanceScore / 2000);
      final currentValue =
          current.progressWithinLevel + (current.performanceScore / 2000);
      return value > currentValue ? snapshot : current;
    });

    final averageLevel =
        snapshots.fold<double>(
          0,
          (sum, snapshot) =>
              sum + snapshot.currentLevelIndex + snapshot.progressWithinLevel,
        ) /
        snapshots.length;
    final averageScore =
        (snapshots.fold<int>(
                  0,
                  (sum, snapshot) => sum + snapshot.performanceScore,
                ) /
                snapshots.length)
            .round();

    final missions = <HubMission>[
      if (closestUpgrade != null)
        HubMission(
          title: 'Fastest unlock',
          subtitle:
              '${closestUpgrade.record.discipline} needs ${closestUpgrade.improvementLabel ?? closestUpgrade.formattedNextTarget ?? '--'} for ${closestUpgrade.nextBand?.name ?? 'the next tier'}.',
          discipline: closestUpgrade.record.discipline,
        ),
      if (developmentPlay != null)
        HubMission(
          title: 'Best growth lane',
          subtitle:
              '${developmentPlay.record.discipline} already trends like a ${developmentPlay.currentBand.name.toLowerCase()} event with headroom still open.',
          discipline: developmentPlay.record.discipline,
        ),
      if (neglected != null)
        HubMission(
          title: 'Wake-up call',
          subtitle:
              '${neglected.record.discipline} has gone the longest without a breakthrough. A refresh block could move it again.',
          discipline: neglected.record.discipline,
        ),
    ];

    return HubSummary(
      averageLevel: averageLevel,
      averageScore: averageScore,
      strongest: strongest,
      closestUpgrade: closestUpgrade,
      neglected: neglected,
      developmentPlay: developmentPlay,
      missions: missions,
    );
  }

  static DisciplineProgressSnapshot buildSnapshot(
    UserProfile profile,
    DisciplineRecord record,
  ) {
    final benchmark = benchmarkFor(
      profile,
      record.discipline,
      record.current?.date,
    );
    final currentEntry = record.current;
    final previousEntry = record.previous;
    final progression = _buildProgression(record, benchmark);
    final currentValue = currentEntry == null
        ? null
        : parsePerformance(benchmark, currentEntry.performance);

    if (currentValue == null) {
      return DisciplineProgressSnapshot(
        profile: profile,
        record: record,
        benchmark: benchmark,
        currentEntry: currentEntry,
        previousEntry: previousEntry,
        currentValue: null,
        normalizedProgress: 0,
        currentLevelIndex: 0,
        nextLevelIndex: 1,
        progressWithinLevel: 0,
        nextTargetValue: valueForThreshold(benchmark, levels[1].threshold),
        improvementNeeded: null,
        performanceScore: 600,
        betterThanPercent: 0,
        predictedDaysToNext: null,
        predictedUpgradeDate: null,
        progression: progression,
        trainingPrescription: _recommendTraining(benchmark),
        mission: const DisciplineMission(
          title: 'Start the ladder',
          subtitle:
              'Log the first clean mark to anchor this event in your profile.',
        ),
        lastBreakthroughDate: null,
      );
    }

    final normalized = _normalize(benchmark, currentValue).clamp(0.0, 1.0);
    final currentLevelIndex = _resolveLevelIndex(normalized);
    final nextLevelIndex = currentLevelIndex < levels.length - 1
        ? currentLevelIndex + 1
        : null;
    final lowerThreshold = levels[currentLevelIndex].threshold;
    final upperThreshold = nextLevelIndex == null
        ? 1.0
        : levels[nextLevelIndex].threshold;
    final progressWithinLevel = upperThreshold <= lowerThreshold
        ? 1.0
        : ((normalized - lowerThreshold) / (upperThreshold - lowerThreshold))
              .clamp(0.0, 1.0);
    final nextTargetValue = nextLevelIndex == null
        ? null
        : valueForThreshold(benchmark, levels[nextLevelIndex].threshold);
    double? improvementNeeded;
    if (nextTargetValue != null) {
      improvementNeeded = benchmark.higherIsBetter
          ? nextTargetValue - currentValue
          : currentValue - nextTargetValue;
      if (improvementNeeded < 0) improvementNeeded = 0;
    }

    final performanceScore = (600 + (normalized * 800)).round().clamp(
      600,
      1400,
    );
    final betterThanPercent = _populationPercentile(normalized);
    final prediction = _predictNextBreakthrough(
      benchmark,
      progression,
      improvementNeeded,
    );
    final mission = _buildMission(
      record,
      benchmark,
      nextLevelIndex,
      nextTargetValue,
      improvementNeeded,
    );

    return DisciplineProgressSnapshot(
      profile: profile,
      record: record,
      benchmark: benchmark,
      currentEntry: currentEntry,
      previousEntry: previousEntry,
      currentValue: currentValue,
      normalizedProgress: normalized,
      currentLevelIndex: currentLevelIndex,
      nextLevelIndex: nextLevelIndex,
      progressWithinLevel: progressWithinLevel,
      nextTargetValue: nextTargetValue,
      improvementNeeded: improvementNeeded,
      performanceScore: performanceScore,
      betterThanPercent: betterThanPercent,
      predictedDaysToNext: prediction?.days,
      predictedUpgradeDate: prediction?.date,
      progression: progression,
      trainingPrescription: _recommendTraining(benchmark),
      mission: mission,
      lastBreakthroughDate: progression.isNotEmpty
          ? progression.last.entry.date
          : null,
    );
  }

  static DisciplineBenchmark benchmarkFor(
    UserProfile profile,
    String discipline, [
    DateTime? referenceDate,
  ]) {
    final seed = _seeds[discipline] ?? _fallbackSeed(discipline);
    final ageGroup = resolveAgeGroup(
      profile.ageOn(referenceDate ?? DateTime.now()),
    );
    final novice = _applyProfileFactor(
      seed.noviceMark,
      seed.metricType,
      seed.category,
      profile.gender,
      ageGroup,
      seed.higherIsBetter,
    );
    final elite = _applyProfileFactor(
      seed.eliteMark,
      seed.metricType,
      seed.category,
      profile.gender,
      ageGroup,
      seed.higherIsBetter,
    );

    return DisciplineBenchmark(
      discipline: discipline,
      sport: seed.sport,
      category: seed.category,
      metricType: seed.metricType,
      higherIsBetter: seed.higherIsBetter,
      noviceMark: novice,
      eliteMark: elite,
      focusTags: seed.focusTags,
      summary: seed.summary,
      ageGroup: ageGroup,
      gender: profile.gender,
    );
  }

  static AthleteAgeGroup resolveAgeGroup(int? age) {
    if (age == null) return AthleteAgeGroup.senior;
    if (age < 18) return AthleteAgeGroup.u18;
    if (age < 20) return AthleteAgeGroup.u20;
    if (age < 35) return AthleteAgeGroup.senior;
    if (age < 45) return AthleteAgeGroup.masters35;
    if (age < 55) return AthleteAgeGroup.masters45;
    return AthleteAgeGroup.masters55;
  }

  static String ageGroupLabel(AthleteAgeGroup group) {
    switch (group) {
      case AthleteAgeGroup.u18:
        return 'U18';
      case AthleteAgeGroup.u20:
        return 'U20';
      case AthleteAgeGroup.senior:
        return 'Senior';
      case AthleteAgeGroup.masters35:
        return 'Masters 35+';
      case AthleteAgeGroup.masters45:
        return 'Masters 45+';
      case AthleteAgeGroup.masters55:
        return 'Masters 55+';
    }
  }

  static double? parsePerformance(
    DisciplineBenchmark benchmark,
    String performance,
  ) {
    final normalized = performance.trim().replaceAll(',', '.');
    if (normalized.isEmpty) return null;

    switch (benchmark.metricType) {
      case BenchmarkMetricType.time:
        final parts = normalized.split(':');
        try {
          if (parts.length == 3) {
            return double.parse(parts[0]) * 3600 +
                double.parse(parts[1]) * 60 +
                double.parse(parts[2]);
          }
          if (parts.length == 2) {
            return double.parse(parts[0]) * 60 + double.parse(parts[1]);
          }
          return double.tryParse(parts.first);
        } catch (_) {
          return null;
        }
      case BenchmarkMetricType.distance:
      case BenchmarkMetricType.points:
        return double.tryParse(normalized);
      case BenchmarkMetricType.power:
        final watts = normalized
            .toLowerCase()
            .replaceAll('watts', '')
            .replaceAll('w', '')
            .trim();
        return double.tryParse(watts);
    }
  }

  static String formatValue(DisciplineBenchmark benchmark, double value) {
    switch (benchmark.metricType) {
      case BenchmarkMetricType.time:
        if (value >= 3600) {
          final hours = value ~/ 3600;
          final minutes = ((value % 3600) ~/ 60).toString().padLeft(2, '0');
          final seconds = (value % 60).toStringAsFixed(1).padLeft(4, '0');
          return '$hours:$minutes:$seconds';
        }
        if (value >= 60) {
          final minutes = value ~/ 60;
          final seconds = (value % 60).toStringAsFixed(1).padLeft(4, '0');
          return '$minutes:$seconds';
        }
        return value.toStringAsFixed(2);
      case BenchmarkMetricType.distance:
        return '${value.toStringAsFixed(2)} m';
      case BenchmarkMetricType.points:
        return '${value.round()} pts';
      case BenchmarkMetricType.power:
        return '${value.round()} W';
    }
  }

  static String formatImprovement(
    DisciplineBenchmark benchmark,
    double improvement,
  ) {
    switch (benchmark.metricType) {
      case BenchmarkMetricType.time:
        if (improvement >= 60) {
          final minutes = improvement ~/ 60;
          final seconds = (improvement % 60).toStringAsFixed(1).padLeft(4, '0');
          return '-$minutes:$seconds';
        }
        return '-${improvement.toStringAsFixed(improvement >= 10 ? 1 : 2)} s';
      case BenchmarkMetricType.distance:
        return '+${improvement.toStringAsFixed(2)} m';
      case BenchmarkMetricType.points:
        return '+${improvement.round()} pts';
      case BenchmarkMetricType.power:
        return '+${improvement.round()} W';
    }
  }

  static double valueForThreshold(
    DisciplineBenchmark benchmark,
    double threshold,
  ) {
    final t = threshold.clamp(0.0, 1.0);
    if (benchmark.higherIsBetter) {
      return benchmark.noviceMark +
          (benchmark.eliteMark - benchmark.noviceMark) * t;
    }
    return benchmark.noviceMark -
        (benchmark.noviceMark - benchmark.eliteMark) * t;
  }

  static DisciplineProgressSnapshot? closestUpgradeSnapshot(
    List<DisciplineProgressSnapshot> snapshots,
  ) {
    DisciplineProgressSnapshot? best;
    double? bestGap;
    for (final snapshot in snapshots) {
      final gap = snapshot.improvementNeeded;
      if (gap == null) continue;
      final benchmarkSpan =
          (snapshot.benchmark.higherIsBetter
                  ? snapshot.benchmark.eliteMark - snapshot.benchmark.noviceMark
                  : snapshot.benchmark.noviceMark -
                        snapshot.benchmark.eliteMark)
              .abs()
              .clamp(0.0001, double.infinity);
      final normalizedGap = gap / benchmarkSpan;
      if (bestGap == null || normalizedGap < bestGap) {
        bestGap = normalizedGap;
        best = snapshot;
      }
    }
    return best;
  }

  static int totalBreakthroughs(List<DisciplineProgressSnapshot> snapshots) {
    return snapshots
        .map((snapshot) => math.max(snapshot.record.entries.length - 1, 0))
        .fold<int>(0, (sum, value) => sum + value);
  }

  static double averageLevel(List<DisciplineProgressSnapshot> snapshots) {
    if (snapshots.isEmpty) return 0;
    final total = snapshots.fold<double>(
      0,
      (sum, snapshot) =>
          sum + snapshot.currentLevelIndex + snapshot.progressWithinLevel,
    );
    return total / snapshots.length;
  }

  static double _normalize(DisciplineBenchmark benchmark, double value) {
    if (benchmark.higherIsBetter) {
      final span = benchmark.eliteMark - benchmark.noviceMark;
      if (span <= 0) return 0;
      return (value - benchmark.noviceMark) / span;
    }
    final span = benchmark.noviceMark - benchmark.eliteMark;
    if (span <= 0) return 0;
    return (benchmark.noviceMark - value) / span;
  }

  static int _resolveLevelIndex(double normalized) {
    var currentLevelIndex = 0;
    for (var i = 0; i < levels.length; i++) {
      if (normalized >= levels[i].threshold) {
        currentLevelIndex = i;
      }
    }
    return currentLevelIndex;
  }

  static List<PerformanceTrendPoint> _buildProgression(
    DisciplineRecord record,
    DisciplineBenchmark benchmark,
  ) {
    final progressionEntries = <RecordEntry>[];
    final sortedEntries = [...record.entries]
      ..sort((a, b) => a.date.compareTo(b.date));

    for (final entry in sortedEntries) {
      final value = parsePerformance(benchmark, entry.performance);
      if (value == null) continue;
      if (progressionEntries.isEmpty) {
        progressionEntries.add(entry);
        continue;
      }
      final lastValue = parsePerformance(
        benchmark,
        progressionEntries.last.performance,
      );
      if (lastValue == null) continue;
      final improved = benchmark.higherIsBetter
          ? value > lastValue
          : value < lastValue;
      if (improved) {
        progressionEntries.add(entry);
      }
    }

    return progressionEntries.map((entry) {
      final value = parsePerformance(benchmark, entry.performance)!;
      final normalized = _normalize(benchmark, value).clamp(0.0, 1.0);
      return PerformanceTrendPoint(
        entry: entry,
        value: value,
        normalizedProgress: normalized,
        levelIndex: _resolveLevelIndex(normalized),
      );
    }).toList();
  }

  static double _populationPercentile(double normalizedProgress) {
    final percentileAnchors = <double, double>{
      0.00: 8,
      0.10: 22,
      0.22: 38,
      0.36: 58,
      0.52: 76,
      0.68: 89,
      0.84: 96,
      0.96: 99,
      1.00: 99.7,
    };

    final keys = percentileAnchors.keys.toList()..sort();
    final clamped = normalizedProgress.clamp(0.0, 1.0);
    for (var i = 1; i < keys.length; i++) {
      final lower = keys[i - 1];
      final upper = keys[i];
      if (clamped <= upper) {
        final lowerPct = percentileAnchors[lower]!;
        final upperPct = percentileAnchors[upper]!;
        final t = upper == lower ? 0.0 : (clamped - lower) / (upper - lower);
        return lowerPct + (upperPct - lowerPct) * t;
      }
    }
    return percentileAnchors[keys.last]!;
  }

  static _UpgradeForecast? _predictNextBreakthrough(
    DisciplineBenchmark benchmark,
    List<PerformanceTrendPoint> progression,
    double? improvementNeeded,
  ) {
    if (progression.length < 2 ||
        improvementNeeded == null ||
        improvementNeeded <= 0) {
      return null;
    }
    final recent = progression.length > 4
        ? progression.sublist(progression.length - 4)
        : progression;
    double totalImprovement = 0;
    int totalDays = 0;
    for (var i = 1; i < recent.length; i++) {
      final previous = recent[i - 1];
      final current = recent[i];
      final delta = benchmark.higherIsBetter
          ? current.value - previous.value
          : previous.value - current.value;
      final days = current.entry.date
          .difference(previous.entry.date)
          .inDays
          .abs();
      if (delta <= 0 || days <= 0) continue;
      totalImprovement += delta;
      totalDays += days;
    }
    if (totalImprovement <= 0 || totalDays <= 0) return null;
    final dailyRate = totalImprovement / totalDays;
    if (dailyRate <= 0) return null;
    final predictedDays = (improvementNeeded / dailyRate).ceil().clamp(7, 540);
    return _UpgradeForecast(
      days: predictedDays,
      date: DateTime.now().add(Duration(days: predictedDays)),
    );
  }

  static DisciplineMission _buildMission(
    DisciplineRecord record,
    DisciplineBenchmark benchmark,
    int? nextLevelIndex,
    double? nextTargetValue,
    double? improvementNeeded,
  ) {
    if (nextLevelIndex == null || nextTargetValue == null) {
      return DisciplineMission(
        title: 'Protect world-class sharpness',
        subtitle:
            'Use this event as your flagship and keep technical quality high while the rest of the profile catches up.',
      );
    }
    final nextBand = levels[nextLevelIndex];
    return DisciplineMission(
      title: 'Push ${record.discipline} to ${nextBand.name}',
      subtitle:
          'Target ${formatValue(benchmark, nextTargetValue)} next. Gap: ${improvementNeeded == null ? '--' : formatImprovement(benchmark, improvementNeeded)}.',
    );
  }

  static TrainingPrescription _recommendTraining(
    DisciplineBenchmark benchmark,
  ) {
    switch (benchmark.category) {
      case 'Sprint':
      case 'Hurdles':
      case 'Relay':
        return const TrainingPrescription(
          title: 'Speed + mechanics block',
          objective:
              'Raise pure velocity while keeping stride mechanics clean.',
          primarySession:
              '2 x weekly quality: acceleration sprints, flying runs, short hills or hurdle rhythm work.',
          supportSession:
              'One gym session for force production and one tempo/recovery run to preserve elasticity.',
          recoveryCue:
              'Protect freshness. Sprint quality crashes quickly when fatigue stacks.',
        );
      case 'Middle Distance':
      case 'Long Distance':
      case 'Road':
      case 'Race Walk':
      case 'Steeplechase':
        return const TrainingPrescription(
          title: 'Threshold + support volume',
          objective: 'Move the aerobic ceiling and improve pace durability.',
          primarySession:
              'One threshold/VO2 session plus one long aerobic session with controlled progression.',
          supportSession:
              'Add easy mileage, strides and mobility to reinforce economy without hiding fatigue.',
          recoveryCue:
              'Easy days must stay easy or the quality week collapses.',
        );
      case 'Jumps':
        return const TrainingPrescription(
          title: 'Approach precision block',
          objective:
              'Convert runway speed into a more stable take-off and repeatable jump quality.',
          primarySession:
              'Alternate technical jump sessions with short explosive sprints and low-volume plyometrics.',
          supportSession:
              'Use lifts that build stiffness, hip projection and landing resilience.',
          recoveryCue:
              'Stop sets when rhythm drops. Jumps improve from sharp contacts, not forced volume.',
        );
      case 'Throws':
        return const TrainingPrescription(
          title: 'Force transfer block',
          objective:
              'Improve how strength expresses through positions and release timing.',
          primarySession:
              'Pair technical throws with rotational power or overhead medicine-ball work.',
          supportSession:
              'Keep one strength day heavy and one fast, but preserve shoulder and trunk mobility.',
          recoveryCue:
              'The release should stay fast and elastic. Grinding reps usually teach the wrong pattern.',
        );
      case 'Combined':
        return const TrainingPrescription(
          title: 'Event-balance block',
          objective:
              'Lift weak events without losing scoring security in your strongest ones.',
          primarySession:
              'Anchor the week around one speed unit, one endurance unit and one technical event rotation.',
          supportSession:
              'Use micro-doses for weak events instead of occasional marathon sessions.',
          recoveryCue:
              'The right combined-events plan protects freshness so every event still looks technical.',
        );
      case 'Power Sprint':
        return const TrainingPrescription(
          title: 'Sprint power block',
          objective:
              'Lift peak watts and the ability to hold explosive power for 5 to 60 seconds.',
          primarySession:
              'Use fresh-leg sprint work: 6-10 maximal seated or standing sprints with full recovery, plus a short anaerobic set.',
          supportSession:
              'Add gym work for force production and one easy endurance ride to protect cadence quality.',
          recoveryCue:
              'Sprint power is freshness-sensitive. Stop when torque drops or form gets desperate.',
        );
      case 'Power Attack':
        return const TrainingPrescription(
          title: 'Attack power block',
          objective:
              'Improve punchy race efforts and VO2 power that can decide climbs, breaks and surges.',
          primarySession:
              'Build around 2- to 8-minute repeats near VO2 max with long recoveries and a second day of short over-threshold attacks.',
          supportSession:
              'Keep one aerobic ride steady and include cadence drills so power is usable, not just brute.',
          recoveryCue:
              'Hard bike power should feel purposeful, not survival-mode. Protect quality between intervals.',
        );
      case 'Power Climb':
        return const TrainingPrescription(
          title: 'Threshold climbing block',
          objective:
              'Raise sustainable power for long climbs, time-trial efforts and fatigue-resistant endurance.',
          primarySession:
              'Use threshold intervals and long steady climbs or flats at controlled power, plus one long aerobic ride.',
          supportSession:
              'Practice fueling and pacing on sustained efforts so threshold power survives beyond the first half.',
          recoveryCue:
              'Long power gains come from repeatable control. If cadence and breathing fall apart, you went too hard.',
        );
      default:
        return const TrainingPrescription(
          title: 'Performance support block',
          objective:
              'Build a cleaner bridge from current PB to the next visible tier.',
          primarySession:
              'Use two high-quality sessions per week targeted to the event demands.',
          supportSession:
              'Layer easy work, strength and mobility to absorb the hard days.',
          recoveryCue: 'Consistency beats hero days. Move what you can repeat.',
        );
    }
  }

  static double _applyProfileFactor(
    double base,
    BenchmarkMetricType metricType,
    String category,
    AthleteGender gender,
    AthleteAgeGroup ageGroup,
    bool higherIsBetter,
  ) {
    final genderFactor = _genderFactor(
      metricType,
      category,
      gender,
      higherIsBetter,
    );
    final ageFactor = _ageFactor(metricType, ageGroup, higherIsBetter);
    return base * genderFactor * ageFactor;
  }

  static double _genderFactor(
    BenchmarkMetricType metricType,
    String category,
    AthleteGender gender,
    bool higherIsBetter,
  ) {
    if (gender == AthleteGender.undisclosed) return 1.0;
    if (gender == AthleteGender.nonBinary) {
      return metricType == BenchmarkMetricType.time ? 1.05 : 0.92;
    }
    if (gender == AthleteGender.male) return 1.0;

    switch (metricType) {
      case BenchmarkMetricType.time:
        switch (category) {
          case 'Sprint':
          case 'Relay':
          case 'Hurdles':
            return 1.11;
          case 'Middle Distance':
          case 'Steeplechase':
            return 1.12;
          case 'Long Distance':
          case 'Road':
          case 'Race Walk':
            return 1.13;
          default:
            return 1.10;
        }
      case BenchmarkMetricType.distance:
        switch (category) {
          case 'Jumps':
            return 0.84;
          case 'Throws':
            return 0.78;
          default:
            return higherIsBetter ? 0.85 : 1.0;
        }
      case BenchmarkMetricType.points:
        return 0.82;
      case BenchmarkMetricType.power:
        return 0.78;
    }
  }

  static double _ageFactor(
    BenchmarkMetricType metricType,
    AthleteAgeGroup ageGroup,
    bool higherIsBetter,
  ) {
    const timeFactors = <AthleteAgeGroup, double>{
      AthleteAgeGroup.u18: 1.06,
      AthleteAgeGroup.u20: 1.03,
      AthleteAgeGroup.senior: 1.00,
      AthleteAgeGroup.masters35: 1.04,
      AthleteAgeGroup.masters45: 1.09,
      AthleteAgeGroup.masters55: 1.15,
    };
    const higherFactors = <AthleteAgeGroup, double>{
      AthleteAgeGroup.u18: 0.95,
      AthleteAgeGroup.u20: 0.98,
      AthleteAgeGroup.senior: 1.00,
      AthleteAgeGroup.masters35: 0.96,
      AthleteAgeGroup.masters45: 0.91,
      AthleteAgeGroup.masters55: 0.86,
    };

    if (metricType == BenchmarkMetricType.time) {
      return timeFactors[ageGroup] ?? 1.0;
    }
    return higherFactors[ageGroup] ?? 1.0;
  }

  static _BenchmarkSeed _fallbackSeed(String discipline) {
    return _BenchmarkSeed(
      discipline: discipline,
      sport: 'Running',
      category: AthleticsDisciplines.isHigherBetter(discipline)
          ? 'Power'
          : 'Performance',
      metricType: AthleticsDisciplines.isHigherBetter(discipline)
          ? BenchmarkMetricType.distance
          : BenchmarkMetricType.time,
      higherIsBetter: AthleticsDisciplines.isHigherBetter(discipline),
      noviceMark: AthleticsDisciplines.isHigherBetter(discipline) ? 1.0 : 60.0,
      eliteMark: AthleticsDisciplines.isHigherBetter(discipline) ? 10.0 : 10.0,
      focusTags: const ['Technique', 'Consistency', 'Progression'],
      summary:
          'Custom progression profile derived from the discipline type and calibrated for staged improvement.',
    );
  }

  static int _disciplineOrderIndex(String discipline) {
    final index = _disciplineDisplayOrder.indexOf(discipline);
    if (index >= 0) {
      return index;
    }
    return _disciplineDisplayOrder.length + 100;
  }

  static _BenchmarkSeed _time(
    String discipline,
    String category,
    double novice,
    double elite,
    List<String> focusTags,
    String summary,
  ) {
    return _BenchmarkSeed(
      discipline: discipline,
      sport: 'Running',
      category: category,
      metricType: BenchmarkMetricType.time,
      higherIsBetter: false,
      noviceMark: novice,
      eliteMark: elite,
      focusTags: focusTags,
      summary: summary,
    );
  }

  static _BenchmarkSeed _distance(
    String discipline,
    String category,
    double novice,
    double elite,
    List<String> focusTags,
    String summary,
  ) {
    return _BenchmarkSeed(
      discipline: discipline,
      sport: 'Running',
      category: category,
      metricType: BenchmarkMetricType.distance,
      higherIsBetter: true,
      noviceMark: novice,
      eliteMark: elite,
      focusTags: focusTags,
      summary: summary,
    );
  }

  static _BenchmarkSeed _points(
    String discipline,
    String category,
    double novice,
    double elite,
    List<String> focusTags,
    String summary,
  ) {
    return _BenchmarkSeed(
      discipline: discipline,
      sport: 'Running',
      category: category,
      metricType: BenchmarkMetricType.points,
      higherIsBetter: true,
      noviceMark: novice,
      eliteMark: elite,
      focusTags: focusTags,
      summary: summary,
    );
  }

  static _BenchmarkSeed _power(
    String discipline,
    String category,
    double novice,
    double elite,
    List<String> focusTags,
    String summary,
  ) {
    return _BenchmarkSeed(
      discipline: discipline,
      sport: 'Cycling',
      category: category,
      metricType: BenchmarkMetricType.power,
      higherIsBetter: true,
      noviceMark: novice,
      eliteMark: elite,
      focusTags: focusTags,
      summary: summary,
    );
  }
}

class _BenchmarkSeed {
  final String discipline;
  final String sport;
  final String category;
  final BenchmarkMetricType metricType;
  final bool higherIsBetter;
  final double noviceMark;
  final double eliteMark;
  final List<String> focusTags;
  final String summary;

  const _BenchmarkSeed({
    required this.discipline,
    required this.sport,
    required this.category,
    required this.metricType,
    required this.higherIsBetter,
    required this.noviceMark,
    required this.eliteMark,
    required this.focusTags,
    required this.summary,
  });
}

class _UpgradeForecast {
  final int days;
  final DateTime date;

  const _UpgradeForecast({required this.days, required this.date});
}
