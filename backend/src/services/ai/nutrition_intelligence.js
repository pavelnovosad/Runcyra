/**
 * Nutrition Intelligence Service
 *
 * Analyzes calorie intake vs training load, suggests macro adjustments,
 * recommends hydration, detects under-fueling, generates daily nutrition feedback
 */

class NutritionIntelligenceService {
  /**
   * Analyze nutrition status against training load
   * @param {Object} foodLogs - Array of food log entries
   * @param {Object} trainingData - Training metrics
   * @returns {Object} Analysis results
   */
  static analyzeNutrition(foodLogs, trainingData) {
    const { dailyCalories, macros, hydration, mealTiming, trainingLoad, trainingIntensity } =
      foodLogs;

    const { todaysLoad, weeklyLoad, fatigueScore, upcomingRaceDays } = trainingData;

    // Calculate calorie needs based on training
    const calorieNeeds = this.calculateCalorieNeeds(trainingLoad, trainingIntensity);

    // Analyze calorie balance
    const calorieBalance = this.analyzeCalorieBalance(dailyCalories, calorieNeeds);

    // Analyze macros
    const macroAnalysis = this.analyzeMacros(macros, trainingIntensity);

    // Hydration analysis
    const hydrationAnalysis = this.analyzeHydration(hydration, trainingLoad);

    // Detect under-fueling
    const underFuelingIndicators = this.detectUnderFueling(
      dailyCalories,
      calorieNeeds,
      macros,
      mealTiming,
      trainingLoad
    );

    // Generate daily feedback
    const feedback = this.generateDailyFeedback(
      calorieBalance,
      macroAnalysis,
      hydrationAnalysis,
      underFuelingIndicators
    );

    return {
      calorieBalance,
      macroAnalysis,
      hydrationAnalysis,
      underFuelingIndicators,
      feedback,
      warnings: this.generateWarnings(underFuelingIndicators, hydrationAnalysis),
      recommendations: this.generateRecommendations(
        calorieBalance,
        macroAnalysis,
        hydrationAnalysis,
        trainingIntensity,
        upcomingRaceDays
      ),
    };
  }

  /**
   * Calculate daily calorie needs based on training load
   * @param {number} trainingLoad - Training load score (TRIMP)
   * @param {string} intensity - low, medium, high
   * @param {string} [workoutType='easy'] - Type of workout (easy, threshold_day, long_run, recovery_day)
   * @returns {Object} Calorie breakdown
   */
  static calculateCalorieNeeds(trainingLoad, intensity, workoutType = 'easy') {
    // Base metabolic rate for average athlete (adjust for weight in real app)
    const baseBMR = 1800;

    // Activity calories from training
    let activityMultiplier = intensity === 'high' ? 1.5 : intensity === 'medium' ? 1.25 : 1.0;
    if (workoutType === 'threshold_day' || workoutType === 'long_run') {
      activityMultiplier = 1.6;
    } else if (workoutType === 'recovery_day') {
      activityMultiplier = 0.85;
    }

    const trainingCalories = (trainingLoad || 0) * activityMultiplier;

    // Total daily needs
    const totalNeeds = Math.round(baseBMR + trainingCalories);

    // Distribution (training-aware)
    let carbRatio = 0.55;
    let proteinRatio = 0.2;
    let fatRatio = 0.25;

    if (workoutType === 'threshold_day' || workoutType === 'long_run') {
      carbRatio = 0.65;
      proteinRatio = 0.15;
      fatRatio = 0.2;
    } else if (workoutType === 'recovery_day') {
      carbRatio = 0.45;
      proteinRatio = 0.3;
      fatRatio = 0.25;
    }

    const carbCalories = Math.round(totalNeeds * carbRatio);
    const proteinCalories = Math.round(totalNeeds * proteinRatio);
    const fatCalories = Math.round(totalNeeds * fatRatio);

    return {
      base: baseBMR,
      activity: Math.round(trainingCalories),
      total: totalNeeds,
      distribution: {
        carbs: { calories: carbCalories, grams: Math.round(carbCalories / 4) },
        protein: { calories: proteinCalories, grams: Math.round(proteinCalories / 4) },
        fat: { calories: fatCalories, grams: Math.round(fatCalories / 9) },
      },
    };
  }

