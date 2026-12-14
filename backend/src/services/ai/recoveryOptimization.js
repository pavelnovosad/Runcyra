/**
 * Recovery Optimization Engine
 *
 * Recommends rest days, active recovery, deload weeks
 * Sleep optimization and recovery strategies
 */

class RecoveryOptimizationEngine {
  /**
   * Determine optimal recovery recommendations
   * @param {Object} athleteStatus - Current athlete status
   * @returns {Object} Recovery plan
   */
  static getRecoveryRecommendation(athleteStatus) {
    const {
      fatigueScore,
      formScore,
      daysSinceLastRest,
      trainingLoad7Days,
      trainingLoad28Days,
      sleepQuality,
      sleepHours,
      stressLevel,
      upcomingRaces,
    } = athleteStatus;

    let recoveryType = 'maintenance';
    let priority = 'low';

    // High priority recovery triggers
    if (fatigueScore > 75 || formScore < 30) {
      recoveryType = 'mandatory_rest';
      priority = 'high';
    } else if (fatigueScore > 60 || daysSinceLastRest > 7) {
      recoveryType = 'active_recovery';
      priority = 'medium';
    } else if (fatigueScore > 45 && stressLevel > 7) {
      recoveryType = 'stress_recovery';
      priority = 'medium';
    } else if (upcomingRaces && upcomingRaces.length > 0) {
      // Check if peaking
      const daysToRace = upcomingRaces[0].daysUntil;
      if (daysToRace <= 14 && daysToRace > 7) {
        recoveryType = 'taper';
        priority = 'medium';
      } else if (daysToRace <= 7) {
        recoveryType = 'race_pace';
        priority = 'high';
      }
    }

    return {
      type: recoveryType,
      priority,
      recommendedActions: this.getRecoveryActions(recoveryType, athleteStatus),
      duration: this.getRecoveryDuration(recoveryType, fatigueScore),
      rationale: this.getRecoveryRationale(recoveryType, athleteStatus),
    };
  }

  static getRecoveryActions(type, status) {
    const actions = {
      mandatory_rest: [
        {
          action: 'complete_rest',
          description: 'No training today - full rest',
          duration: '1 day',
        },
        { action: 'sleep', description: 'Target 9-10 hours of sleep', duration: 'tonight' },
        {
          action: 'nutrition',
          description: 'Prioritize anti-inflammatory foods and hydration',
          duration: 'today',
        },
      ],
      active_recovery: [
        {
          action: 'easy_activity',
          description: '30-45 min easy walk or swim',
          intensity: 'Zone 1',
        },
        {
          action: 'mobility',
          description: '15-20 min dynamic stretching or yoga',
          duration: 'today',
        },
        { action: 'sleep', description: 'Target 8-9 hours', duration: 'tonight' },
      ],
      stress_recovery: [
        {
          action: 'breathing',
          description: '10 min deep breathing or meditation',
          duration: 'daily',
        },
        {
          action: 'gentle_movement',
          description: 'Easy 20-min walk in nature',
          intensity: 'Very low',
        },
        {
          action: 'sleep_hygiene',
          description: 'Optimize sleep environment and timing',
          duration: 'tonight',
        },
      ],
      taper: [
        {
          action: 'reduce_volume',
          description: 'Reduce training volume by 40-60%',
          duration: '2 weeks',
        },
        {
          action: 'maintain_intensity',
          description: 'Keep some intensity to maintain fitness',
          duration: 'ongoing',
        },
        { action: 'sleep', description: 'Maximize sleep quality', duration: 'critical' },
      ],
      race_pace: [
        { action: 'very_light', description: 'Easy movement only', intensity: 'Zone 1-2' },
        {
          action: 'race_prep',
          description: 'Visualization and strategy review',
          duration: 'today',
        },
        {
          action: 'carb_loading',
          description: 'Increase carbohydrate intake',
          duration: '2-3 days',
        },
      ],
      maintenance: [
        {
          action: 'continue_training',
          description: 'Normal training with recovery focus',
          duration: 'ongoing',
        },
        { action: 'sleep', description: 'Maintain 8+ hours', duration: 'daily' },
        { action: 'weekly_mobility', description: 'Regular mobility work', duration: 'weekly' },
      ],
    };
    return actions[type] || actions['maintenance'];
  }

