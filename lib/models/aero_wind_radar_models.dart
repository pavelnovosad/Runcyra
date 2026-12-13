import 'dart:math' as math;

import 'race_pacing_fuel_models.dart';

/// Ambient atmospheric and wind vector conditions
class WindWeatherConditions {
  final double windSpeedMps; // Wind speed in meters per second (m/s)
  final double windDirectionDegrees; // Azimuth 0-360° (where wind blows FROM)
  final double gustSpeedMps; // Gust velocity in m/s
  final double temperatureCelsius;
  final double barometricPressureHpa;
  final double relativeHumidityPercent;

  const WindWeatherConditions({
    required this.windSpeedMps,
    required this.windDirectionDegrees,
    required this.gustSpeedMps,
    required this.temperatureCelsius,
    required this.barometricPressureHpa,
    required this.relativeHumidityPercent,
  });

  /// Wind speed in km/h
  double get windSpeedKmh => windSpeedMps * 3.6;

  /// Wind gust speed in km/h
  double get gustSpeedKmh => gustSpeedMps * 3.6;

  /// Cardinal direction string (S, SV, V, JV, J, JZ, Z, SZ)
  String get cardinalDirection {
    final d = (windDirectionDegrees % 360 + 360) % 360;
    if (d >= 337.5 || d < 22.5) return 'S (Severní)';
    if (d < 67.5) return 'SV (Severovýchodní)';
    if (d < 112.5) return 'V (Východní)';
    if (d < 157.5) return 'JV (Jihovýchodní)';
    if (d < 202.5) return 'J (Jižní)';
    if (d < 247.5) return 'JZ (Jihozápadní)';
    if (d < 292.5) return 'Z (Západní)';
    return 'SZ (Severozápadní)';
  }

  /// Beaufort wind scale index (0 - 12)
  int get beaufortNumber {
    final v = windSpeedMps;
    if (v < 0.3) return 0;
    if (v < 1.6) return 1;
    if (v < 3.4) return 2;
    if (v < 5.5) return 3;
    if (v < 8.0) return 4;
    if (v < 10.8) return 5;
    if (v < 13.9) return 6;
    if (v < 17.2) return 7;
    return 8;
  }

  /// Beaufort wind description in Czech
  String get beaufortDescription {
    switch (beaufortNumber) {
      case 0:
        return 'Bezvětří (ideální podmínky)';
      case 1:
        return 'Větřík (téměř neznatelný)';
      case 2:
        return 'Slabý vítr (cítit na tváři)';
      case 3:
        return 'Mírný vítr (listí se chvěje)';
      case 4:
        return 'Dosti čerstvý vítr (víří prach)';
      case 5:
        return 'Čerstvý vítr (hýbe větvemi)';
      case 6:
        return 'Silný vítr (značný odpor běhu)';
      case 7:
        return 'Prudký vítr (těžké běžet)';
      default:
        return 'Bouřlivý vítr / Vichřice';
    }
  }

  /// Physical air density calculation rho (kg/m^3) based on temperature and pressure
  /// Standard sea level air density at 15°C is ~1.225 kg/m^3
  double get airDensityKgM3 {
    final kelvin = temperatureCelsius + 273.15;
    final pressurePa = barometricPressureHpa * 100.0;
    // Dry air gas constant R = 287.058 J/(kg·K)
    const rDry = 287.058;
    return pressurePa / (rDry * math.max(200.0, kelvin));
  }
}

/// Weather simulation presets for quick realistic scenarios
class WeatherSimulationPreset {
  final String id;
  final String name;
  final String subtitle;
  final double windSpeedMps;
  final double windDirectionDegrees;
  final double temperatureC;

  const WeatherSimulationPreset({
    required this.id,
    required this.name,
    required this.subtitle,
    required this.windSpeedMps,
    required this.windDirectionDegrees,
    this.temperatureC = 16.0,
  });

