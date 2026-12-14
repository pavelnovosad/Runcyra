/**
 * Training Plan Generator
 *
 * Auto-generates weekly training plans that adapt to fatigue and performance
 * Recalculates daily based on current status
 */

class TrainingPlanGenerator {
  constructor() {
    this.planTemplates = {
      '5k': TrainingPlanGenerator.get5KPlanTemplate(),
      '10k': TrainingPlanGenerator.get10KPlanTemplate(),
      halfmarathon: TrainingPlanGenerator.getHalfMarathonTemplate(),
      marathon: TrainingPlanGenerator.getMarathonTemplate(),
    };
  }

  /**
   * Generate a training plan for a specific goal
   * @param {Object} goalConfig - Goal configuration
   * @returns {Object} Complete training plan
   */
  static generatePlan(goalConfig) {
    const {
      targetDistance,
      targetTime,
      currentFitness,
      weeksUntilGoal,
      trainingDays = [1, 2, 3, 4, 5, 6],
      injuryRisk = 'low',
    } = goalConfig;

    // Adjust plan based on current fitness and goal
    const plan = this.buildMesocycle(targetDistance, weeksUntilGoal, currentFitness, injuryRisk);

    return {
      goalDistance: targetDistance,
      targetTime,
      weeksUntilGoal,
      weeks: plan,
      estimatedDate: this.calculateGoalDate(weeksUntilGoal),
      principles: this.getTrainingPrinciples(targetDistance),
    };
  }

  static buildMesocycle(distance, weeks, fitness, injuryRisk) {
    const weekTemplates = {
      '5k': this.get5KWeekTemplates(fitness.level),
      '10k': this.get10KWeekTemplates(fitness.level),
      halfmarathon: this.getHalfMarathonTemplates(fitness.level),
      marathon: this.getMarathonTemplates(fitness.level),
    };

    const templates = weekTemplates[distance] || weekTemplates['5k'];

    // Adjust for injury risk
    let adjustedTemplates = templates;
    if (injuryRisk === 'high') {
      adjustedTemplates = this.reduceIntensityForInjuryRisk(templates);
    }

    // Build weeks with progressive overload
    return this.progressiveWeeks(adjustedTemplates, weeks);
  }

  static progressiveWeeks(templates, totalWeeks) {
    const weeks = [];
    let weekNum = 1;

    // Base phase (weeks 1-3)
    for (let i = 0; i < Math.min(3, totalWeeks); i++) {
      weeks.push(this.customizeWeek(templates.baseWeek, weekNum++, totalWeeks));
    }

    // Build phase (weeks 4-6)
    if (totalWeeks > 3) {
      for (let i = 0; i < Math.min(3, totalWeeks - 3); i++) {
        weeks.push(this.customizeWeek(templates.buildWeek, weekNum++, totalWeeks));
      }
    }

    // Peak phase (final weeks)
    if (totalWeeks > 6) {
      for (let i = 0; i < totalWeeks - 6; i++) {
        weeks.push(this.customizeWeek(templates.peakWeek, weekNum++, totalWeeks));
      }
    }

    // Taper phase (final 2 weeks)
    const taperWeeks = Math.min(2, totalWeeks);
    for (let i = 0; i < taperWeeks; i++) {
      weeks.push(this.customizeWeek(templates.taperWeek, weekNum++, totalWeeks));
    }

    return weeks;
  }

  static customizeWeek(template, weekNum, totalWeeks) {
    // Apply progressive overload
    const loadMultiplier = 1 + (weekNum - 1) * 0.03; // 3% progressive per week

    return {
      weekNumber: weekNum,
      focus: template.focus,
      days: template.days.map((day) => ({
        ...day,
        duration: day.duration ? Math.round(day.duration * loadMultiplier) : undefined,
      })),
      totalLoad: Math.round(template.baseLoad * loadMultiplier),
      recovery: weekNum % 4 === 0, // Every 4th week is recovery
    };
  }

