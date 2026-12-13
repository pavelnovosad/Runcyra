import '../../models/nutrition_models.dart';
import '../../models/training_plan.dart';
import '../../models/training_session.dart';

class DynamicNutritionDirective {
  final Map<MacroMetric, double> targets;
  final double carbDeltaGrams;
  final double waterDeltaMl;
  final String dayTypeLabel;
  final String fuelingWindowTip;
  final Map<String, String> micronutrientTargets;

  const DynamicNutritionDirective({
    required this.targets,
    required this.carbDeltaGrams,
    required this.waterDeltaMl,
    required this.dayTypeLabel,
    required this.fuelingWindowTip,
    required this.micronutrientTargets,
  });
}

class EnergyAvailabilityAssessment {
  final double energyAvailabilityKcalPerKgFfm;
  final bool isAtRisk;
  final String severity; // optimal | caution | reds_risk
  final String messageCzech;

  const EnergyAvailabilityAssessment({
    required this.energyAvailabilityKcalPerKgFfm,
    required this.isAtRisk,
    required this.severity,
    required this.messageCzech,
  });
}

class RecommendationService {
  /// Calculates recommendations based on user profile
  Map<MacroMetric, double> calculateTargets(UserNutritionProfile profile) {
    // 1. Calculate BMR (Mifflin-St Jeor Formula)
    double bmr;
    if (profile.gender == 'male') {
      bmr =
          (10 * profile.weightKg) +
          (6.25 * profile.heightCm) -
          (5 * profile.age) +
          5;
    } else {
      bmr =
          (10 * profile.weightKg) +
          (6.25 * profile.heightCm) -
          (5 * profile.age) -
          161;
    }

    // 2. Adjust for Activity Level (TDEE)
    double activityMultiplier;
    switch (profile.activityLevel) {
      case 'sedentary':
        activityMultiplier = 1.2;
        break;
      case 'light':
        activityMultiplier = 1.375;
        break;
      case 'moderate':
        activityMultiplier = 1.55;
        break;
      case 'active':
        activityMultiplier = 1.725;
        break;
      case 'veryActive':
        activityMultiplier = 1.9;
        break;
      default:
        activityMultiplier = 1.2;
    }

    double tdee = bmr * activityMultiplier;

    // 3. Adjust for Athletic Goal
    double targetCalories;
    double proteinPerKg;
    double fatPercentage = 0.25; // Default 25% of calories from fat

    switch (profile.goal) {
      case 'cut':
        targetCalories = tdee - 500; // 500 kcal deficit
        proteinPerKg = 2.2; // High protein for muscle sparing
        break;
      case 'bulk':
        targetCalories = tdee + 300; // 300 kcal surplus
        proteinPerKg = 2.0;
        break;
      case 'maintain':
      default:
        targetCalories = tdee;
        proteinPerKg = 1.8;
    }

    // 4. Calculate Macros
    double targetProtein = profile.weightKg * proteinPerKg;
    double targetFat = (targetCalories * fatPercentage) / 9;
    double targetCarbs =
        (targetCalories - (targetProtein * 4) - (targetFat * 9)) / 4;

    return {
      MacroMetric.calories: targetCalories.roundToDouble(),
      MacroMetric.protein: targetProtein.roundToDouble(),
      MacroMetric.carbs: targetCarbs.roundToDouble(),
      MacroMetric.fat: targetFat.roundToDouble(),
      MacroMetric.water: calculateWaterTarget(profile).roundToDouble(),
    };
  }

  /// Calculates deterministic water requirement (35–45 ml/kg + sport adjustment)
  double calculateWaterTarget(UserNutritionProfile profile) {
    // Baseline: 40ml / kg
    double base = profile.weightKg * 40;

    // Adjust for activity / intensity
    double adjustment = 0;
    switch (profile.activityLevel) {
      case 'active':
        adjustment = 500;
        break;
      case 'veryActive':
        adjustment = 1000;
        break;
    }

    return base + adjustment;
  }