  static const List<WeatherSimulationPreset> defaults = [
    WeatherSimulationPreset(
      id: 'calm',
      name: 'Klidno',
      subtitle: '1.2 m/s • Ideální pro PB',
      windSpeedMps: 1.2,
      windDirectionDegrees: 180.0,
      temperatureC: 15.0,
    ),
    WeatherSimulationPreset(
      id: 'spring_breeze',
      name: 'Pražský vánek',
      subtitle: '4.2 m/s SZ • Typické jarní podmínky',
      windSpeedMps: 4.2,
      windDirectionDegrees: 315.0,
      temperatureC: 16.0,
    ),
    WeatherSimulationPreset(
      id: 'moderate_headwind',
      name: 'Silný protivítr',
      subtitle: '6.8 m/s JZ • Náročný odpor na nábřeží',
      windSpeedMps: 6.8,
      windDirectionDegrees: 215.0,
      temperatureC: 13.0,
    ),
    WeatherSimulationPreset(
      id: 'stormy_gusts',
      name: 'Extrémní poryvy',
      subtitle: '11.2 m/s Z • Test taktiky a závětří',
      windSpeedMps: 11.2,
      windDirectionDegrees: 275.0,
      temperatureC: 10.0,
    ),
  ];
}

/// Athlete frontal aerodynamic drag profile (CdA)
class AthleteAeroProfile {
  final String id;
  final String name;
  final double cdA; // Effective frontal drag area in m^2
  final String description;

  const AthleteAeroProfile({
    required this.id,
    required this.name,
    required this.cdA,
    required this.description,
  });

  static const List<AthleteAeroProfile> defaults = [
    AthleteAeroProfile(
      id: 'elite',
      name: 'Elitní aero (0.21 m²)',
      cdA: 0.21,
      description: 'Přiléhavá závodní kombinéza, kompaktní postava',
    ),
    AthleteAeroProfile(
      id: 'standard',
      name: 'Standardní (0.24 m²)',
      cdA: 0.24,
      description: 'Klasický silniční dres a vzpřímený postoj',
    ),
    AthleteAeroProfile(
      id: 'tall',
      name: 'Vyšší postava (0.28 m²)',
      cdA: 0.28,
      description: 'Běžec nad 185 cm nebo volnější závodní oblečení',
    ),
  ];
}

/// Category of AI aerodynamic strategic directive
enum AiAeroInsightCategory {
  headwindWarning,
  draftingOpportunity,
  tailwindBoost,
  crosswindStability,
  gearAndPosture,
}

/// AI-generated actionable race tactical aerodynamic insight
class AiAeroStrategyInsight {
  final String id;
  final String title;
  final String description;
  final AiAeroInsightCategory category;
  final int? startKm;
  final int? endKm;
  final double? timeImpactSeconds;
  final double? powerWatts;
  final String actionTip;

  const AiAeroStrategyInsight({
    required this.id,
    required this.title,
    required this.description,
    required this.category,
    this.startKm,
    this.endKm,
    this.timeImpactSeconds,
    this.powerWatts,
    required this.actionTip,
  });
}

/// Aerodynamic vector decomposition for a single kilometer of the race course
class SegmentAeroVector {
  final int kmNumber;
  final double courseHeadingDegrees; // Direction athlete travels (0-360°)
  final double
  relativeWindAngleDegrees; // Angle between wind and running vector (0-180°)
  final double
  headwindComponentMps; // Positive = headwind (drag), negative = tailwind (push)
  final double crosswindComponentMps; // Lateral wind shear
  final double
  timeDeltaSeconds; // Seconds lost (+) or gained (-) on this kilometer
  final double
  aeroDragPowerWatts; // Mechanical power needed to overcome air resistance
  final double
  draftingSavingsWatts; // Watts saved by sheltering behind other runners
  final double
  apparentAirspeedMps; // Real airspeed felt by runner considering own velocity
  final double yawAngleDegrees; // Effective aerodynamic attack angle
  final double
  recommendedPaceOffsetSeconds; // Optimal physiological pacing delta (s/km)
  final double carbsSavedGrams; // Estimated carbohydrate sparing by drafting
  final String
  aiTacticalRecommendation; // AI tactical directive for this specific segment

