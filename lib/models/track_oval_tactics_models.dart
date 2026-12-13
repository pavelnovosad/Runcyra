import 'dart:math' as math;

/// World Athletics standard 400m track disciplines
enum TrackDisciplineType {
  sprint200m,
  sprint400m,
  middle800m,
  metricMile1500m,
  endurance5000m,
  intervals400m,
}

extension TrackDisciplineTypeX on TrackDisciplineType {
  String get title {
    switch (this) {
      case TrackDisciplineType.sprint200m:
        return '200m Sprint';
      case TrackDisciplineType.sprint400m:
        return '400m Dlouhý Sprint';
      case TrackDisciplineType.middle800m:
        return '800m Střední Trať';
      case TrackDisciplineType.metricMile1500m:
        return '1500m Mílař';
      case TrackDisciplineType.endurance5000m:
        return '5000m Vytrvalost';
      case TrackDisciplineType.intervals400m:
        return 'Intervaly 10×400m';
    }
  }

  double get distanceMeters {
    switch (this) {
      case TrackDisciplineType.sprint200m:
        return 200.0;
      case TrackDisciplineType.sprint400m:
        return 400.0;
      case TrackDisciplineType.middle800m:
        return 800.0;
      case TrackDisciplineType.metricMile1500m:
        return 1500.0;
      case TrackDisciplineType.endurance5000m:
        return 5000.0;
      case TrackDisciplineType.intervals400m:
        return 400.0; // Per rep
    }
  }

  double get lapsCount {
    switch (this) {
      case TrackDisciplineType.sprint200m:
        return 0.5;
      case TrackDisciplineType.sprint400m:
        return 1.0;
      case TrackDisciplineType.middle800m:
        return 2.0;
      case TrackDisciplineType.metricMile1500m:
        return 3.75;
      case TrackDisciplineType.endurance5000m:
        return 12.5;
      case TrackDisciplineType.intervals400m:
        return 1.0;
    }
  }

  Duration get defaultTargetTime {
    switch (this) {
      case TrackDisciplineType.sprint200m:
        return const Duration(seconds: 22, milliseconds: 500);
      case TrackDisciplineType.sprint400m:
        return const Duration(seconds: 49, milliseconds: 800);
      case TrackDisciplineType.middle800m:
        return const Duration(minutes: 1, seconds: 54);
      case TrackDisciplineType.metricMile1500m:
        return const Duration(minutes: 3, seconds: 58);
      case TrackDisciplineType.endurance5000m:
        return const Duration(minutes: 15, seconds: 20);
      case TrackDisciplineType.intervals400m:
        return const Duration(seconds: 68); // 68s per interval
    }
  }
}

/// Official geometric parameters of a single lane on an Olympic 400m track
class TrackLaneGeometry {
  final int laneNumber; // 1 to 8
  final double radiusMeters; // Radius of curvature at inner kerb / line
  final double
  effectiveRadiusMeters; // Path of runner's center of mass (measured line)
  final double staggerOffsetMeters; // Starting line stagger distance in meters
  final double laneWidthMeters;

  const TrackLaneGeometry({
    required this.laneNumber,
    required this.radiusMeters,
    required this.effectiveRadiusMeters,
    required this.staggerOffsetMeters,
    this.laneWidthMeters = 1.22,
  });

  /// Standard World Athletics Technical Rule 14 lane calculations
  factory TrackLaneGeometry.forLane(int laneNumber) {
    const laneWidth = 1.22;
    // Lane 1 inner radius = 36.50m. Running line is measured at 30cm from kerb (36.80m)
    // Lanes 2-8 running line is measured 20cm from outer edge of white line
    final innerR = 36.50 + ((laneNumber - 1) * laneWidth);
    final effectiveR = laneNumber == 1 ? (innerR + 0.30) : (innerR + 0.20);

    // Stagger for 400m (two full bends = 2 * pi * delta_R)
    final stagger400 = 2.0 * math.pi * (effectiveR - 36.80);

    return TrackLaneGeometry(
      laneNumber: laneNumber,
      radiusMeters: innerR,
      effectiveRadiusMeters: effectiveR,
      staggerOffsetMeters: math.max(0.0, stagger400),
      laneWidthMeters: laneWidth,
    );
  }

  /// Centripetal acceleration a_c = v^2 / R (in m/s^2)
  double centripetalAcceleration(double speedMps) {
    return (speedMps * speedMps) / effectiveRadiusMeters;
  }

  /// Centripetal load expressed in Gs (a_c / 9.81)
  double centripetalGForce(double speedMps) {
    return centripetalAcceleration(speedMps) / 9.80665;
  }