  // 5K Training Plan Templates
  static get5KWeekTemplates(fitnessLevel) {
    const baseVolume = fitnessLevel === 'beginner' ? 30 : fitnessLevel === 'intermediate' ? 45 : 60;

    return {
      baseWeek: {
        focus: 'Aerobic Base',
        baseLoad: baseVolume,
        days: [
          { day: 'Monday', type: 'rest', description: 'Complete rest or cross-training' },
          {
            day: 'Tuesday',
            type: 'intervals',
            name: 'VO2max Intervals',
            duration: baseVolume * 0.5,
            intensity: 'high',
            description: '6-8 x 800m at 5K pace with 400m jog recovery',
          },
          {
            day: 'Wednesday',
            type: 'easy',
            name: 'Recovery Run',
            duration: baseVolume * 0.4,
            intensity: 'low',
            description: 'Easy conversational pace',
          },
          {
            day: 'Thursday',
            type: 'tempo',
            name: 'Tempo Run',
            duration: baseVolume * 0.55,
            intensity: 'medium',
            description: '20-25 min at threshold pace',
          },
          { day: 'Friday', type: 'rest', description: 'Rest or yoga/mobility' },
          {
            day: 'Saturday',
            type: 'long',
            name: 'Long Run',
            duration: baseVolume * 0.8,
            intensity: 'moderate',
            description: 'Easy pace, focus on time on feet',
          },
          {
            day: 'Sunday',
            type: 'easy',
            name: 'Recovery Run',
            duration: baseVolume * 0.3,
            intensity: 'low',
            description: 'Very easy, movement-based',
          },
        ],
      },
      buildWeek: {
        focus: 'Speed Development',
        baseLoad: baseVolume * 1.1,
        days: [
          { day: 'Monday', type: 'rest' },
          {
            day: 'Tuesday',
            type: 'intervals',
            name: '5K Pace Intervals',
            duration: baseVolume * 0.55,
            intensity: 'high',
            description: '5 x 1km at 5K pace, 90s recovery',
          },
          { day: 'Wednesday', type: 'easy', duration: baseVolume * 0.35, intensity: 'low' },
          {
            day: 'Thursday',
            type: 'tempo',
            name: 'Progressive Tempo',
            duration: baseVolume * 0.5,
            intensity: 'medium',
            description: 'Build from easy to threshold over 25 min',
          },
          { day: 'Friday', type: 'rest' },
          {
            day: 'Saturday',
            type: 'long',
            name: 'Long Run',
            duration: baseVolume * 0.9,
            intensity: 'moderate',
          },
          { day: 'Sunday', type: 'easy', duration: baseVolume * 0.3, intensity: 'low' },
        ],
      },
      peakWeek: {
        focus: 'Race Simulation',
        baseLoad: baseVolume * 1.15,
        days: [
          { day: 'Monday', type: 'rest' },
          {
            day: 'Tuesday',
            type: 'intervals',
            name: 'Speed Play',
            duration: baseVolume * 0.5,
            intensity: 'high',
            description: '8-10 x 30s fast/90s easy (cruise控制的快跑)',
          },
          { day: 'Wednesday', type: 'easy', duration: baseVolume * 0.35, intensity: 'low' },
          {
            day: 'Thursday',
            type: 'tempo',
            name: 'Race Pace',
            duration: baseVolume * 0.45,
            intensity: 'high',
            description: '15 min at target 5K pace',
          },
          { day: 'Friday', type: 'rest' },
          {
            day: 'Saturday',
            type: 'long',
            name: 'Progressive Long',
            duration: baseVolume * 0.7,
            intensity: 'moderate',
            description: 'Start easy, finish at goal 5K pace',
          },
          { day: 'Sunday', type: 'easy', duration: baseVolume * 0.25, intensity: 'low' },
        ],
      },
      taperWeek: {
        focus: 'Final Preparation',
        baseLoad: baseVolume * 0.6,
        days: [
          { day: 'Monday', type: 'rest' },
          {
            day: 'Tuesday',
            type: 'intervals',
            name: 'Sharpening',
            duration: baseVolume * 0.3,
            intensity: 'medium',
            description: '4 x 400m at 5K pace, full recovery',
          },
          { day: 'Wednesday', type: 'easy', duration: baseVolume * 0.25, intensity: 'low' },
          { day: 'Thursday', type: 'rest' },
          {
            day: 'Friday',
            type: 'easy',
            name: 'Pre-race Run',
            duration: 20,
            intensity: 'very_low',
            description: 'Easy 20 min, a few strides',
          },
          { day: 'Saturday', type: 'rest' },
          {
            day: 'Sunday',
            type: 'race',
            name: 'RACE DAY',
            duration: 0,
            intensity: 'max',
            description: 'Give it everything!',
          },
        ],
      },
    };
  }

  static get5KPlanTemplate() {
    return this.get5KWeekTemplates('intermediate');
  }