  static getRecoveryDuration(type, fatigueScore) {
    const durations = {
      mandatory_rest: Math.max(1, Math.ceil(fatigueScore / 30)),
      active_recovery: 2,
      stress_recovery: 3,
      taper: 14,
      race_pace: 7,
      maintenance: 0,
    };
    return durations[type] || 0;
  }

  static getRecoveryRationale(type, status) {
    const rationales = {
      mandatory_rest: `Fatigue is very high (${status.fatigueScore}) and form is low. Rest is essential to prevent overtraining and injury.`,
      active_recovery: `Accumulated fatigue (${status.fatigueScore}) requires a recovery day. Active recovery promotes blood flow without adding stress.`,
      stress_recovery: `High life stress combined with training load warrants extra recovery. Reducing overall stress will improve adaptation.`,
      taper: `Race in ${status.upcomingRaces?.[0]?.daysUntil || 14} days - time to reduce volume while maintaining fitness.`,
      race_pace: `Final week before race - focus on recovery and race preparation over training stress.`,
      maintenance:
        'Recovery balance is good. Continue current approach with attention to sleep and nutrition.',
    };
    return rationales[type] || rationales['maintenance'];
  }

  /**
   * Calculate optimal deload week schedule
   * @param {Object} trainingHistory - Recent training data
   * @returns {Object} Deload plan
   */
  static calculateDeloadWeek(trainingHistory) {
    const { recentLoads, currentFormScore, weeksUntilGoal } = trainingHistory;
    const avgLoad = recentLoads.reduce((a, b) => a + b, 0) / recentLoads.length;

    // Reduce load by 40-60% for deload
    const deloadTarget = avgLoad * 0.45;

    return {
      targetLoad: Math.round(deloadTarget),
      reductionPercent: 55,
      focus: 'quality_over_quantity',
      suggestions: [
        'Monday: Complete rest or very easy movement',
        'Tuesday: Short intervals at threshold pace (40% usual volume)',
        'Wednesday: Easy 30 min recovery run',
        'Thursday: Rest or cross-training',
        'Friday: 4-5 x 1 min at 5K pace with full recovery',
        'Saturday: Easy 60 min long run',
        'Sunday: Complete rest',
      ],
      rationale:
        'Deload weeks allow supercompensation - your fitness will bounce back stronger after this recovery period.',
    };
  }

  /**
   * Calculate sleep optimization recommendations
   * @param {Object} sleepData - Sleep metrics
   * @returns {Object} Sleep recommendations
   */
  static optimizeSleep(sleepData) {
    const { avgHours, qualityScore, consistency, timeInBed } = sleepData;

    const recommendations = [];
    let sleepScore = 70;

    if (avgHours < 7) {
      recommendations.push({
        area: 'duration',
        suggestion:
          'Aim for at least 8 hours in bed. Each hour of lost sleep reduces recovery capacity.',
        impact: 'high',
      });
      sleepScore -= 20;
    } else if (avgHours >= 8.5) {
      recommendations.push({
        area: 'duration',
        suggestion: 'Excellent sleep duration - maintain this consistently.',
        impact: 'positive',
      });
      sleepScore += 10;
    }

    if (qualityScore < 75) {
      recommendations.push({
        area: 'quality',
        suggestion:
          'Consider: cooling bedroom, reducing screen time before bed, avoiding caffeine after 2pm.',
        impact: 'medium',
      });
      sleepScore -= 15;
    }

    if (!consistency) {
      recommendations.push({
        area: 'timing',
        suggestion:
          'Maintain consistent sleep/wake times, even on weekends. This optimizes circadian rhythm.',
        impact: 'medium',
      });
      sleepScore -= 10;
    }

    if (timeInBed && timeInBed > avgHours + 1.5) {
      recommendations.push({
        area: 'efficiency',
        suggestion:
          'Time in bed exceeds sleep time - you may have sleep onset issues. Consider sleep hygiene improvements.',
        impact: 'medium',
      });
    }

    return {
      sleepScore: Math.max(0, Math.min(100, sleepScore)),
      recommendations,
      target: avgHours >= 8 ? 'optimal' : avgHours >= 7 ? 'adequate' : 'insufficient',
    };
  }