  /// Centripetal lateral force in Newtons for runner's mass: F_c = m * v^2 / R
  double centripetalForceNewtons(double speedMps, double athleteWeightKg) {
    return athleteWeightKg * centripetalAcceleration(speedMps);
  }

  /// Theoretical curve deceleration time penalty in seconds compared to straightaway
  /// Curve penalty formula based on Greene (1985) & Kram (2000):
  /// Delta_t = k * (v^3 / R) * length
  double curvePenaltySeconds(double speedMps) {
    const k = 0.00062; // Empirical sprinting constant
    const curveLength = 115.61; // One bend
    return k *
        ((speedMps * speedMps * speedMps) / effectiveRadiusMeters) *
        curveLength;
  }
}

/// Tactical sector on the 400m track
class TrackSectorSplit {
  final int
  sectorIndex; // 1 = Curve 1, 2 = Backstretch, 3 = Curve 2, 4 = Homestretch
  final String sectorName;
  final double distanceMeters;
  final Duration splitTime;
  final double avgSpeedMps;
  final double avgSpeedKmh;
  final double centripetalGForce;
  final int anaerobicBatteryRemainingPercent;
  final String tacticalCue;

  const TrackSectorSplit({
    required this.sectorIndex,
    required this.sectorName,
    required this.distanceMeters,
    required this.splitTime,
    required this.avgSpeedMps,
    required this.avgSpeedKmh,
    required this.centripetalGForce,
    required this.anaerobicBatteryRemainingPercent,
    required this.tacticalCue,
  });

  String get formattedSplit {
    final s = splitTime.inSeconds;
    final ms = splitTime.inMilliseconds.remainder(1000) ~/ 10;
    return '$s.${ms.toString().padLeft(2, '0')}s';
  }
}

/// Complete strategy and kinematics blueprint for track races & interval reps
class TrackLapStrategyPlan {
  final TrackDisciplineType discipline;
  final int selectedLane;
  final TrackLaneGeometry laneGeometry;
  final Duration targetTime;
  final List<TrackSectorSplit> sectors;
  final double totalCurveTimePenaltySeconds;
  final double maxCentripetalGForce;
  final double averageSpeedKmh;
  final String laneAdvantageAnalysis;

  const TrackLapStrategyPlan({
    required this.discipline,
    required this.selectedLane,
    required this.laneGeometry,
    required this.targetTime,
    required this.sectors,
    required this.totalCurveTimePenaltySeconds,
    required this.maxCentripetalGForce,
    required this.averageSpeedKmh,
    required this.laneAdvantageAnalysis,
  });