  /**
   * Analyze calorie balance
   * @param {number} intake - Daily calorie intake
   * @param {Object} needs - Calorie needs
   * @returns {Object} Balance analysis
   */
  static analyzeCalorieBalance(intake, needs) {
    const deficit = needs.total - (intake || 0);
    const deficitPercent = (deficit / needs.total) * 100;

    let status;
    if (deficit > 500) {
      status = 'significant_deficit';
    } else if (deficit > 200) {
      status = 'moderate_deficit';
    } else if (deficit >= -200) {
      status = 'balanced';
    } else {
      status = 'surplus';
    }

    return {
      intake: intake || 0,
      needs: needs.total,
      deficit: deficit,
      deficitPercent: Math.round(deficitPercent),
      status,
      assessment: this.getBalanceAssessment(status, deficit),
    };
  }

  /**
   * Analyze macro nutrients
   * @param {Object} macros - Macro breakdown {carbs, protein, fat}
   * @param {string} intensity - Training intensity
   * @returns {Object} Macro analysis
   */
  static analyzeMacros(macros, intensity) {
    const { carbs = 0, protein = 0, fat = 0 } = macros;

    const totalMacros = carbs * 4 + protein * 4 + fat * 9;
    if (totalMacros === 0) {
      return {
        status: 'no_data',
        assessment: 'No nutrition data available for analysis',
      };
    }

    const carbPercent = Math.round(((carbs * 4) / totalMacros) * 100);
    const proteinPercent = Math.round(((protein * 4) / totalMacros) * 100);
    const fatPercent = Math.round(((fat * 9) / totalMacros) * 100);

    // Target ranges based on training intensity
    const targets = this.getMacroTargets(intensity);

    const carbAssessment = this.assessMacro(carbPercent, targets.carbs.min, targets.carbs.max);
    const proteinAssessment = this.assessMacro(
      proteinPercent,
      targets.protein.min,
      targets.protein.max
    );
    const fatAssessment = this.assessMacro(fatPercent, targets.fat.min, targets.fat.max);

    const overallStatus =
      carbAssessment.status === 'good' &&
      proteinAssessment.status === 'good' &&
      fatAssessment.status === 'good'
        ? 'balanced'
        : 'needs_adjustment';

    return {
      intake: { carbs, protein, fat },
      percentages: { carbs: carbPercent, protein: proteinPercent, fat: fatPercent },
      targets,
      carbAssessment,
      proteinAssessment,
      fatAssessment,
      overallStatus,
      assessment: this.getMacroAssessment(overallStatus, carbAssessment, proteinAssessment),
    };
  }

  /**
   * Analyze hydration status
   * @param {number} ounces - Water intake in ounces
   * @param {number} trainingLoad - Training load
   * @returns {Object} Hydration analysis
   */
  static analyzeHydration(ounces, trainingLoad) {
    // Base hydration need
    const baseNeed = 64; // oz

    // Additional needs based on training
    const trainingAddition = (trainingLoad || 0) / 10;
    const totalNeed = baseNeed + trainingAddition;

    const intake = ounces || 0;
    const deficit = totalNeed - intake;
    const percentMet = Math.round((intake / totalNeed) * 100);

    let status;
    if (percentMet >= 90) {
      status = 'well_hydrated';
    } else if (percentMet >= 70) {
      status = 'adequate';
    } else if (percentMet >= 50) {
      status = 'dehydrated';
    } else {
      status = 'significantly_dehydrated';
    }

    return {
      intake,
      needs: totalNeed,
      deficit: Math.max(0, deficit),
      percentMet,
      status,
      recommendation: this.getHydrationRecommendation(status, deficit),
    };
  }