  /// Provides research-based ranges for display
  Map<String, List<double>> getScienceBasedRanges(double weightKg) {
    return {
      'Protein (g/kg)': [1.6, 2.4],
      'Carbohydrates (g/kg)': [3.0, 7.0],
      'Fat (g/kg)': [0.5, 1.5],
    };
  }

  String getExplanation(String metric) {
    switch (metric.toLowerCase()) {
      case 'protein':
        return 'Essential for muscle repair and ultra-endurance recovery. Athletes should aim for 1.6-2.4g per kg of body weight.';
      case 'carbs':
        return 'The primary fuel for high-intensity athletics. Requirements vary from 3g/kg for recovery to 7-10g/kg for loading.';
      case 'fat':
        return 'Crucial for hormone production and absorption of fat-soluble vitamins (A, D, E, K).';
      default:
        return 'Balanced nutrition is key for peak performance.';
    }
  }

  /// Dynamically scales daily calories, carbs, protein, and hydration based on
  /// today's planned/completed training, race countdown, and gym lower-body fatigue.
  DynamicNutritionDirective calculateDynamicTrainingTargets(
    UserNutritionProfile profile, {
    PlannedWorkout? todayPlanned,
    List<TrainingSession> todaySessions = const [],
    int? daysToRace,
    double lowerBodyFatigue = 0.0,
  }) {
    final base = Map<MacroMetric, double>.from(calculateTargets(profile));
    double carbDelta = 0.0;
    double proteinDelta = 0.0;
    double waterDelta = 0.0;
    String dayTypeLabel = 'Standardní den';
    String fuelingWindowTip = 'Drž rovnoměrný příjem bílkovin po 3–4 hodinách.';

    final totalDistanceKm = todaySessions.fold<double>(
      0.0,
      (sum, s) => sum + s.distance,
    );
    final totalDurationMin = todaySessions.fold<int>(
      0,
      (sum, s) => sum + s.duration.inMinutes,
    );
    final hasStrengthSession = todaySessions.any(
      (s) => s.activityType == ActivityType.strengthTraining,
    );

    final plannedType = todayPlanned?.type;
    final isHighLoadDay =
        plannedType == TrainingType.intervals ||
        plannedType == TrainingType.tempoRun ||
        plannedType == TrainingType.longRun ||
        plannedType == TrainingType.race ||
        totalDistanceKm >= 15.0 ||
        totalDurationMin >= 75;

    if (daysToRace != null && daysToRace >= 0 && daysToRace <= 3) {
      dayTypeLabel = 'Carb-Loading (T-$daysToRace dny)';
      final targetCarbs = profile.weightKg * 8.0;
      carbDelta = (targetCarbs - (base[MacroMetric.carbs] ?? 250.0)).clamp(
        40.0,
        400.0,
      );
      waterDelta = 500.0;
      fuelingWindowTip =
          'Předzávodní superkompenzace: lehce stravitelné sacharidy (rýže, těstoviny, banán) + 500 ml elektrolytů.';
    } else if (isHighLoadDay) {
      dayTypeLabel = 'Vysoce intenzivní / Dlouhý běh';
      carbDelta = profile.weightKg * 1.8;
      waterDelta = 650.0;
      fuelingWindowTip =
          'Do 30 min po doběhu doplň ${(profile.weightKg * 0.8).round()} g sacharidů + 30 g bílkovin.';
    } else if (plannedType == TrainingType.rest && todaySessions.isEmpty) {
      dayTypeLabel = 'Regenerační den';
      carbDelta = -(profile.weightKg * 0.5);
      fuelingWindowTip =
          'Nižší objem sacharidů, stabilní bílkoviny a dostatek zeleniny + omega-3.';
    }

    if (hasStrengthSession ||
        plannedType == TrainingType.strength ||
        lowerBodyFatigue >= 0.50) {
      final targetProt = profile.weightKg * 2.1;
      final currentProt = base[MacroMetric.protein] ?? targetProt;
      if (targetProt > currentProt) {
        proteinDelta = targetProt - currentProt;
      }
      if (dayTypeLabel == 'Standardní den') {
        dayTypeLabel = 'Silová obnova svalů';
      }
      fuelingWindowTip =
          'Po silovém tréninku zařaď 35 g bílkovin + leucin a před spaním tvaroh/kasein.';
    }

    final adjustedCarbs = ((base[MacroMetric.carbs] ?? 200.0) + carbDelta)
        .clamp(80.0, 900.0);
    final adjustedProtein =
        ((base[MacroMetric.protein] ?? 120.0) + proteinDelta).clamp(
          60.0,
          350.0,
        );
    final adjustedCalories =
        (base[MacroMetric.calories] ?? 2200.0) +
        (carbDelta * 4.0) +
        (proteinDelta * 4.0);
    final adjustedWater = (base[MacroMetric.water] ?? 2500.0) + waterDelta;

    base[MacroMetric.carbs] = adjustedCarbs.roundToDouble();
    base[MacroMetric.protein] = adjustedProtein.roundToDouble();
    base[MacroMetric.calories] = adjustedCalories.roundToDouble();
    base[MacroMetric.water] = adjustedWater.roundToDouble();

    final ironMg = profile.gender == 'female' ? '18 mg' : '11 mg';
    final magnesiumMg = '${(profile.weightKg * 5.5).round()} mg';
    final sodiumMg = '${(1800 + (waterDelta * 0.6)).round()} mg';

    return DynamicNutritionDirective(
      targets: base,
      carbDeltaGrams: carbDelta.roundToDouble(),
      waterDeltaMl: waterDelta.roundToDouble(),
      dayTypeLabel: dayTypeLabel,
      fuelingWindowTip: fuelingWindowTip,
      micronutrientTargets: {
        'Železo': ironMg,
        'Hořčík': magnesiumMg,
        'Sodík': sodiumMg,
        'Vitamín D': '2000 IU',
      },
    );
  }