  /**
   * Predict recovery timeline for fatigue
   * @param {number} currentFatigue - Current fatigue score
   * @param {string} recoveryLevel - no_rest, light, moderate, complete
   * @returns {Object} Recovery projection
   */
  static predictRecoveryTimeline(currentFatigue, recoveryLevel) {
    let dailyRecovery;

    switch (recoveryLevel) {
      case 'complete':
        dailyRecovery = 8;
        break;
      case 'moderate':
        dailyRecovery = 5;
        break;
      case 'light':
        dailyRecovery = 2;
        break;
      default:
        dailyRecovery = 1;
    }

    // Calculate days to reach acceptable fatigue (<40)
    const recoveryDays = Math.ceil((currentFatigue - 40) / dailyRecovery);

    return {
      daysToAcceptable: Math.max(1, recoveryDays),
      daysToOptimal: Math.max(3, Math.ceil((currentFatigue - 25) / dailyRecovery)),
      dailyRecovery,
      projection: this.generateRecoveryProjection(currentFatigue, dailyRecovery),
    };
  }

  static generateRecoveryProjection(currentFatigue, dailyRecovery) {
    const days = [];
    let fatigue = currentFatigue;

    for (let i = 1; i <= 7; i++) {
      fatigue = Math.max(20, fatigue - dailyRecovery);
      days.push({
        day: i,
        fatigue: Math.round(fatigue),
        status:
          fatigue < 30 ? 'optimal' : fatigue < 50 ? 'good' : fatigue < 70 ? 'moderate' : 'elevated',
      });
    }

    return days;
  }

  /**
   * Calculates a 4-Axis Readiness assessment (Cardiovascular, Neuromuscular, Mental, Metabolic)
   * And detects False Readiness conflicts and risk factor evaluations.
   * @param {Object} athleteStatus - Current athlete physiological telemetry
   * @returns {Object} Comprehensive 4-axis recovery report
   */
  static calculateMultiAxisReadiness(athleteStatus = {}) {
    const {
      hrv = 65,
      restingHr = 55,
      fatigueScore = 50,
      sleepQuality = 75,
      stressLevel = 5,
      workoutLoadCount = 4,
    } = athleteStatus;

    // 1. Cardiovascular Axis ( Resting HR and HRV )
    let cardiovascular = 100 - (restingHr - 45) * 2;
    cardiovascular = Math.min(100, Math.max(10, cardiovascular + (hrv - 55)));

    // 2. Neuromuscular Axis ( Workout loads, fatigue )
    let neuromuscular = 100 - fatigueScore * 0.8 - workoutLoadCount * 4;

    // 3. Mental Axis ( Stress level )
    let mental = 100 - stressLevel * 10;

    // 4. Metabolic Axis ( Sleep quality & efficiency )
    let metabolic = sleepQuality;

    const scores = {
      cardiovascular: Math.round(Math.min(100, Math.max(10, cardiovascular))),
      neuromuscular: Math.round(Math.min(100, Math.max(10, neuromuscular))),
      mental: Math.round(Math.min(100, Math.max(10, mental))),
      metabolic: Math.round(Math.min(100, Math.max(10, metabolic))),
    };

    // False Readiness Detection
    let falseReadiness = false;
    let falseReadinessMessage = null;

    // Trigger: Subjective stress is low, but objective HRV is severely depressed
    if (stressLevel < 3 && hrv < 45) {
      falseReadiness = true;
      falseReadinessMessage =
        'False Readiness: You feel subjectively energetic, but objective HRV indicates deep autonomic stress. Rest is recommended.';
    } else if (fatigueScore < 40 && scores.neuromuscular < 55) {
      falseReadiness = true;
      falseReadinessMessage =
        'False Readiness: High muscular recovery debt detected despite low immediate fatigue. Keep intensity low today.';
    }

    // Today Risk If Ignored
    let riskFactor = 'low';
    let riskDescription = 'Adaptation is high. Low risk of injury.';
    const avgScore =
      (scores.cardiovascular + scores.neuromuscular + scores.mental + scores.metabolic) / 4;

    if (avgScore < 50) {
      riskFactor = 'critical';
      riskDescription =
        'High risk of muscular strain or overtraining if high-intensity work is performed. Injury risk elevated by 38%.';
    } else if (avgScore < 70) {
      riskFactor = 'moderate';
      riskDescription =
        'Cardiovascular reserves are adequate, but neuromuscular fatigue is rising. Keep workouts steady-state.';
    }

    return {
      scores,
      averageScore: Math.round(avgScore),
      falseReadiness: {
        detected: falseReadiness,
        message: falseReadinessMessage,
      },
      todayRisk: {
        factor: riskFactor,
        description: riskDescription,
      },
    };
  }
}

module.exports = RecoveryOptimizationEngine;