  const SegmentAeroVector({
    required this.kmNumber,
    required this.courseHeadingDegrees,
    required this.relativeWindAngleDegrees,
    required this.headwindComponentMps,
    required this.crosswindComponentMps,
    required this.timeDeltaSeconds,
    required this.aeroDragPowerWatts,
    required this.draftingSavingsWatts,
    this.apparentAirspeedMps = 0.0,
    this.yawAngleDegrees = 0.0,
    this.recommendedPaceOffsetSeconds = 0.0,
    this.carbsSavedGrams = 0.0,
    this.aiTacticalRecommendation = '',
  });

  /// True if segment is predominantly a headwind
  bool get isHeadwind => headwindComponentMps > 0.5;

  /// True if segment is predominantly a tailwind
  bool get isTailwind => headwindComponentMps < -0.5;

  /// True if significant crosswind (>2.5 m/s)
  bool get isCrosswindSignificant => crosswindComponentMps.abs() > 2.5;

  String get tacticalStatusLabel {
    if (headwindComponentMps > 3.0) return 'Silný protivítr (Schovat se)';
    if (headwindComponentMps > 0.5) return 'Mírný protivítr';
    if (headwindComponentMps < -2.0) return 'Příznivý vítr v zádech';
    if (headwindComponentMps < -0.5) return 'Mírná podpora v zádech';
    return 'Boční vítr / Závětří';
  }
}

/// Complete aerodynamic and meteorological race course evaluation
class AeroCourseAnalysis {
  final RaceRoutePreset preset;
  final WindWeatherConditions conditions;
  final Duration targetTime;
  final List<SegmentAeroVector> segments;
  final double totalNetTimePenaltySeconds; // Total net race time lost/gained
  final double maxHeadwindMps;
  final int headwindKilometersCount;
  final int tailwindKilometersCount;
  final double avgAeroWatts;
  final double avgDraftingSavingsWatts;
  final List<AiAeroStrategyInsight> aiStrategicInsights;
  final double totalDraftingTimeSavedSeconds;
  final double totalCarbsSavedGrams;
  final double athleteCdA;
  final double athleteWeightKg;

  const AeroCourseAnalysis({
    required this.preset,
    required this.conditions,
    required this.targetTime,
    required this.segments,
    required this.totalNetTimePenaltySeconds,
    required this.maxHeadwindMps,
    required this.headwindKilometersCount,
    required this.tailwindKilometersCount,
    required this.avgAeroWatts,
    required this.avgDraftingSavingsWatts,
    this.aiStrategicInsights = const [],
    this.totalDraftingTimeSavedSeconds = 0.0,
    this.totalCarbsSavedGrams = 0.0,
    this.athleteCdA = 0.24,
    this.athleteWeightKg = 70.0,
  });