  /**
   * Detect under-fueling indicators
   * @param {number} calories - Calorie intake
   * @param {Object} needs - Calorie needs
   * @param {Object} macros - Macro breakdown
   * @param {Object} mealTiming - Meal timing data
   * @param {number} trainingLoad - Training load
   * @returns {Object} Under-fueling detection
   */
  static detectUnderFueling(calories, needs, macros, mealTiming, trainingLoad) {
    const indicators = [];

    // Check 1: Significant calorie deficit
    if (calories < needs.total * 0.75) {
      indicators.push({
        type: 'low_calorie_intake',
        severity: 'high',
        description: 'Calorie intake is significantly below training requirements',
        impact: 'May impair recovery and adaptation',
      });
    }

    // Check 2: Low carb intake for training load
    const carbs = macros?.carbs || 0;
    const minCarbs = Math.max(200, trainingLoad * 2);
    if (carbs < minCarbs && trainingLoad > 100) {
      indicators.push({
        type: 'insufficient_carbs',
        severity: 'high',
        description: `Carb intake (${carbs}g) below recommended ${minCarbs}g for training load`,
        impact: 'May limit glycogen replenishment and performance',
      });
    }

    // Check 3: Low protein intake
    const protein = macros?.protein || 0;
    if (protein < 80) {
      indicators.push({
        type: 'insufficient_protein',
        severity: 'medium',
        description: `Protein intake (${protein}g) below optimal for muscle recovery`,
        impact: 'May impair muscle repair and adaptation',
      });
    }

    // Check 4: Poor pre-workout fueling
    if (mealTiming && !mealTiming.preWorkout) {
      indicators.push({
        type: 'no_pre_workout',
        severity: 'medium',
        description: 'No nutrition before training session detected',
        impact: 'May reduce training quality',
      });
    }

    // Check 5: No post-workout nutrition
    if (mealTiming && !mealTiming.postWorkout) {
      indicators.push({
        type: 'no_post_workout',
        severity: 'high',
        description: 'No post-workout nutrition detected within 30-60 min',
        impact: 'Critical window for recovery nutrition missed',
      });
    }

    // Overall assessment
    const hasHighSeverity = indicators.some((i) => i.severity === 'high');
    const status =
      indicators.length === 0 ? 'adequate' : hasHighSeverity ? 'under_fueled' : 'suboptimal';

    return {
      indicators,
      status,
      riskLevel: hasHighSeverity ? 'high' : indicators.length > 0 ? 'medium' : 'low',
    };
  }

  /**
   * Generate daily nutrition feedback
   * @param {Object} calorieBalance - Calorie analysis
   * @param {Object} macroAnalysis - Macro analysis
   * @param {Object} hydrationAnalysis - Hydration analysis
   * @param {Object} underFueling - Under-fueling detection
   * @returns {Object} Daily feedback
   */
  static generateDailyFeedback(calorieBalance, macroAnalysis, hydrationAnalysis, underFueling) {
    const feedback = [];

    // Calorie feedback
    if (calorieBalance.status === 'significant_deficit') {
      feedback.push({
        area: 'calories',
        message:
          "Your calorie intake is too low for today's training load. This can lead to fatigue, poor recovery, and increased injury risk. Consider adding nutrient-dense foods.",
        priority: 'high',
      });
    } else if (calorieBalance.status === 'moderate_deficit') {
      feedback.push({
        area: 'calories',
        message:
          "You're slightly under-fueled for today. Try adding an extra snack or larger portions at meals.",
        priority: 'medium',
      });
    } else if (calorieBalance.status === 'balanced') {
      feedback.push({
        area: 'calories',
        message: 'Your calorie intake matches your training well. Great job!',
        priority: 'low',
      });
    }

    // Macro feedback
    if (macroAnalysis.overallStatus === 'needs_adjustment') {
      if (macroAnalysis.carbAssessment.status !== 'good') {
        feedback.push({
          area: 'carbs',
          message: `Your carb intake needs adjustment. Aim for ${macroAnalysis.targets.carbs.min}-${macroAnalysis.targets.carbs.max}% of calories from carbohydrates.`,
          priority: 'medium',
        });
      }
    }

    // Hydration feedback
    if (hydrationAnalysis.status !== 'well_hydrated') {
      feedback.push({
        area: 'hydration',
        message: hydrationAnalysis.recommendation,
        priority: hydrationAnalysis.status === 'significantly_dehydrated' ? 'high' : 'medium',
      });
    }

    // Pre/post workout feedback
    if (underFueling.status === 'under_fueled') {
      feedback.push({
        area: 'timing',
        message: 'Prioritize nutrition around your training sessions - fuel before, recover after.',
        priority: 'high',
      });
    }

    return {
      summary:
        feedback.length === 0
          ? 'Nutrition looks good for today'
          : feedback.length === 1
            ? 'One area to improve'
            : 'Multiple nutrition areas need attention',
      feedback,
      overallScore: this.calculateNutritionScore(
        calorieBalance,
        macroAnalysis,
        hydrationAnalysis,
        underFueling
      ),
    };
  }

