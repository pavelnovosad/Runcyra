import 'dart:math' as math;

/// Heat stress risk category based on NOAA Heat Index calculation
enum HeatIndexRisk { normal, caution, extremeCaution, danger }

extension HeatIndexRiskX on HeatIndexRisk {
  String get label {
    switch (this) {
      case HeatIndexRisk.normal:
        return 'Normal';
      case HeatIndexRisk.caution:
        return 'Caution';
      case HeatIndexRisk.extremeCaution:
        return 'Extreme Caution';
      case HeatIndexRisk.danger:
        return 'High Danger';
    }
  }

  String get guidance {
    switch (this) {
      case HeatIndexRisk.normal:
        return 'Standard hydration. Drink to thirst with base electrolytes.';
      case HeatIndexRisk.caution:
        return 'Elevated perspiration. Add sodium to all fluid intake.';
      case HeatIndexRisk.extremeCaution:
        return 'Substantial thermal strain. Pre-cool, sip every 15 min, reduce target pace by 3-5%.';
      case HeatIndexRisk.danger:
        return 'Severe heat stress. Prioritize ice slush, high sodium, and monitor heart rate decoupling.';
    }
  }
}

/// Comprehensive hydration and electrolyte plan for an activity
class HydrationPlan {
  final double sweatRateMlPerHour;
  final double totalFluidRequiredMl;
  final double sodiumLossMgPerHour;
  final double totalSodiumLossMg;
  final int drinkingIntervalMinutes;
  final double sipVolumeMl;
  final double carbsPerHourGrams;
  final HeatIndexRisk heatRisk;
  final double effectiveTemperatureC;
  final List<String> actionableTips;

  const HydrationPlan({
    required this.sweatRateMlPerHour,
    required this.totalFluidRequiredMl,
    required this.sodiumLossMgPerHour,
    required this.totalSodiumLossMg,
    required this.drinkingIntervalMinutes,
    required this.sipVolumeMl,
    required this.carbsPerHourGrams,
    required this.heatRisk,
    required this.effectiveTemperatureC,
    required this.actionableTips,
  });

  Map<String, dynamic> toJson() => {
    'sweatRateMlPerHour': sweatRateMlPerHour,
    'totalFluidRequiredMl': totalFluidRequiredMl,
    'sodiumLossMgPerHour': sodiumLossMgPerHour,
    'totalSodiumLossMg': totalSodiumLossMg,
    'drinkingIntervalMinutes': drinkingIntervalMinutes,
    'sipVolumeMl': sipVolumeMl,
    'carbsPerHourGrams': carbsPerHourGrams,
    'heatRisk': heatRisk.name,
    'effectiveTemperatureC': effectiveTemperatureC,
    'actionableTips': actionableTips,
  };
}

/// Pre-race carbohydrate loading plan based on distance and runner weight
class CarbLoadingPlan {
  final double targetDistanceKm;
  final int loadingDurationDays;
  final double dailyCarbsGrams;
  final double carbsPerKgBodyWeight;
  final List<String> recommendedSources;
  final List<String> strategicReminders;

  const CarbLoadingPlan({
    required this.targetDistanceKm,
    required this.loadingDurationDays,
    required this.dailyCarbsGrams,
    required this.carbsPerKgBodyWeight,
    required this.recommendedSources,
    required this.strategicReminders,
  });
}

/// High-performance sports hydration and nutrition calculation service.
///
/// Implements American College of Sports Medicine (ACSM) and International
/// Society of Sports Nutrition (ISSN) guidelines for endurance athletes.
class SmartHydrationService {
  const SmartHydrationService();