  static get10KWeekTemplates(fitnessLevel) {
    const base = this.get5KWeekTemplates(fitnessLevel);
    // Modify for 10K specificity
    return {
      baseWeek: {
        ...base.baseWeek,
        focus: '10K Base Building',
        days: base.baseWeek.days.map((d) => {
          if (d.type === 'intervals') {
            return {
              ...d,
              name: '10K Pace Intervals',
              description: '5-6 x 1km at 10K pace, 90s recovery',
            };
          }
          return d;
        }),
      },
      buildWeek: base.buildWeek,
      peakWeek: base.peakWeek,
      taperWeek: base.taperWeek,
    };
  }

  static get10KPlanTemplate() {
    return this.get10KWeekTemplates('intermediate');
  }

  static getHalfMarathonTemplates(fitnessLevel) {
    const baseVolume = fitnessLevel === 'beginner' ? 40 : fitnessLevel === 'intermediate' ? 55 : 75;

    return {
      baseWeek: {
        focus: 'Aerobic Development',
        baseLoad: baseVolume,
        days: [
          { day: 'Monday', type: 'rest' },
          {
            day: 'Tuesday',
            type: 'tempo',
            name: 'Threshold Run',
            duration: baseVolume * 0.5,
            intensity: 'medium',
            description: '25-30 min at half marathon pace',
          },
          { day: 'Wednesday', type: 'easy', duration: baseVolume * 0.35, intensity: 'low' },
          {
            day: 'Thursday',
            type: 'intervals',
            name: 'Speed Development',
            duration: baseVolume * 0.4,
            intensity: 'high',
            description: '6 x 3 min at 5K pace, 90s recovery',
          },
          { day: 'Friday', type: 'rest' },
          {
            day: 'Saturday',
            type: 'long',
            name: 'Long Run',
            duration: baseVolume * 1.0,
            intensity: 'moderate',
            description: 'Build to 18-20 km at easy pace',
          },
          { day: 'Sunday', type: 'easy', duration: baseVolume * 0.3, intensity: 'low' },
        ],
      },
      buildWeek: {
        focus: 'Building Endurance',
        baseLoad: baseVolume * 1.1,
        days: [
          { day: 'Monday', type: 'rest' },
          {
            day: 'Tuesday',
            type: 'tempo',
            name: 'Progressive Tempo',
            duration: baseVolume * 0.5,
            intensity: 'medium',
            description: '30 min building to half marathon pace',
          },
          { day: 'Wednesday', type: 'easy', duration: baseVolume * 0.3, intensity: 'low' },
          {
            day: 'Thursday',
            type: 'intervals',
            name: 'VO2max',
            duration: baseVolume * 0.45,
            intensity: 'high',
            description: '5 x 1km at 5K pace',
          },
          { day: 'Friday', type: 'rest' },
          {
            day: 'Saturday',
            type: 'long',
            name: 'Long Run',
            duration: baseVolume * 1.1,
            intensity: 'moderate',
            description: '2 hr+ at conversational pace',
          },
          { day: 'Sunday', type: 'easy', duration: baseVolume * 0.25, intensity: 'low' },
        ],
      },
      peakWeek: {
        focus: 'Race Specificity',
        baseLoad: baseVolume * 1.15,
        days: [
          { day: 'Monday', type: 'rest' },
          {
            day: 'Tuesday',
            type: 'tempo',
            name: 'Race Pace',
            duration: baseVolume * 0.4,
            intensity: 'high',
            description: '30 min at half marathon goal pace',
          },
          { day: 'Wednesday', type: 'easy', duration: baseVolume * 0.3, intensity: 'low' },
          {
            day: 'Thursday',
            type: 'intervals',
            name: 'Speed',
            duration: baseVolume * 0.35,
            intensity: 'high',
            description: '6 x 800m at 5K pace',
          },
          { day: 'Friday', type: 'rest' },
          {
            day: 'Saturday',
            type: 'long',
            name: 'Race Simulation',
            duration: baseVolume * 0.9,
            intensity: 'moderate',
            description: '16-18 km with last 5km at goal pace',
          },
          { day: 'Sunday', type: 'easy', duration: baseVolume * 0.25, intensity: 'low' },
        ],
      },
      taperWeek: {
        focus: 'Final Preparation',
        baseLoad: baseVolume * 0.5,
        days: [
          { day: 'Monday', type: 'rest' },
          {
            day: 'Tuesday',
            type: 'tempo',
            name: 'Final Sharpening',
            duration: baseVolume * 0.25,
            intensity: 'medium',
            description: '20 min with 10 min at goal pace',
          },
          { day: 'Wednesday', type: 'easy', duration: baseVolume * 0.2, intensity: 'low' },
          { day: 'Thursday', type: 'rest' },
          {
            day: 'Friday',
            type: 'easy',
            name: 'Pre-race',
            duration: 25,
            intensity: 'very_low',
            description: 'Easy run with 4 strides',
          },
          { day: 'Saturday', type: 'rest' },
          { day: 'Sunday', type: 'race', name: 'RACE DAY', duration: 0, intensity: 'max' },
        ],
      },
    };
  }