  /**
   * Generate warnings for critical issues
   * @param {Object} underFueling - Under-fueling data
   * @param {Object} hydration - Hydration data
   * @returns {Array} Warnings
   */
  static generateWarnings(underFueling, hydration) {
    const warnings = [];

    if (underFueling.riskLevel === 'high') {
      warnings.push({
        type: 'under_fueling_risk',
        message:
          'High risk of under-fueling detected. This can severely impact your training adaptation and performance.',
        action: 'Increase calorie intake by 300-500 calories, focusing on nutrient-dense foods',
      });
    }

    if (hydration.status === 'significantly_dehydrated') {
      warnings.push({
        type: 'dehydration_risk',
        message:
          'Significant dehydration detected. This can impair cognition, performance, and recovery.',
        action: 'Drink 16-24 oz of water immediately and maintain hydration throughout the day',
      });
    }

    return warnings;
  }

  /**
   * Generate actionable recommendations
   * @param {Object} calorieBalance - Calorie data
   * @param {Object} macroAnalysis - Macro data
   * @param {Object} hydrationAnalysis - Hydration data
   * @param {string} intensity - Training intensity
   * @param {number} upcomingRaceDays - Days until race
   * @returns {Array} Recommendations
   */
  static generateRecommendations(
    calorieBalance,
    macroAnalysis,
    hydrationAnalysis,
    intensity,
    upcomingRaceDays
  ) {
    const recommendations = [];

    // Pre-race carb loading
    if (upcomingRaceDays && upcomingRaceDays <= 7 && upcomingRaceDays > 0) {
      recommendations.push({
        type: 'carb_loading',
        message: `Race in ${upcomingRaceDays} days. Consider carb loading strategy - increase carbs to 60-70% of calories in final 2-3 days before race.`,
        priority: 'high',
      });
    }

    // Daily carb recommendations
    if (intensity === 'high') {
      recommendations.push({
        type: 'high_carb',
        message:
          'High intensity training day. Aim for 6-10g carbs per kg body weight. Include banana, oats, rice, or pasta.',
        priority: 'high',
      });
    }

    // Hydration recommendations
    if (hydrationAnalysis.percentMet < 80) {
      recommendations.push({
        type: 'hydration',
        message: `Drink an additional ${Math.ceil(hydrationAnalysis.deficit)} oz water spread throughout the day. Include electrolytes during training.`,
        priority: 'medium',
      });
    }

    // Recovery nutrition
    recommendations.push({
      type: 'recovery',
      message:
        'Post-workout: Within 30-60 min, consume protein (20-30g) and carbs (1g per kg body weight) for optimal recovery.',
      priority: 'high',
    });

    // Timing recommendations
    if (intensity !== 'low') {
      recommendations.push({
        type: 'pre_workout',
        message:
          'Pre-workout (1-2 hours before): 1g carb per kg body weight with some protein. Example: banana with protein shake.',
        priority: 'medium',
      });
    }

    return recommendations;
  }