  /// Generates the strategy plan for a given discipline, lane, and target time
  factory TrackLapStrategyPlan.generate({
    required TrackDisciplineType discipline,
    required int laneNumber,
    required Duration targetTime,
    double athleteWeightKg = 70.0,
  }) {
    final laneGeom = TrackLaneGeometry.forLane(laneNumber);
    final targetSeconds = targetTime.inMilliseconds / 1000.0;
    final totalDistance = discipline.distanceMeters;
    final avgSpeedMps = totalDistance / math.max(0.1, targetSeconds);
    final avgSpeedKmh = avgSpeedMps * 3.6;

    // 4 standard sectors of a 400m lap:
    // Sector 1: First Bend (0m - 115.6m)
    // Sector 2: Back Straight (115.6m - 200.0m) -> 84.4m
    // Sector 3: Second Bend (200.0m - 315.6m) -> 115.6m
    // Sector 4: Home Straight (315.6m - 400.0m) -> 84.4m
    final sectors = <TrackSectorSplit>[];

    // Speed pacing modulation across sectors (e.g. 400m sprint: fast curve 1, float backstretch, hold curve 2, grit home stretch)
    final double s1SpeedFactor = discipline == TrackDisciplineType.sprint400m
        ? 1.05
        : 1.02;
    final double s2SpeedFactor = discipline == TrackDisciplineType.sprint400m
        ? 1.02
        : 1.00;
    final double s3SpeedFactor = discipline == TrackDisciplineType.sprint400m
        ? 0.98
        : 0.99;
    final double s4SpeedFactor = discipline == TrackDisciplineType.sprint400m
        ? 0.94
        : 0.98;

    final sector1Speed = avgSpeedMps * s1SpeedFactor;
    final sector2Speed = avgSpeedMps * s2SpeedFactor;
    final sector3Speed = avgSpeedMps * s3SpeedFactor;
    final sector4Speed = avgSpeedMps * s4SpeedFactor;

    final s1Sec = (115.61 / sector1Speed);
    final s2Sec = (84.39 / sector2Speed);
    final s3Sec = (115.61 / sector3Speed);
    final s4Sec = (84.39 / sector4Speed);

    final s1G = laneGeom.centripetalGForce(sector1Speed);
    final s3G = laneGeom.centripetalGForce(sector3Speed);

    sectors.add(
      TrackSectorSplit(
        sectorIndex: 1,
        sectorName: '1. Zatáčka (Výběh)',
        distanceMeters: 115.61,
        splitTime: Duration(milliseconds: (s1Sec * 1000).round()),
        avgSpeedMps: sector1Speed,
        avgSpeedKmh: sector1Speed * 3.6,
        centripetalGForce: s1G,
        anaerobicBatteryRemainingPercent: 88,
        tacticalCue:
            'Explozivní náklon těla do oblouku. Využijte elasticitu tretry a zkrácený vnitřní krok.',
      ),
    );

    sectors.add(
      TrackSectorSplit(
        sectorIndex: 2,
        sectorName: 'Zadní rovinka (Float)',
        distanceMeters: 84.39,
        splitTime: Duration(milliseconds: (s2Sec * 1000).round()),
        avgSpeedMps: sector2Speed,
        avgSpeedKmh: sector2Speed * 3.6,
        centripetalGForce: 0.0,
        anaerobicBatteryRemainingPercent: 68,
        tacticalCue:
            'Uvolněný let (Float fáze). Žádné zbytečné zatínání ramen, maximální délka kroku v rytmu.',
      ),
    );

    sectors.add(
      TrackSectorSplit(
        sectorIndex: 3,
        sectorName: '2. Zatáčka (Laktát)',
        distanceMeters: 115.61,
        splitTime: Duration(milliseconds: (s3Sec * 1000).round()),
        avgSpeedMps: sector3Speed,
        avgSpeedKmh: sector3Speed * 3.6,
        centripetalGForce: s3G,
        anaerobicBatteryRemainingPercent: 42,
        tacticalCue:
            'Kritická zóna kumulace laktátu. Aktivní práce pažemi zabraňuje rotaci trupu a pádům do dráhy.',
      ),
    );

    sectors.add(
      TrackSectorSplit(
        sectorIndex: 4,
        sectorName: 'Cílová rovinka (Finiš)',
        distanceMeters: 84.39,
        splitTime: Duration(milliseconds: (s4Sec * 1000).round()),
        avgSpeedMps: sector4Speed,
        avgSpeedKmh: sector4Speed * 3.6,
        centripetalGForce: 0.0,
        anaerobicBatteryRemainingPercent: 12,
        tacticalCue:
            'Maximální vůle. Vysoké zvedání kolen kompenzuje svalovou ztuhlost. Finiš na šachovnici.',
      ),
    );

    final totalCurvePenalty =
        laneGeom.curvePenaltySeconds(sector1Speed) +
        laneGeom.curvePenaltySeconds(sector3Speed);

    final laneAdvantage = _getLaneAdvantageAnalysis(laneNumber);

    return TrackLapStrategyPlan(
      discipline: discipline,
      selectedLane: laneNumber,
      laneGeometry: laneGeom,
      targetTime: targetTime,
      sectors: sectors,
      totalCurveTimePenaltySeconds: totalCurvePenalty,
      maxCentripetalGForce: math.max(s1G, s3G),
      averageSpeedKmh: avgSpeedKmh,
      laneAdvantageAnalysis: laneAdvantage,
    );
  }

  static String _getLaneAdvantageAnalysis(int lane) {
    switch (lane) {
      case 1:
        return 'Dráha 1: Nejužší poloměr (R=36.5m). Nejvyšší odstředivá síla (+0.18s penalizace v zatáčkách), ale perfektní vizuální kontakt se soupeři a opora mantinelu.';
      case 2:
        return 'Dráha 2: Mírnější poloměr (R=37.7m). Vhodná pro vytrvalejší běžce s rychlým koncem.';
      case 3:
      case 4:
      case 5:
        return 'Dráhy 3–5 (Zlatý standard): Optimální kompromis mírného poloměru zatáčky a ideální startovní předsunutí. Volba světových rekordmanů.';
      case 6:
      case 7:
        return 'Dráhy 6–7: Velmi plynulý oblouk (R>42m). O 20% menší odstředivé přetížení, vyžaduje cit pro samostatné tempo bez očního kontaktu.';
      case 8:
      default:
        return 'Dráha 8: Největší poloměr (R=45.0m). Minimální ztráta rychlosti v zatáčce, ale závod běžíte „naslepo“ jako první na startovním předsazení.';
    }
  }
}