  /// Calculates heat index from ambient temperature (°C) and relative humidity (0-100%).
  double calculateHeatIndex(
    double temperatureC,
    double relativeHumidityPercent,
  ) {
    if (temperatureC < 20.0) {
      return temperatureC;
    }

    final t = (temperatureC * 9 / 5) + 32; // Fahrenheit
    final r = relativeHumidityPercent.clamp(0.0, 100.0);

    // Rothfusz regression equation for heat index
    double hi =
        -42.379 +
        2.04901523 * t +
        10.14333127 * r -
        0.22475541 * t * r -
        0.00683783 * t * t -
        0.05481717 * r * r +
        0.00122874 * t * t * r +
        0.00085282 * t * r * r -
        0.00000199 * t * t * r * r;

    // Convert back to Celsius
    return ((hi - 32) * 5 / 9).clamp(temperatureC, 65.0);
  }

  /// Categorizes thermal environmental stress
  HeatIndexRisk classifyHeatRisk(double heatIndexC) {
    if (heatIndexC >= 38.0) return HeatIndexRisk.danger;
    if (heatIndexC >= 32.0) return HeatIndexRisk.extremeCaution;
    if (heatIndexC >= 27.0) return HeatIndexRisk.caution;
    return HeatIndexRisk.normal;
  }

  /// Computes personalized hydration, sodium, and carbohydrate plan
  HydrationPlan calculateHydrationPlan({
    required double bodyWeightKg,
    required Duration estimatedDuration,
    required double averageSpeedKmh,
    double ambientTemperatureC = 20.0,
    double relativeHumidityPercent = 50.0,
    bool isSunny = false,
  }) {
    final weight = bodyWeightKg.clamp(35.0, 140.0);
    final hours = math.max(0.1, estimatedDuration.inSeconds / 3600.0);

    // 1. Environmental thermal adjustment
    double effectiveTemp = calculateHeatIndex(
      ambientTemperatureC,
      relativeHumidityPercent,
    );
    if (isSunny) effectiveTemp += 2.5; // Solar radiation thermal factor

    final heatRisk = classifyHeatRisk(effectiveTemp);

    // 2. Base sweat rate estimation (ACSM empirical running model)
    // Baseline: ~8-12 ml/kg/hr depending on running speed
    final speedFactor = (averageSpeedKmh / 10.0).clamp(0.7, 1.8);
    double baseSweatRate = weight * 10.5 * speedFactor;

    // Thermal multiplier: each degree above 18°C adds ~3.2% perspiration
    if (effectiveTemp > 18.0) {
      final excessHeat = effectiveTemp - 18.0;
      baseSweatRate *= (1.0 + (excessHeat * 0.032));
    } else if (effectiveTemp < 10.0) {
      // Cold weather vasoconstriction reduces sweat rate
      baseSweatRate *= 0.85;
    }

    // Clamp sweat rate to human physiological boundaries (0.4L - 2.5L/hr)
    final sweatRatePerHour = baseSweatRate.clamp(400.0, 2500.0);
    final totalFluidLoss = sweatRatePerHour * hours;

    // Endurance target: replace 70-85% of fluid losses during exercise
    // to avoid both hypohydration (>2% loss) and hyponatremia (overhydration)
    final replacementRatio = (effectiveTemp >= 30.0) ? 0.82 : 0.75;
    final totalFluidRequired = (totalFluidLoss * replacementRatio)
        .roundToDouble();

    // 3. Sodium loss estimation (human sweat averages ~800-1100 mg Na+ per liter)
    final sodiumPerLiter =
        (heatRisk == HeatIndexRisk.danger ||
            heatRisk == HeatIndexRisk.extremeCaution)
        ? 1050.0
        : 850.0;
    final sodiumPerHour = (sweatRatePerHour / 1000.0) * sodiumPerLiter;
    final totalSodium = sodiumPerHour * hours;

    // 4. Ingestion cadence (every 15 to 20 minutes)
    final intervalMinutes = (effectiveTemp >= 28.0) ? 15 : 20;
    final intervalsCount = math.max(
      1,
      (estimatedDuration.inMinutes / intervalMinutes).round(),
    );
    final sipVolume = (totalFluidRequired / intervalsCount).clamp(80.0, 250.0);

    // 5. Carbohydrate oxidation demands
    double carbsPerHour = 0.0;
    if (estimatedDuration.inMinutes > 60) {
      if (estimatedDuration.inMinutes <= 120) {
        carbsPerHour = 45.0; // 30-60 g/h for 1-2h
      } else if (estimatedDuration.inMinutes <= 180) {
        carbsPerHour = 60.0; // 60 g/h for 2-3h
      } else {
        carbsPerHour = 75.0; // up to 90 g/h (multiple transportable carbs)
      }
    }

    // 6. Actionable recommendations
    final tips = <String>[];
    if (effectiveTemp >= 25.0) {
      tips.add(
        'Pre-hydrate with 400-500 ml fluid + 500 mg sodium 90 min before start.',
      );
    }
    if (carbsPerHour > 0) {
      tips.add(
        'Take ${(carbsPerHour / 25).toStringAsFixed(1)} energy gels per hour with water.',
      );
    }
    tips.add(
      'Drink ${sipVolume.round()} ml every $intervalMinutes minutes to maintain gastric comfort.',
    );
    if (totalSodium > 600) {
      tips.add(
        'Consume ${(totalSodium / 1000).toStringAsFixed(1)}g total sodium via electrolyte mix.',
      );
    }

    return HydrationPlan(
      sweatRateMlPerHour: sweatRatePerHour.roundToDouble(),
      totalFluidRequiredMl: totalFluidRequired,
      sodiumLossMgPerHour: sodiumPerHour.roundToDouble(),
      totalSodiumLossMg: totalSodium.roundToDouble(),
      drinkingIntervalMinutes: intervalMinutes,
      sipVolumeMl: sipVolume.roundToDouble(),
      carbsPerHourGrams: carbsPerHour,
      heatRisk: heatRisk,
      effectiveTemperatureC: effectiveTemp,
      actionableTips: tips,
    );
  }

