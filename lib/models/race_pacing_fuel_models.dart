import 'dart:math' as math;

/// Predefined iconic athletic race routes with elevation topography
class RaceRoutePreset {
  final String id;
  final String name;
  final String location;
  final double distanceKm;
  final double totalElevationGainM;
  final double totalElevationLossM;
  final List<double> elevationProfileM; // Elevation at each kilometer
  final String description;

  const RaceRoutePreset({
    required this.id,
    required this.name,
    required this.location,
    required this.distanceKm,
    required this.totalElevationGainM,
    required this.totalElevationLossM,
    required this.elevationProfileM,
    required this.description,
  });

  static List<RaceRoutePreset> get defaultPresets => const [
    // 1. Prague Half Marathon (21.1 km)
    RaceRoutePreset(
      id: 'preset_prague_half',
      name: 'Generali Pražský Půlmaraton',
      location: 'Praha, Česko',
      distanceKm: 21.0975,
      totalElevationGainM: 38.0,
      totalElevationLossM: 38.0,
      elevationProfileM: [
        192,
        190,
        191,
        190,
        193,
        192,
        191,
        192,
        194,
        193,
        191,
        190,
        192,
        195,
        193,
        192,
        191,
        192,
        193,
        191,
        192,
        192,
      ],
      description:
          'Rychlá rovinatá trať podél Vltavy a historického centra. Ideální pro osobní rekordy.',
    ),

    // 2. Prague Marathon (42.2 km)
    RaceRoutePreset(
      id: 'preset_prague_full',
      name: 'Volkswagen Pražský Maraton',
      location: 'Praha, Česko',
      distanceKm: 42.195,
      totalElevationGainM: 92.0,
      totalElevationLossM: 92.0,
      elevationProfileM: [
        192,
        190,
        191,
        190,
        193,
        195,
        192,
        190,
        192,
        194,
        191,
        190,
        192,
        196,
        194,
        192,
        190,
        192,
        193,
        191,
        192,
        194,
        190,
        192,
        195,
        193,
        191,
        190,
        192,
        194,
        191,
        192,
        195,
        193,
        190,
        192,
        194,
        192,
        191,
        190,
        192,
        193,
        192,
      ],
      description:
          'Královská distance přes Karlův most a nábřeží s mírnými vlnkami na mostech.',
    ),

    // 3. Běchovice - Praha (10 km historic race)
    RaceRoutePreset(
      id: 'preset_bechovice_10k',
      name: 'Běchovice–Praha (Nejstarší silniční závod)',
      location: 'Běchovice - Žižkov',
      distanceKm: 10.0,
      totalElevationGainM: 78.0,
      totalElevationLossM: 45.0,
      elevationProfileM: [
        250,
        245,
        238,
        230,
        225,
        220,
        222,
        252,
        265,
        270,
        268,
      ],
      description:
          'Klesavý začátek, následovaný legendárním stoupáním na Hrdlořezy kolem 7. kilometru.',
    ),

    // 4. Stromovka Royal 5K Blast
    RaceRoutePreset(
      id: 'preset_stromovka_5k',
      name: 'Stromovka Royal 5K Blast',
      location: 'Praha 7 - Stromovka',
      distanceKm: 5.0,
      totalElevationGainM: 6.0,
      totalElevationLossM: 6.0,
      elevationProfileM: [195, 194, 196, 195, 194, 195],
      description:
          'Dokonale hladký asfaltový okruh bez stoupání. Absolutní test maximální rychlosti.',
    ),
  ];
}

/// Nutrition energy station recommendation
class FuelStationPlan {
  final int km;
  final Duration estimatedTime;
  final String gelType; // 'Isotonic Maltodextrin', 'Caffeine Boost +80mg', etc.
  final int carbsGrams;
  final int fluidMl;
  final int sodiumMg;
  final String tacticalNote;

  const FuelStationPlan({
    required this.km,
    required this.estimatedTime,
    required this.gelType,
    required this.carbsGrams,
    required this.fluidMl,
    required this.sodiumMg,
    required this.tacticalNote,
  });
}

/// Comprehensive carbohydrate, hydration and glycogen energetic model
class RaceEnergyMatrix {
  final double totalCaloriesKcal;
  final double totalCarbsBurnedGrams;
  final double carbBurnRatePerHour;
  final double totalFatBurnedGrams;
  final double totalFluidLossMl;
  final double fluidIntakeRecommendedMl;
  final double sodiumLossMg;
  final List<FuelStationPlan> fuelingSchedule;
  final bool isWallRiskDetected; // Glycogen exhaustion threshold warning