  // Helper methods
  static getBalanceAssessment(status, deficit) {
    const assessments = {
      significant_deficit: `You're consuming ${Math.abs(Math.round(deficit))} fewer calories than your body needs for today's training. This deficit can lead to fatigue, decreased performance, and impaired recovery.`,
      moderate_deficit: `Slight calorie deficit of ${Math.abs(Math.round(deficit))} calories. Consider adding a nutritious snack to better support your training.`,
      balanced:
        'Your calorie intake matches your energy expenditure well. This supports optimal training adaptation.',
      surplus: `Calorie surplus of ${Math.abs(Math.round(deficit))} calories. This is fine periodically but watch for unwanted weight gain if consistent.`,
    };
    return assessments[status];
  }

  static getMacroTargets(intensity) {
    if (intensity === 'high') {
      return {
        carbs: { min: 55, max: 65 },
        protein: { min: 15, max: 20 },
        fat: { min: 20, max: 25 },
      };
    } else if (intensity === 'medium') {
      return {
        carbs: { min: 50, max: 60 },
        protein: { min: 20, max: 25 },
        fat: { min: 20, max: 25 },
      };
    }
    return {
      carbs: { min: 45, max: 55 },
      protein: { min: 20, max: 30 },
      fat: { min: 25, max: 35 },
    };
  }

  static assessMacro(actual, min, max) {
    if (actual >= min && actual <= max) {
      return { status: 'good', actual, range: `${min}-${max}%` };
    } else if (actual < min) {
      return { status: 'low', actual, range: `${min}-${max}%` };
    }
    return { status: 'high', actual, range: `${min}-${max}%` };
  }

  static getMacroAssessment(status, carbAssessment, proteinAssessment) {
    if (status === 'balanced') {
      return 'Your macro distribution supports your training well.';
    }
    let issues = [];
    if (carbAssessment.status !== 'good') {
      issues.push(`carbs ${carbAssessment.status === 'low' ? 'too low' : 'too high'}`);
    }
    if (proteinAssessment.status !== 'good') {
      issues.push(`protein ${proteinAssessment.status === 'low' ? 'too low' : 'too high'}`);
    }
    return `Adjust your macros: ${issues.join(', ')}.`;
  }

  static getHydrationRecommendation(status, deficit) {
    if (status === 'well_hydrated') {
      return 'Great hydration! Keep up the good work.';
    }
    if (status === 'adequate') {
      return `Drink ${Math.ceil(deficit)} more oz today to optimize hydration.`;
    }
    if (status === 'dehydrated') {
      return `Prioritize hydration - drink ${Math.ceil(deficit)} oz water now and throughout the day.`;
    }
    return `Critical hydration need: drink ${Math.ceil(deficit)} oz immediately and maintain steady intake.`;
  }

  static calculateNutritionScore(calorieBalance, macroAnalysis, hydrationAnalysis, underFueling) {
    let score = 100;

    // Calorie penalty
    if (calorieBalance.status === 'significant_deficit') score -= 30;
    else if (calorieBalance.status === 'moderate_deficit') score -= 15;

    // Macro penalty
    if (macroAnalysis.overallStatus !== 'balanced') score -= 15;

    // Hydration penalty
    if (hydrationAnalysis.status === 'significantly_dehydrated') score -= 25;
    else if (hydrationAnalysis.status === 'dehydrated') score -= 15;
    else if (hydrationAnalysis.status === 'adequate') score -= 5;

    // Under-fueling penalty
    if (underFueling.riskLevel === 'high') score -= 20;
    else if (underFueling.riskLevel === 'medium') score -= 10;

    return Math.max(0, score);
  }