  static getHalfMarathonTemplate() {
    return this.getHalfMarathonTemplates('intermediate');
  }

  static getMarathonTemplates(fitnessLevel) {
    const baseVolume = fitnessLevel === 'beginner' ? 50 : fitnessLevel === 'intermediate' ? 70 : 95;

    return {
      baseWeek: {
        focus: 'Foundation',
        baseLoad: baseVolume,
        days: [
          { day: 'Monday', type: 'rest' },
          {
            day: 'Tuesday',
            type: 'tempo',
            name: 'Marathon Pace',
            duration: baseVolume * 0.45,
            intensity: 'medium',
            description: '30-35 min at marathon goal pace',
          },
          { day: 'Wednesday', type: 'easy', duration: baseVolume * 0.3, intensity: 'low' },
          {
            day: 'Thursday',
            type: 'intervals',
            name: 'Aerobic Power',
            duration: baseVolume * 0.4,
            intensity: 'high',
            description: '5 x 3 min at 10K pace, 90s recovery',
          },
          { day: 'Friday', type: 'rest' },
          {
            day: 'Saturday',
            type: 'long',
            name: 'Long Run',
            duration: baseVolume * 1.2,
            intensity: 'moderate',
            description: '2.5-3 hr easy, focus on nutrition practice',
          },
          { day: 'Sunday', type: 'easy', duration: baseVolume * 0.25, intensity: 'low' },
        ],
      },
      buildWeek: {
        focus: 'Building Mileage',
        baseLoad: baseVolume * 1.1,
        days: [
          { day: 'Monday', type: 'rest' },
          {
            day: 'Tuesday',
            type: 'tempo',
            name: 'Progressive',
            duration: baseVolume * 0.45,
            intensity: 'medium',
            description: '40 min building from easy to marathon pace',
          },
          { day: 'Wednesday', type: 'easy', duration: baseVolume * 0.25, intensity: 'low' },
          {
            day: 'Thursday',
            type: 'intervals',
            name: 'Speed',
            duration: baseVolume * 0.35,
            intensity: 'high',
            description: '6-8 x 1km at 5K pace',
          },
          { day: 'Friday', type: 'rest' },
          {
            day: 'Saturday',
            type: 'long',
            name: 'Long Run',
            duration: baseVolume * 1.3,
            intensity: 'moderate',
            description: '3+ hours, practice race nutrition',
          },
          { day: 'Sunday', type: 'easy', duration: baseVolume * 0.3, intensity: 'low' },
        ],
      },
      peakWeek: {
        focus: 'Peak Fitness',
        baseLoad: baseVolume * 1.15,
        days: [
          { day: 'Monday', type: 'rest' },
          {
            day: 'Tuesday',
            type: 'tempo',
            name: 'MP Simulator',
            duration: baseVolume * 0.4,
            intensity: 'high',
            description: '40 min including 20 min at marathon goal pace',
          },
          { day: 'Wednesday', type: 'easy', duration: baseVolume * 0.25, intensity: 'low' },
          {
            day: 'Thursday',
            type: 'intervals',
            name: 'Final Speed',
            duration: baseVolume * 0.3,
            intensity: 'high',
            description: '5 x 1 mile at 10K pace',
          },
          { day: 'Friday', type: 'rest' },
          {
            day: 'Saturday',
            type: 'long',
            name: 'Final Long Run',
            duration: baseVolume * 0.9,
            intensity: 'moderate',
            description: '2-2.5 hr, last 10K at goal marathon pace',
          },
          { day: 'Sunday', type: 'easy', duration: baseVolume * 0.2, intensity: 'low' },
        ],
      },
      taperWeek: {
        focus: 'Marathon Taper',
        baseLoad: baseVolume * 0.55,
        days: [
          { day: 'Monday', type: 'rest' },
          {
            day: 'Tuesday',
            type: 'tempo',
            name: 'Sharpening',
            duration: baseVolume * 0.25,
            intensity: 'medium',
            description: '30 min with 20 min at marathon pace',
          },
          { day: 'Wednesday', type: 'easy', duration: baseVolume * 0.2, intensity: 'low' },
          { day: 'Thursday', type: 'rest' },
          {
            day: 'Friday',
            type: 'easy',
            name: 'Final Run',
            duration: 30,
            intensity: 'very_low',
            description: '30 min very easy, a few strides',
          },
          { day: 'Saturday', type: 'rest' },
          {
            day: 'Sunday',
            type: 'race',
            name: 'RACE DAY',
            duration: 0,
            intensity: 'max',
            description: "You've done the work. Execute your plan!",
          },
        ],
      },
    };
  }