  /// Generates the complete aerodynamic course analysis
  factory AeroCourseAnalysis.evaluate({
    required RaceRoutePreset preset,
    required WindWeatherConditions conditions,
    required Duration targetTime,
    double athleteCdA =
        0.24, // Typical runner effective frontal drag area (m^2)
    double athleteWeightKg = 70.0,
  }) {
    final segments = <SegmentAeroVector>[];
    final totalKm = preset.distanceKm.ceil();
    final avgSpeedMps =
        (preset.distanceKm * 1000.0) / math.max(1, targetTime.inSeconds);
    final rho = conditions.airDensityKgM3;

    final baseHeading = _getBaseCourseHeading(preset.id);

    double totalNetTime = 0.0;
    double maxHw = 0.0;
    int headwindCount = 0;
    int tailwindCount = 0;
    double sumAeroWatts = 0.0;
    double sumDraftingWatts = 0.0;
    double sumDraftingTimeSaved = 0.0;
    double sumCarbsSaved = 0.0;

    for (int km = 1; km <= totalKm; km++) {
      // Natural course turns per km (+/- 38° sinusoid)
      final turnAngle = math.sin((km * 0.8)) * 38.0;
      final courseHeading = (baseHeading + turnAngle + 360) % 360;

      // Wind direction is where wind comes from.
      // Wind blowing TOWARD is windDirection + 180.
      final windTowards = (conditions.windDirectionDegrees + 180) % 360;
      final diffAngleRad = ((courseHeading - windTowards) * (math.pi / 180.0));

      // Headwind opposes runner:
      final headwindMps = -conditions.windSpeedMps * math.cos(diffAngleRad);
      final crosswindMps = conditions.windSpeedMps * math.sin(diffAngleRad);

      final relAngleDeg =
          ((courseHeading - conditions.windDirectionDegrees).abs() % 360);
      final apparentAngleDeg = relAngleDeg > 180
          ? 360 - relAngleDeg
          : relAngleDeg;

      // Apparent vector calculation taking runner forward motion into account
      final runnerVx =
          avgSpeedMps * math.sin(courseHeading * (math.pi / 180.0));
      final runnerVy =
          avgSpeedMps * math.cos(courseHeading * (math.pi / 180.0));
      final windVx =
          conditions.windSpeedMps * math.sin(windTowards * (math.pi / 180.0));
      final windVy =
          conditions.windSpeedMps * math.cos(windTowards * (math.pi / 180.0));
      final appVx = windVx - runnerVx;
      final appVy = windVy - runnerVy;
      final apparentAirspeed = math.sqrt(appVx * appVx + appVy * appVy);

      // Yaw angle relative to runner course heading
      final apparentHeading =
          (math.atan2(appVx, appVy) * (180.0 / math.pi) + 360.0) % 360.0;
      final yawDiff = (apparentHeading - courseHeading).abs() % 360.0;
      final yawAngle = yawDiff > 180.0 ? 360.0 - yawDiff : yawDiff;

      // Aerodynamic drag force: Fd = 0.5 * rho * CdA * v_air^2
      final dragForceNewtons =
          0.5 * rho * athleteCdA * (apparentAirspeed * apparentAirspeed);
      final dragPowerWatts = dragForceNewtons * avgSpeedMps;

      // Baseline drag force in calm air:
      final calmForce = 0.5 * rho * athleteCdA * (avgSpeedMps * avgSpeedMps);
      final deltaForce = dragForceNewtons - calmForce;

      double timeDeltaSeconds;
      if (deltaForce >= 0) {
        timeDeltaSeconds = deltaForce * 0.082; // Headwind drag penalty
      } else {
        timeDeltaSeconds = deltaForce * 0.052; // Tailwind assistance
      }

      // Drafting shelter savings (~65% reduction in extra drag power)
      final draftingSavedWatts = headwindMps > 0
          ? (dragPowerWatts - (calmForce * avgSpeedMps)) * 0.65
          : 0.0;
      final draftingTimeSaved = headwindMps > 0 ? timeDeltaSeconds * 0.65 : 0.0;

      // Metabolic carbohydrate sparing: ~0.04g CHO per Watt-minute
      final kmDurationMinutes = (1000.0 / avgSpeedMps) / 60.0;
      final carbsSaved = draftingSavedWatts * 0.038 * kmDurationMinutes;

      // Recommended physiological pacing offset (s/km):
      // In headwind, ease off by +0.7 * timeDelta to prevent premature lactate spikes
      // In tailwind, push by -0.6 * timeDelta for free time gain
      final recommendedPaceOffset = deltaForce >= 0
          ? timeDeltaSeconds * 0.72
          : timeDeltaSeconds * 0.60;

      // Segment AI tactical recommendation string
      String aiAdvice;
      if (headwindMps > 3.0) {
        aiAdvice =
            'Silný protivítr (${headwindMps.toStringAsFixed(1)} m/s). Skryj se v balíku 0.8–1 m za běžce. Ušetříš ${draftingSavedWatts.round()} W a zamezíš zakyselení.';
      } else if (headwindMps > 0.5) {
        aiAdvice =
            'Mírný protivítr. Udržuj stabilní kadenci, nezvyšuj úsilí. Doporučené tempo: +${recommendedPaceOffset.toStringAsFixed(1)} s/km.';
      } else if (headwindMps < -2.0) {
        aiAdvice =
            'Příznivý vítr v zádech (${(-headwindMps).toStringAsFixed(1)} m/s). Využij lehkost kroku a zrychli o ${(-recommendedPaceOffset).toStringAsFixed(1)} s/km bez nárůstu tepů.';
      } else if (headwindMps < -0.5) {
        aiAdvice =
            'Mírná podpora v zádech. Uvolni ramena a drž plánované tempo.';
      } else if (crosswindMps.abs() > 2.5) {
        aiAdvice =
            'Boční poryv (${crosswindMps.abs().toStringAsFixed(1)} m/s). Zkrať krok o 3 cm pro stabilitu pánve a drž stopu při kraji.';
      } else {
        aiAdvice =
            'Závětří a neutrální vítr. Zaměř se na ekonomický dechový rytmus.';
      }

      totalNetTime += timeDeltaSeconds;
      if (headwindMps > maxHw) maxHw = headwindMps;
      if (headwindMps > 0.5) headwindCount++;
      if (headwindMps < -0.5) tailwindCount++;
      sumAeroWatts += dragPowerWatts;
      sumDraftingWatts += draftingSavedWatts;
      sumDraftingTimeSaved += draftingTimeSaved;
      sumCarbsSaved += carbsSaved;

      segments.add(
        SegmentAeroVector(
          kmNumber: km,
          courseHeadingDegrees: courseHeading,
          relativeWindAngleDegrees: apparentAngleDeg,
          headwindComponentMps: headwindMps,
          crosswindComponentMps: crosswindMps,
          timeDeltaSeconds: timeDeltaSeconds,
          aeroDragPowerWatts: dragPowerWatts,
          draftingSavingsWatts: draftingSavedWatts,
          apparentAirspeedMps: apparentAirspeed,
          yawAngleDegrees: yawAngle,
          recommendedPaceOffsetSeconds: recommendedPaceOffset,
          carbsSavedGrams: carbsSaved,
          aiTacticalRecommendation: aiAdvice,
        ),
      );
    }

    // Generate comprehensive AI strategic insights
    final aiInsights = _generateStrategicAiInsights(
      segments: segments,
      conditions: conditions,
      avgSpeedMps: avgSpeedMps,
      athleteCdA: athleteCdA,
    );

    return AeroCourseAnalysis(
      preset: preset,
      conditions: conditions,
      targetTime: targetTime,
      segments: segments,
      totalNetTimePenaltySeconds: totalNetTime,
      maxHeadwindMps: maxHw,
      headwindKilometersCount: headwindCount,
      tailwindKilometersCount: tailwindCount,
      avgAeroWatts: sumAeroWatts / math.max(1, segments.length),
      avgDraftingSavingsWatts: sumDraftingWatts / math.max(1, segments.length),
      aiStrategicInsights: aiInsights,
      totalDraftingTimeSavedSeconds: sumDraftingTimeSaved,
      totalCarbsSavedGrams: sumCarbsSaved,
      athleteCdA: athleteCdA,
      athleteWeightKg: athleteWeightKg,
    );
  }