  /**
   * Determine targeted fueling windows based on workoutType and trainingLoad
   * @param {string} workoutType - e.g. 'long_run', 'threshold_day', 'recovery_day'
   * @param {number} trainingLoad - Training load score
   * @returns {Object} Fueling windows advice
   */
  static getFuelingWindows(workoutType, trainingLoad = 50) {
    const advice = {
      preWorkout:
        'Consume 1-2g carbs per kg bodyweight 2 hours before training. Limit fats and fiber to avoid gastric distress.',
      intraWorkout: 'No intake required. Hydrate with water or electrolytes.',
      postWorkout:
        'Consume 20-30g high-quality protein and 50-80g fast-acting carbohydrates within 45 minutes of finishing.',
      sleepRecovery:
        'Consider 25-30g slow-digesting casein protein before sleep to stimulate overnight muscle protein synthesis.',
    };

    if (workoutType === 'long_run' || trainingLoad > 120) {
      advice.preWorkout =
        'Carbohydrate focus: 100g low-glycemic carbohydrates 3 hours before. Keep hydration high (16-24 oz water).';
      advice.intraWorkout =
        'Enforce fueling: Target 60-90g carbohydrates per hour (gels/chews/drink mix) with 20 oz electrolyte fluids.';
      advice.postWorkout =
        'Enforce recovery: 4:1 Carb-to-Protein ratio immediately post-run to restore muscle glycogen and jumpstart repair.';
    } else if (workoutType === 'threshold_day' || trainingLoad > 75) {
      advice.preWorkout =
        'High-intensity prep: 60-80g fast-digesting carbohydrates (banana, toast) 90 mins before.';
      advice.intraWorkout =
        'Lactate buffering: Sip electrolyte solution with 30g carbs per hour if training exceeds 60 mins.';
      advice.postWorkout =
        'Muscle synthesis: 30g protein and 60g carbs immediately. Follow with anti-inflammatory recovery meals.';
    } else if (workoutType === 'recovery_day') {
      advice.preWorkout =
        'Restoration: Standard balanced meals. No pre-workout specific supplementation needed.';
      advice.intraWorkout = 'None: Hydrate to baseline with pure water.';
      advice.postWorkout =
        'Repair focus: Normal protein-rich meal. Keep carbohydrate density moderate.';
    }

    return advice;
  }

  /**
   * Evaluates nutrition logs over a sliding window to identify chronic macro drifts
   * @param {Array} dailyLogs - Array of last 4-7 days of nutrition summaries
   * @returns {Object} Macro drift detection summary
   */
  static detectMacroDrift(dailyLogs = []) {
    if (!dailyLogs || dailyLogs.length < 3) {
      return {
        detected: false,
        warnings: [],
        message:
          'Awaiting more data. Log nutrition consistently for at least 3 days to enable drift alerts.',
      };
    }

    const warnings = [];
    let consecutiveLowProteinDays = 0;
    let consecutiveLowCarbDays = 0;
    let consecutiveLowHydrationDays = 0;

    dailyLogs.forEach((log) => {
      const macros = log.macros || {};
      const carbs = macros.carbs || 0;
      const protein = macros.protein || 0;
      const hydration = log.hydration || 0;

      if (protein < 70) {
        consecutiveLowProteinDays++;
      } else {
        consecutiveLowProteinDays = 0;
      }

      if (carbs < 150) {
        consecutiveLowCarbDays++;
      } else {
        consecutiveLowCarbDays = 0;
      }

      if (hydration < 50) {
        consecutiveLowHydrationDays++;
      } else {
        consecutiveLowHydrationDays = 0;
      }
    });

    if (consecutiveLowProteinDays >= 3) {
      warnings.push({
        type: 'consecutive_low_protein',
        severity: 'high',
        message: `Protein intake has been low (${consecutiveLowProteinDays} consecutive days). Muscle recovery and protein synthesis may be compromised.`,
      });
    }

    if (consecutiveLowCarbDays >= 3) {
      warnings.push({
        type: 'consecutive_low_carbs',
        severity: 'high',
        message: `Carbohydrate levels have been low (${consecutiveLowCarbDays} consecutive days). Muscle glycogen stores are depleted, which raises risk of early exhaustion/bonking.`,
      });
    }

    if (consecutiveLowHydrationDays >= 3) {
      warnings.push({
        type: 'chronic_dehydration',
        severity: 'medium',
        message: `Hydration goals missed for ${consecutiveLowHydrationDays} days. Systemic blood plasma levels might be lower, increasing cardiac strain.`,
      });
    }

    return {
      detected: warnings.length > 0,
      warnings,
      message:
        warnings.length > 0
          ? 'Nutritional drift detected! Check your consecutive targets.'
          : 'Macronutrient trends are stable and support recovery.',
    };
  }