  static getMarathonTemplate() {
    return this.getMarathonTemplates('intermediate');
  }

  static reduceIntensityForInjuryRisk(templates) {
    // Reduce high-intensity work by 30%, increase recovery
    const modified = {};
    for (const [phase, week] of Object.entries(templates)) {
      modified[phase] = {
        ...week,
        baseLoad: week.baseLoad * 0.85,
        days: week.days.map((day) => {
          if (day.type === 'intervals') {
            return { ...day, duration: (day.duration || 0) * 0.8 };
          }
          return day;
        }),
      };
    }
    return modified;
  }

  static calculateGoalDate(weeksUntilGoal) {
    const date = new Date();
    date.setDate(date.getDate() + weeksUntilGoal * 7);
    return date.toISOString().split('T')[0];
  }

  static getTrainingPrinciples(distance) {
    const principles = {
      '5k': [
        'VO2max development is key',
        'Speed work 2x per week',
        'Recovery is essential for speed',
        'Quality over quantity',
      ],
      '10k': [
        'Balance speed and endurance',
        'Threshold pace is critical',
        'Build aerobic base',
        'Race-specific sharpening',
      ],
      halfmarathon: [
        'Aerobic endurance foundation',
        'Race pace practice',
        'Long runs build stamina',
        'Progressive training',
      ],
      marathon: [
        'High volume tolerance',
        'Fat adaptation',
        'Practice nutrition',
        'Mental preparation',
      ],
    };
    return principles[distance] || principles['5k'];
  }

  /**
   * Adapt plan based on current fatigue, HRV, sleep, weather, and upcoming races
   * @param {Object} plan - Current plan
   * @param {Object} currentStatus - Today's status telemetry
   * @returns {Object} Adapted plan for today
   */
  static adaptDailyPlan(plan, currentStatus = {}) {
    const {
      fatigueLevel = 50,
      formScore = 50,
      recentLoad = 250,
      hrv = 60,
      sleepQuality = 75,
      sleepHours = 7.5,
      missedSessions = 0,
      weather = {},
      upcomingRace = null,
    } = currentStatus;

    // Get today's workout
    let todayWorkout;
    const dayOfWeek = new Date().getDay();
    const dayNames = ['Sunday', 'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday'];
    const todayName = dayNames[dayOfWeek];

    if (plan && Array.isArray(plan.days)) {
      todayWorkout = plan.days.find((d) => d.day === todayName) || plan.days[0];
    } else if (plan && plan.days) {
      todayWorkout = plan.days[todayName] || plan.days[0];
    } else {
      todayWorkout = {
        day: todayName,
        type: 'easy',
        duration: 30,
        intensity: 'low',
        name: 'Recovery Run',
      };
    }

    if (todayWorkout.type === 'rest') {
      return {
        ...todayWorkout,
        adjusted: false,
        reason: 'Rest day. Recovery remains top priority.',
      };
    }

    let durationMultiplier = 1.0;
    let intensityChange = 'maintain';
    const reasons = [];

    // 1. Fatigue check
    if (fatigueLevel > 75) {
      durationMultiplier *= 0.65;
      intensityChange = 'reduce';
      reasons.push('Elevated fatigue level');
    } else if (fatigueLevel > 60) {
      durationMultiplier *= 0.8;
      intensityChange = 'reduce';
      reasons.push('Moderate fatigue accumulation');
    }

    // 2. HRV check
    if (hrv < 45) {
      durationMultiplier *= 0.85;
      if (intensityChange !== 'reduce') intensityChange = 'reduce';
      reasons.push('Depressed heart rate variability (HRV)');
    }

    // 3. Sleep check
    if (sleepHours < 6.0 || sleepQuality < 50) {
      durationMultiplier *= 0.8;
      if (intensityChange !== 'reduce') intensityChange = 'reduce';
      reasons.push('Inadequate or disrupted sleep');
    }

    // 4. Missed Sessions check
    if (missedSessions > 1 && todayWorkout.intensity === 'high') {
      intensityChange = 'reduce';
      durationMultiplier *= 0.9;
      reasons.push('Multiple missed workouts: avoiding acute strain spike');
    }

    // 5. Extreme weather adjustments
    if (weather.tempCelsius && (weather.tempCelsius > 32 || weather.tempCelsius < -5)) {
      durationMultiplier *= 0.75;
      reasons.push(`Extreme temperature (${weather.tempCelsius}°C)`);
    }

    // 6. Upcoming race check (Taper enforcement)
    if (upcomingRace && upcomingRace.daysUntil <= 14) {
      const taperFactor = upcomingRace.daysUntil <= 7 ? 0.5 : 0.75;
      if (durationMultiplier > taperFactor) {
        durationMultiplier = taperFactor;
      }
      intensityChange = 'maintain_taper';
      reasons.push(`Race approaching in ${upcomingRace.daysUntil} days: enforcing taper`);
    }

    // Calculate final duration
    let finalDuration = todayWorkout.duration
      ? Math.round(todayWorkout.duration * durationMultiplier)
      : 30;
    if (finalDuration < 15 && todayWorkout.type !== 'rest') {
      finalDuration = 15;
    }

    const isAdjusted = reasons.length > 0;

    return {
      ...todayWorkout,
      duration: finalDuration,
      adjusted: isAdjusted,
      reason: isAdjusted ? `Adapted plan: ${reasons.join(', ')}` : 'Normal training state',
      modifications: isAdjusted
        ? [
            {
              field: 'duration',
              original: todayWorkout.duration,
              current: finalDuration,
              multiplier: Math.round(durationMultiplier * 100) / 100,
            },
            { field: 'intensity', action: intensityChange },
          ]
        : [],
    };
  }