  static List<AiAeroStrategyInsight> _generateStrategicAiInsights({
    required List<SegmentAeroVector> segments,
    required WindWeatherConditions conditions,
    required double avgSpeedMps,
    required double athleteCdA,
  }) {
    final insights = <AiAeroStrategyInsight>[];

    // 1. Identify primary headwind zone
    int? hwStart;
    int? hwEnd;
    double hwMax = 0.0;
    double hwTotalWatts = 0.0;

    for (final s in segments) {
      if (s.isHeadwind) {
        hwStart ??= s.kmNumber;
        hwEnd = s.kmNumber;
        if (s.headwindComponentMps > hwMax) hwMax = s.headwindComponentMps;
        hwTotalWatts += s.draftingSavingsWatts;
      }
    }

    if (hwStart != null && hwEnd != null && hwMax > 1.2) {
      insights.add(
        AiAeroStrategyInsight(
          id: 'headwind_primary',
          title: 'Zóna protivětru (KM $hwStart–$hwEnd)',
          description:
              'Protivítr dosahuje až ${hwMax.toStringAsFixed(1)} m/s (${(hwMax * 3.6).round()} km/h). '
              'Tato pasáž způsobí největší metabolickou zátěž trati.',
          category: AiAeroInsightCategory.headwindWarning,
          startKm: hwStart,
          endKm: hwEnd,
          timeImpactSeconds: (hwEnd - hwStart + 1) * 3.2,
          powerWatts: hwTotalWatts / math.max(1, (hwEnd - hwStart + 1)),
          actionTip:
              'Nezvyšuj úsilí pro udržení tempa. Zpomal o 3–5 s/km a drž tepovou zónu 3. '
              'Ušetřenou energii využiješ v závěrečném větru v zádech.',
        ),
      );

      // Drafting tactic
      insights.add(
        AiAeroStrategyInsight(
          id: 'drafting_advice',
          title: 'Taktika balíku & závětří',
          description:
              'Běh 0.8–1.0 m za skupinou běžců sníží aerodynamický odpor o 55–65%. '
              'Ušetříš v průměru ${(hwTotalWatts / math.max(1, (hwEnd - hwStart + 1))).round()} W.',
          category: AiAeroInsightCategory.draftingOpportunity,
          startKm: hwStart,
          endKm: hwEnd,
          powerWatts: hwTotalWatts / math.max(1, (hwEnd - hwStart + 1)),
          actionTip:
              'Při nájezdu na větrný úsek si najdi vodiče nebo skupinku se stejným tempem. '
              'Nevystupuj do čela balíku předčasně.',
        ),
      );
    }

    // 2. Identify tailwind boost zone
    int? twStart;
    int? twEnd;
    double twMax = 0.0;

    for (final s in segments) {
      if (s.isTailwind) {
        twStart ??= s.kmNumber;
        twEnd = s.kmNumber;
        if (s.headwindComponentMps.abs() > twMax) {
          twMax = s.headwindComponentMps.abs();
        }
      }
    }

    if (twStart != null && twEnd != null && twMax > 1.0) {
      insights.add(
        AiAeroStrategyInsight(
          id: 'tailwind_boost',
          title: 'Akcelerační zóna v zádech (KM $twStart–$twEnd)',
          description:
              'Vítr v zádech až ${twMax.toStringAsFixed(1)} m/s poskytuje přirozenou asistenci '
              'a snižuje potřebný mechanický výkon na kilometr.',
          category: AiAeroInsightCategory.tailwindBoost,
          startKm: twStart,
          endKm: twEnd,
          timeImpactSeconds: -(twEnd - twStart + 1) * 2.4,
          actionTip:
              'Prodloužením kroku a zvýšením kadence o 2–3 spm získej 2–4 s/km k dobru '
              'bez rizika zakyselení nohou.',
        ),
      );
    }

    // 3. Crosswind stability
    final crosswindCount = segments
        .where((s) => s.isCrosswindSignificant)
        .length;
    if (crosswindCount > 2) {
      insights.add(
        AiAeroStrategyInsight(
          id: 'crosswind_stability',
          title: 'Boční větrný střih ($crosswindCount km)',
          description:
              'Boční vítr vytváří asymetrický rotační moment na trup a unavuje šikmé břišní svaly a kotníky.',
          category: AiAeroInsightCategory.crosswindStability,
          actionTip:
              'Drž se v závětří na kraji silnice (podél budov či stromů) a mírně rozšiř bázi dopadu.',
        ),
      );
    }

    // 4. Aero Gear & Equipment recommendation
    final potentialGearSavingsSec = (segments.length * 1.1).round();
    insights.add(
      AiAeroStrategyInsight(
        id: 'gear_optimization',
        title: 'Aerodynamika výbavy & oblečení (CdA)',
        description:
            'Při závodní rychlosti ${(avgSpeedMps * 3.6).toStringAsFixed(1)} km/h ušetří přiléhavý závodní singl '
            'až 0.015 m² CdA, což odpovídá zisku ~$potentialGearSavingsSec sekund na celé trati.',
        category: AiAeroInsightCategory.gearAndPosture,
        timeImpactSeconds: -potentialGearSavingsSec.toDouble(),
        actionTip:
            'Vyhni se volně vlajícímu oblečení a zbytečným kapsičkám. '
            'V protivětru udržuj mírný náklon trupu (6–8°) směrem k těžišti.',
      ),
    );

    return insights;
  }

  static double _getBaseCourseHeading(String presetId) {
    switch (presetId) {
      case 'preset_bechovice_10k':
        return 270.0; // Heading West toward Žižkov
      case 'preset_stromovka_5k':
        return 120.0; // Stromovka park circular loop
      case 'preset_prague_half':
      case 'preset_prague_full':
      default:
        return 185.0; // Running South / North along the Vltava river axis
    }
  }
}