  /**
   * Renders structured meal plans based on custom contextual templates
   * @param {string} templateName - e.g. 'pre_race_breakfast', 'recovery_dinner', 'travel_day', 'heat_day'
   * @returns {Object} Meal suggestions and descriptions
   */
  static getMealTemplate(templateName) {
    const templates = {
      pre_race_breakfast: {
        title: 'Pre-Race Glycogen Breakfast',
        description:
          'High carb, low fiber, low fat, easy to digest breakfast to eat 2-3 hours before a race.',
        options: [
          'Large bowl of oatmeal with banana slices, honey, and a pinch of salt.',
          'Two slices of white toast with jam and a small glass of orange juice.',
          'White rice cooked with maple syrup and a small handful of raisins.',
        ],
        targetMacros: { carbs: '100-120g', protein: '10-15g', fat: '5g' },
      },
      recovery_dinner: {
        title: 'Optimal Glycogen & Muscle Recovery Dinner',
        description:
          'Rich in lean protein for muscle synthesis and complex carbohydrates to replenish depleted stores.',
        options: [
          'Grilled chicken breast, sweet potato mash, steamed broccoli with olive oil.',
          'Baked salmon file, wild brown rice, roasted asparagus.',
          'Tofu stir-fry with quinoa, mixed peppers, snap peas, and sesame ginger sauce.',
        ],
        targetMacros: { carbs: '80-100g', protein: '35-45g', fat: '15-20g' },
      },
      travel_day: {
        title: 'Nutrient-Dense Travel Nutrition',
        description:
          'Portable, shelf-stable, low-sodium foods to prevent bloating and keep energy consistent during travel.',
        options: [
          'Rice cakes with almond butter and honey.',
          'Homemade trail mix: pretzels, dried cherries, pumpkin seeds.',
          'Protein bars (at least 20g protein, <10g sugar) with a bottle of mineral water.',
        ],
        targetMacros: { carbs: '50g', protein: '25g', fat: '12g' },
      },
      heat_day: {
        title: 'High-Temperature Hydration & Minerals',
        description:
          'Foods high in potassium, magnesium, and sodium to offset sweat electrolyte losses.',
        options: [
          'Watermelon salad with feta cheese and mint.',
          'Coconut water smoothie with spinach and frozen mango.',
          'Salted pretzels with hummus alongside 24 oz of electrolyte fluid.',
        ],
        targetMacros: { carbs: '40g', protein: '10g', fat: '8g', electrolytes: 'high' },
      },
    };

    return templates[templateName] || templates['recovery_dinner'];
  }

  /**
   * Parses a simple estimation block or photo-description into macro counts (good enough logging mode)
   * @param {string} estimateBlock - 'light_snack' | 'recovery_dinner' | 'hydration_blast' | 'pre_race_breakfast' | 'standard_lunch'
   * @returns {Object} Estimated macro breakdown
   */
  static parseGoodEnoughLog(estimateBlock) {
    const templates = {
      light_snack: {
        calories: 250,
        carbs: 35,
        protein: 8,
        fat: 8,
        description: 'Estimated light snack',
      },
      recovery_dinner: {
        calories: 850,
        carbs: 110,
        protein: 45,
        fat: 22,
        description: 'Estimated recovery meal (high carb/protein)',
      },
      hydration_blast: {
        calories: 100,
        carbs: 22,
        protein: 0,
        fat: 0,
        hydrationOunces: 24,
        description: 'Electrolyte hydration beverage',
      },
      pre_race_breakfast: {
        calories: 500,
        carbs: 100,
        protein: 12,
        fat: 6,
        description: 'Carb-focused pre-race energy breakfast',
      },
      standard_lunch: {
        calories: 600,
        carbs: 70,
        protein: 35,
        fat: 18,
        description: 'Balanced lunch block',
      },
    };
    return templates[estimateBlock] || templates['standard_lunch'];
  }
}

module.exports = NutritionIntelligenceService;