  /**
   * Determine training maturity level
   * @param {Object} athleteProfile - User profile / training statistics
   * @returns {Object} Maturity status details
   */
  static getTrainingMaturity(athleteProfile = {}) {
    const { loggedWorkoutsCount = 0, weeksActive = 0, consistencyScore = 0.5 } = athleteProfile;

    let level = 'new athlete';
    let description = 'App is in onboarding state and gathering initial baseline biometrics.';
    let trustFactor = 0.6;

    if (loggedWorkoutsCount > 30 && weeksActive > 8 && consistencyScore > 0.7) {
      level = 'trustworthy personalization';
      description =
        'Robust training history. AI models can safely perform highly personalized adjustments.';
      trustFactor = 0.95;
    } else if (loggedWorkoutsCount > 10 && weeksActive > 3) {
      level = 'learning phase';
      description =
        'Learning baseline responses. System is refining pacing and recovery boundaries.';
      trustFactor = 0.8;
    }

    return {
      level,
      description,
      trustFactor,
      loggedWorkoutsCount,
      weeksActive,
    };
  }

  /**
   * Determine athlete typology based on historical metrics
   * @param {Object} trainingLogs - Recent logged runs
   * @returns {Object} Typology profiling
   */
  static getAthleteTypology(trainingLogs = {}) {
    const {
      adherenceRate = 0.8,
      avgSleepHours = 7.5,
      vo2Max = 50,
      recentInjuryCount = 0,
      highIntensityHeartRateRatio = 0.3,
    } = trainingLogs;

    let primaryType = 'highly consistent';
    let traits = ['Adheres well to scheduled plans', 'Steady aerobic development'];

    if (avgSleepHours < 7.0) {
      primaryType = 'low sleep resilience';
      traits = [
        'High fatigue spikes when sleep is insufficient',
        'Prone to cardiovascular drift under sleep restriction',
      ];
    } else if (recentInjuryCount > 1) {
      primaryType = 'fragile but talented';
      traits = [
        'High VO2max efficiency but vulnerable to overload',
        'Requires strictly enforced rest days',
      ];
    } else if (highIntensityHeartRateRatio > 0.4) {
      primaryType = 'speed-biased';
      traits = [
        'Performs exceptionally well in threshold workouts',
        'Faster cardiovascular drift on long runs',
      ];
    } else if (adherenceRate > 0.9) {
      primaryType = 'highly consistent';
      traits = ['Excellent compliance', 'Predictable adaptation curve'];
    } else {
      primaryType = 'endurance-biased';
      traits = ['High volume tolerance', 'Prefers steady-state zone 2 intensity'];
    }

    return {
      primaryType,
      traits,
      biometricsSummary: {
        adherenceRate,
        avgSleepHours,
        vo2Max,
        recentInjuryCount,
      },
    };
  }