  /// Calculates pre-race carbohydrate loading strategy
  CarbLoadingPlan calculateCarbLoadingPlan({
    required double bodyWeightKg,
    required double raceDistanceKm,
  }) {
    final weight = bodyWeightKg.clamp(40.0, 120.0);

    int days = 1;
    double carbsPerKg = 7.0;

    if (raceDistanceKm >= 40.0) {
      // Marathon / Ultra: 2-3 days @ 9-10 g/kg
      days = 3;
      carbsPerKg = 9.5;
    } else if (raceDistanceKm >= 20.0) {
      // Half Marathon: 1-2 days @ 8-9 g/kg
      days = 2;
      carbsPerKg = 8.0;
    } else if (raceDistanceKm >= 10.0) {
      // 10K: 1 day @ 6-7 g/kg
      days = 1;
      carbsPerKg = 6.5;
    } else {
      // 5K: Standard balanced nutrition
      days = 1;
      carbsPerKg = 5.0;
    }

    final dailyGrams = (weight * carbsPerKg).roundToDouble();

    final sources = <String>[
      'White basmati rice, pasta, and baked potatoes (low-fiber glycogen packing)',
      'Oatmeal with banana, honey, and dried dates',
      'Fruit purees, maltodextrin electrolyte drinks, and pancakes with maple syrup',
      'White bagels with fruit jam and skyr',
    ];

    final reminders = <String>[
      'Minimize dietary fat and insoluble fiber to prevent GI distress during loading.',
      'Glycogen binds ~3g of water per 1g of carb stored; expect 1-1.5kg normal weight gain.',
      'Last pre-race meal: 2.5-3.5 hours before gun time, easily digestible (~100-140g carbs).',
    ];

    return CarbLoadingPlan(
      targetDistanceKm: raceDistanceKm,
      loadingDurationDays: days,
      dailyCarbsGrams: dailyGrams,
      carbsPerKgBodyWeight: carbsPerKg,
      recommendedSources: sources,
      strategicReminders: reminders,
    );
  }
}