  /// Evaluates Low Energy Availability / RED-S risk in kcal per kg of fat-free mass.
  EnergyAvailabilityAssessment evaluateEnergyAvailabilityRisk({
    required double avgDailyIntakeKcal,
    required double avgDailyExerciseKcal,
    required double weightKg,
    double estimatedBodyFatFraction = 0.16,
  }) {
    final safeWeight = weightKg > 30 ? weightKg : 65.0;
    final ffm = safeWeight * (1.0 - estimatedBodyFatFraction.clamp(0.05, 0.45));
    final ea = (avgDailyIntakeKcal - avgDailyExerciseKcal) / ffm;

    if (ea < 30.0) {
      return EnergyAvailabilityAssessment(
        energyAvailabilityKcalPerKgFfm: double.parse(ea.toStringAsFixed(1)),
        isAtRisk: true,
        severity: 'reds_risk',
        messageCzech:
            'Riziko RED-S (${ea.toStringAsFixed(1)} kcal/kg FFM): dlouhodobý deficit pod 30 kcal/kg snižuje hormony a zvyšuje riziko únavové zlomeniny.',
      );
    }

    if (ea < 40.0) {
      return EnergyAvailabilityAssessment(
        energyAvailabilityKcalPerKgFfm: double.parse(ea.toStringAsFixed(1)),
        isAtRisk: false,
        severity: 'caution',
        messageCzech:
            'Hraniční energetická dostupnost (${ea.toStringAsFixed(1)} kcal/kg FFM) — v tréninkových dnech přidej svačinu po běhu.',
      );
    }

    return EnergyAvailabilityAssessment(
      energyAvailabilityKcalPerKgFfm: double.parse(ea.toStringAsFixed(1)),
      isAtRisk: false,
      severity: 'optimal',
      messageCzech:
          'Optimální energetická dostupnost (${ea.toStringAsFixed(1)} kcal/kg FFM).',
    );
  }
}