  /**
   * Handle missed workout rescheduling and plan restructuring
   * @param {Object} plan - Training plan containing weekly array
   * @param {number} weekNum - The week number (1-indexed)
   * @param {string} dayName - Name of the day
   * @param {string} recoveryChoice - 'reschedule' | 'shorten' | 'delete' | 'shift'
   * @returns {Object} Updated training plan
   */
  static handleMissedSession(plan, weekNum, dayName, recoveryChoice) {
    if (!plan || !plan.weeks) return plan;

    const weekIndex = plan.weeks.findIndex((w) => w.weekNumber === weekNum);
    if (weekIndex === -1) return plan;

    const week = plan.weeks[weekIndex];
    const dayIndex = week.days.findIndex((d) => d.day.toLowerCase() === dayName.toLowerCase());
    if (dayIndex === -1) return plan;

    const missedWorkout = week.days[dayIndex];
    const updatedWeeks = [...plan.weeks];
    const updatedDays = [...week.days];

    // Mark as missed
    updatedDays[dayIndex] = { ...missedWorkout, status: 'missed' };

    let actionTaken = '';

    if (recoveryChoice === 'reschedule') {
      const restDayIndex = updatedDays.findIndex((d, idx) => idx > dayIndex && d.type === 'rest');
      if (restDayIndex !== -1) {
        updatedDays[restDayIndex] = {
          ...missedWorkout,
          day: updatedDays[restDayIndex].day,
          rescheduledFrom: dayName,
          status: 'rescheduled',
        };
        actionTaken = `Rescheduled missed ${missedWorkout.name || missedWorkout.type} to ${updatedDays[restDayIndex].day}`;
      } else {
        actionTaken = `No rest days left in week. Missed session deleted.`;
      }
    } else if (recoveryChoice === 'shorten') {
      const nextActiveIndex = updatedDays.findIndex(
        (d, idx) => idx > dayIndex && d.type !== 'rest'
      );
      if (nextActiveIndex !== -1) {
        const nextWorkout = updatedDays[nextActiveIndex];
        if (nextWorkout.duration) {
          updatedDays[nextActiveIndex] = {
            ...nextWorkout,
            duration: Math.round(nextWorkout.duration * 0.8),
            description:
              `${nextWorkout.description || ''} (Shortened by 20% to compensate for missed session)`.trim(),
          };
          actionTaken = `Shortened next workout (${nextWorkout.day}) by 20% to manage load.`;
        }
      } else {
        actionTaken = `No upcoming workouts in the current week to shorten.`;
      }
    } else if (recoveryChoice === 'shift') {
      for (let i = updatedDays.length - 1; i > dayIndex + 1; i--) {
        const prevDayData = updatedDays[i - 1];
        updatedDays[i] = {
          ...prevDayData,
          day: updatedDays[i].day,
        };
      }
      if (dayIndex + 1 < updatedDays.length) {
        updatedDays[dayIndex + 1] = {
          day: updatedDays[dayIndex + 1].day,
          type: 'rest',
          description: 'Inserted recovery day due to missed session shift',
        };
      }
      actionTaken = `Shifted remaining workouts in the week forward by 1 day.`;
    } else {
      actionTaken = `Missed workout deleted from training plan.`;
    }

    updatedWeeks[weekIndex] = {
      ...week,
      days: updatedDays,
    };

    return {
      ...plan,
      weeks: updatedWeeks,
      missedSessionAction: {
        weekNumber: weekNum,
        day: dayName,
        choice: recoveryChoice,
        details: actionTaken,
      },
    };
  }