  const RaceEnergyMatrix({
    required this.totalCaloriesKcal,
    required this.totalCarbsBurnedGrams,
    required this.carbBurnRatePerHour,
    required this.totalFatBurnedGrams,
    required this.totalFluidLossMl,
    required this.fluidIntakeRecommendedMl,
    required this.sodiumLossMg,
    required this.fuelingSchedule,
    required this.isWallRiskDetected,
  });

  /// Calculates the complete energetic matrix based on runner parameters and race target
  factory RaceEnergyMatrix.calculate({
    required double raceDistanceKm,
    required Duration targetTime,
    required double runnerWeightKg,
    double ambientTempCelsius = 16.0,
  }) {
    final hours = targetTime.inSeconds / 3600.0;
    final avgSpeedKmh = raceDistanceKm / math.max(0.1, hours);

    // Running energy cost: ~1.04 kcal / kg / km
    final totalCalories = 1.04 * runnerWeightKg * raceDistanceKm;

    // Fuel substrate partition (Carbs vs. Fat):
    // Faster pace -> higher % of carbohydrate oxidation
    double carbFraction;
    if (avgSpeedKmh >= 15.0) {
      carbFraction = 0.90; // High VO2max intensity
    } else if (avgSpeedKmh >= 12.0) {
      carbFraction = 0.82; // Threshold / Tempo
    } else if (avgSpeedKmh >= 10.0) {
      carbFraction = 0.70; // Aerobic endurance
    } else {
      carbFraction = 0.58; // Base aerobic
    }

    final carbCalories = totalCalories * carbFraction;
    final fatCalories = totalCalories * (1.0 - carbFraction);

    final totalCarbsGrams = carbCalories / 4.1; // 4.1 kcal per gram of carb
    final totalFatGrams = fatCalories / 9.3; // 9.3 kcal per gram of fat
    final carbBurnPerHour = totalCarbsGrams / math.max(0.2, hours);

    // Sweat rate based on weight, pace, and temperature (~0.7 to 1.3 L/hr)
    final tempFactor = 1.0 + ((ambientTempCelsius - 15.0) * 0.025);
    final sweatRateLph = (0.75 + (runnerWeightKg * 0.005)) * tempFactor;
    final totalFluidLoss = sweatRateLph * hours * 1000.0;
    final fluidIntake = totalFluidLoss * 0.75; // Recommended replenishment rate
    final sodiumLoss =
        hours * 650.0 * tempFactor; // ~650 mg/hr average sodium loss

    // Standard human glycogen reserve: ~450g (liver + muscle).
    // If carbohydrate demand > 380g and not adequately replenished, "The Wall" risk is HIGH!
    final isWallRisk = raceDistanceKm >= 30.0 && totalCarbsGrams > 380.0;

    // Build intelligent fueling station schedule
    final schedule = <FuelStationPlan>[];
    final secPerKm = targetTime.inSeconds / raceDistanceKm;

    if (raceDistanceKm >= 10.0) {
      final stationIntervalKm = raceDistanceKm >= 40.0
          ? 6
          : (raceDistanceKm >= 20.0 ? 5 : 4);
      final totalStations = (raceDistanceKm / stationIntervalKm).floor();

      for (int i = 1; i <= totalStations; i++) {
        final km = i * stationIntervalKm;
        if (km >= raceDistanceKm) break;

        final splitSec = (km * secPerKm).round();
        final stationTime = Duration(seconds: splitSec);

        // Caffeine boost on the final 25% of race distance
        final isLateRace = km >= (raceDistanceKm * 0.65);
        final gelName = isLateRace
            ? 'Kofeinový hydrogel (+75 mg)'
            : (i == 1
                  ? 'Isotonický sacharidový gel (25g)'
                  : 'Maltodextrin + Fruktóza 1:0.8');

        schedule.add(
          FuelStationPlan(
            km: km,
            estimatedTime: stationTime,
            gelType: gelName,
            carbsGrams: 25,
            fluidMl: 150,
            sodiumMg: 120,
            tacticalNote: isLateRace
                ? 'Kofein pro stimulaci CNS a oddálení svalové únavy v závěrečném segmentu.'
                : 'Užijte ještě před pocitem žízně pro udržení stabilní glykémie.',
          ),
        );
      }
    }

    return RaceEnergyMatrix(
      totalCaloriesKcal: totalCalories,
      totalCarbsBurnedGrams: totalCarbsGrams,
      carbBurnRatePerHour: carbBurnPerHour,
      totalFatBurnedGrams: totalFatGrams,
      totalFluidLossMl: totalFluidLoss,
      fluidIntakeRecommendedMl: fluidIntake,
      sodiumLossMg: sodiumLoss,
      fuelingSchedule: schedule,
      isWallRiskDetected: isWallRisk,
    );
  }
}