  /**
   * Assess and grade finished run based on pacing drift and HR zones
   * @param {Object} actualMetrics - { duration, distance, avgHeartRate, avgPace, hrDrift }
   * @param {Object} plannedMetrics - { duration, intensity, type }
   * @returns {Object} Quality grade and recommendations
   */
  static gradeSession(actualMetrics = {}, plannedMetrics = {}) {
    const { duration = 0, hrDrift = 0 } = actualMetrics;
    const { duration: plannedDuration = 30, intensity = 'medium' } = plannedMetrics;

    if (duration === 0) {
      return { grade: 'incomplete', description: 'Session was not logged or duration is zero.' };
    }

    const completionRatio = duration / plannedDuration;

    let grade = 'underperformed but acceptable';
    let description = 'Workout completed with moderate deviation from target guidelines.';

    if (completionRatio >= 0.9 && completionRatio <= 1.15) {
      if (hrDrift > 10) {
        grade = 'junk fatigue session';
        description =
          'Completed scheduled duration, but high cardiac drift (>10%) indicates overreaching and accumulated fatigue.';
      } else {
        grade = 'nailed it';
        description =
          intensity === 'high'
            ? 'Excellent execution! Maintained required intensity and target duration perfectly.'
            : 'Perfect execution of target aerobic duration.';
      }
    } else if (completionRatio < 0.6) {
      grade = 'red flag effort';
      description =
        'Severe under-completion. Session cut short. Check for acute pain, injury, or underlying systemic exhaustion.';
    } else if (completionRatio > 1.25) {
      grade = 'red flag effort';
      description =
        'Exceeded planned volume by >25%. High risk of building junk fatigue and compromising upcoming key workouts.';
    }

    return {
      grade,
      description,
      metrics: {
        completionRatio: Math.round(completionRatio * 100) / 100,
        hrDriftPercent: hrDrift,
      },
    };
  }

  /**
   * Generates post-workout analytics reflection summary
   * @param {Object} actualMetrics - Completed workout data
   * @param {Object} plannedMetrics - Planned workout target
   * @returns {Object} Reflection insights
   */
  static generatePostWorkoutReflection(actualMetrics = {}, plannedMetrics = {}) {
    const grading = this.gradeSession(actualMetrics, plannedMetrics);
    const { hrDrift = 0 } = actualMetrics;

    let recoveryImpact = 'Standard recovery required. Resume scheduled plan tomorrow.';
    let recommendation = 'Keep fueling balanced and sleep 7.5+ hours.';

    if (grading.grade === 'junk fatigue session') {
      recoveryImpact =
        'High cardiac drift indicates systemic stress. Autonomic nervous system needs 36-48 hours of recovery.';
      recommendation =
        "Suggest replacing tomorrow's training with a complete rest day or a very easy Zone 1 recovery session.";
    } else if (grading.grade === 'red flag effort') {
      recoveryImpact =
        'Abnormal session ending or volume overload. Muscle and endocrine systems need deep restoration.';
      recommendation =
        'Enforce a rest day. Focus on hydration, low-impact stretching, and 9+ hours of sleep.';
    } else if (grading.grade === 'nailed it') {
      recoveryImpact = 'Healthy adaptation response. Recovery curve is positive.';
      recommendation = "Awesome work! Tomorrow's session can proceed as scheduled.";
    }

    return {
      grade: grading.grade,
      summary: grading.description,
      recoveryImpact,
      recommendation,
      insights: {
        driftType: hrDrift > 8 ? 'Elevated cardiac drift' : 'Stable cardiovascular response',
        driftDetails:
          hrDrift > 8
            ? 'Heart rate drifted upwards in the second half of the workout without an increase in pace. This points to dehydration or fatigue.'
            : 'Heart rate remained stable relative to pacing, showing a strong cardiovascular steady state.',
      },
    };
  }

  /**
   * Coach style preferences and compliance memory simulation
   * @param {Object} historicalCompliance - Historical logs of plan compliance
   * @returns {Object} Coaching style preferences
   */
  static getCoachPreferenceMemory(historicalCompliance = {}) {
    const {
      completedCount = 0,
      totalCount = 0,
      directFeedbackOpenRate = 0.8,
      explanationClickRate = 0.2,
    } = historicalCompliance;

    const complianceRate = totalCount > 0 ? completedCount / totalCount : 0.8;

    let preferredStyle = 'science coach';
    let description = 'Athlete responds well to physiological reasoning and research-backed data.';

    if (complianceRate < 0.6) {
      preferredStyle = 'gentle recovery coach';
      description =
        'Athlete has lower compliance. Use gentle, encouragement-focused guidance emphasizing rest and mental wellbeing.';
    } else if (directFeedbackOpenRate > 0.7 && explanationClickRate < 0.3) {
      preferredStyle = 'concise coach';
      description = 'Athlete prefers direct, brief recommendations with minimal background text.';
    } else if (complianceRate > 0.85) {
      preferredStyle = 'race-day coach';
      description =
        'Highly consistent athlete. Use high-performance tips, pacing strategies, and active goal-oriented language.';
    }

    return {
      preferredStyle,
      description,
      complianceRate: Math.round(complianceRate * 100) / 100,
    };
  }
}

module.exports = TrainingPlanGenerator;
