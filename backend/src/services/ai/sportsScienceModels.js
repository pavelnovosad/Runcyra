/**
 * Core Sports Science Models for Endurance Performance
 *
 * VO2max, Lactate Threshold, Fitness Form, Training Load (TRIMP+), Fatigue Models
 */

class SportsScienceModels {
  /**
   * Calculate VO2max from running speed (m/min)
   * Formula: VO2max = (speed × 3.5) + 3.5
   * @param {number} speedMetersPerMin - Running speed in meters per minute
   * @returns {number} VO2max value
   */
  static calculateVO2max(speedMetersPerMin) {
    return speedMetersPerMin * 3.5 + 3.5;
  }

  /**
   * Calculate enhanced VO2max with adjustment factors
   * VO2max_adjusted = VO2max × terrain × fatigue × consistency × adaptation_factor × altitude_factor
   * @param {number} baseVO2max - Base VO2max value
   * @param {Object} factors - Adjustment factors
   * @returns {number} Adjusted VO2max
   */
  static calculateAdjustedVO2max(baseVO2max, factors = {}) {
    const {
      terrainFactor = 1.0, // 0.9-1.1 based on terrain
      fatigueFactor = 1.0, // 0.8-1.2 based on fatigue state
      consistencyFactor = 1.0, // 0.9-1.1 based on training consistency
      adaptationFactor = 1.0, // 0.95-1.15 based on adaptation
      altitudeFactor = 1.0, // 0.85-1.0 based on altitude
    } = factors;

    return (
      baseVO2max *
      terrainFactor *
      fatigueFactor *
      consistencyFactor *
      adaptationFactor *
      altitudeFactor
    );
  }

  /**
   * Estimate lactate threshold pace (best sustainable effort for 20-60 min)
   * @param {number} vo2max - VO2max value
   * @param {number} maxHeartRate - Maximum heart rate (optional)
   * @returns {Object} Threshold pace data
   */
  static estimateLactateThreshold(vo2max, maxHeartRate = null) {
    // Lactate threshold typically occurs at ~85-90% VO2max or ~80-85% max HR
    const vo2maxPercent = 0.88;
    const thresholdVO2 = vo2max * vo2maxPercent;

    // Convert VO2 to pace (min/km)
    // Race pace at threshold = 400m * (VO2max / VO2cost)
    // Approximate: 1 min/km VO2 cost = ~50 ml/kg/min
    const thresholdPaceMinPerKm = (vo2max / thresholdVO2) * 5; // Simplified conversion

    let heartRate = null;
    if (maxHeartRate) {
      heartRate = Math.round(maxHeartRate * 0.82);
    }

    return {
      paceMinPerKm: thresholdPaceMinPerKm.toFixed(2),
      paceMinPerMile: (thresholdPaceMinPerKm * 1.60934).toFixed(2),
      vo2maxPercent: Math.round(vo2maxPercent * 100),
      heartRate: heartRate,
      description: 'Best sustainable effort for 20-60 minutes',
    };
  }

  /**
   * Calculate training load using TRIMP+ method
   * With HR: TRIMP = duration × HR intensity × zone multiplier
   * Without HR: TRIMP = distance × pace efficiency × duration
   * @param {Object} activityData - Activity data
   * @returns {number} Training load score
   */
  static calculateTRIMP(activityData) {
    const { duration, distance, avgHeartRate, maxHeartRate, pace, heartRateZones } = activityData;

    // If heart rate data exists, use HR-based TRIMP
    if (avgHeartRate && maxHeartRate && maxHeartRate > 0) {
      const hrPercent = ((avgHeartRate - 50) / (maxHeartRate - 50)) * 100;

      // Zone multipliers (based on Edwards TL system)
      let zoneMultiplier = 1;
      if (hrPercent >= 50 && hrPercent < 60) zoneMultiplier = 1;
      else if (hrPercent >= 60 && hrPercent < 70) zoneMultiplier = 2;
      else if (hrPercent >= 70 && hrPercent < 80) zoneMultiplier = 3;
      else if (hrPercent >= 80 && hrPercent < 90) zoneMultiplier = 4;
      else if (hrPercent >= 90) zoneMultiplier = 5;

      // TRIMP calculation
      const durationHours = duration / 60;
      const trimp = durationHours * hrPercent * zoneMultiplier;

      return Math.round(trimp);
    }

    // Fallback: pace-based estimation
    // Lower pace (faster) = higher intensity
    if (pace && pace > 0) {
      const paceEfficiency = Math.max(0.5, Math.min(2.0, 5 / pace)); // 5 min/km = 1.0 efficiency
      const durationHours = duration / 60;
      return Math.round((distance * paceEfficiency * durationHours) / 100);
    }

    // Basic estimation from duration alone
    const durationHours = duration / 60;
    return Math.round(durationHours * 50);
  }

  /**
   * Calculate fitness form score
   * formScore = fitnessTrend + recoveryScore + VO2maxTrend + consistency - fatiguePenalty
   * @param {Object} metrics - Various fitness metrics
   * @returns {Object} Form score and breakdown
   */
  static calculateFormScore(metrics) {
    const {
      fitnessTrend = 0, // -10 to +10
      recoveryScore = 50, // 0-100
      vo2maxTrend = 0, // -5 to +5
      consistency = 0.5, // 0-1
      fatiguePenalty = 0, // 0-30
    } = metrics;

    const fitnessContribution = fitnessTrend * 2;
    const recoveryContribution = (recoveryScore - 50) / 5;
    const vo2maxContribution = vo2maxTrend * 3;
    const consistencyContribution = (consistency - 0.5) * 20;
    const fatigueDeduction = Math.min(fatiguePenalty, 30);

    const formScore = Math.max(
      0,
      Math.min(
        100,
        50 +
          fitnessContribution +
          recoveryContribution +
          vo2maxContribution +
          consistencyContribution -
          fatigueDeduction
      )
    );

    let formState;
    if (formScore >= 85) formState = 'Peaking';
    else if (formScore >= 70) formState = 'Fresh';
    else if (formScore >= 50) formState = 'Neutral';
    else if (formScore >= 30) formState = 'Tired';
    else formState = 'Exhausted';

    return {
      score: Math.round(formScore),
      state: formState,
      breakdown: {
        fitnessContribution: Math.round(fitnessContribution),
        recoveryContribution: Math.round(recoveryContribution * 10) / 10,
        vo2maxContribution: Math.round(vo2maxContribution),
        consistencyContribution: Math.round(consistencyContribution),
        fatigueDeduction: Math.round(fatigueDeduction),
      },
    };
  }

  /**
   * Calculate fatigue score using EWMA
   * fatigueScore = EWMA(7d load) / EWMA(28d load)
   * @param {Array} loads7Days - Training loads from last 7 days
   * @param {Array} loads28Days - Training loads from last 28 days
   * @returns {number} Fatigue score (0-100)
   */
  static calculateFatigueScore(loads7Days, loads28Days) {
    if (!loads7Days.length || !loads28Days.length) {
      return 50; // Default neutral
    }

    // EWMA with alpha = 0.5 (more weight to recent)
    const ewma7 = this.calculateEWMA(loads7Days, 0.5);
    const ewma28 = this.calculateEWMA(loads28Days, 0.3);

    // Ratio-based fatigue (higher when recent >> long-term)
    const ratio = ewma7 / (ewma28 || 1);
    const fatigue = Math.min(100, Math.max(0, ratio * 50));

    return Math.round(fatigue);
  }

  /**
   * Calculate Exponential Weighted Moving Average
   * @param {Array} values - Array of numeric values
   * @param {number} alpha - Smoothing factor (0-1)
   * @returns {number} EWMA value
   */
  static calculateEWMA(values, alpha = 0.5) {
    if (!values.length) return 0;

    let ewma = values[0];
    for (let i = 1; i < values.length; i++) {
      ewma = alpha * values[i] + (1 - alpha) * ewma;
    }
    return ewma;
  }

  /**
   * Detect training adaptation phase
   * @param {Object} trainingData - Training metrics over time
   * @returns {Object} Adaptation phase analysis
   */
  static detectAdaptationPhase(trainingData) {
    const { fitnessTrend, fatigueTrend, consistencyScore } = trainingData;

    // Phase detection logic
    let phase;
    let description;
    let recommendation;

    if (fitnessTrend > 2 && fatigueTrend < 15) {
      phase = 'improvement';
      description = 'You are in an improvement phase. Training adaptations are positive.';
      recommendation = 'Continue current training load. Progressive overload is working.';
    } else if (fitnessTrend < -2 && fatigueTrend > 20) {
      phase = 'overtraining';
      description = 'WARNING: Signs of overtraining detected.';
      recommendation = 'Reduce training load by 40-60%. Focus on recovery.';
    } else if (Math.abs(fitnessTrend) < 1 && fatigueTrend > 15) {
      phase = 'plateau';
      description = 'You are at a plateau with accumulated fatigue.';
      recommendation = 'Consider a deload week. Mix up training stimuli.';
    } else if (fitnessTrend < -2 && fatigueTrend < 10) {
      phase = 'detraining';
      description = 'Detraining detected due to inactivity.';
      recommendation = 'Gradually return to training. Rebuild base fitness.';
    } else {
      phase = 'maintenance';
      description = 'Maintaining current fitness level.';
      recommendation = 'Current training is sustainable. Add variety for continued progress.';
    }

    return {
      phase,
      description,
      recommendation,
      confidence: Math.round(Math.abs(fitnessTrend) * 10 + (100 - fatigueTrend) * 0.5),
    };
  }

  /**
   * Calculate heart rate zones based on max HR
   * @param {number} maxHR - Maximum heart rate
   * @returns {Array} HR zones with boundaries
   */
  static calculateHeartRateZones(maxHR) {
    const zones = [
      { zone: 1, name: 'Recovery', min: Math.round(maxHR * 0.5), max: Math.round(maxHR * 0.6) },
      { zone: 2, name: 'Endurance', min: Math.round(maxHR * 0.6), max: Math.round(maxHR * 0.7) },
      { zone: 3, name: 'Tempo', min: Math.round(maxHR * 0.7), max: Math.round(maxHR * 0.8) },
      { zone: 4, name: 'Threshold', min: Math.round(maxHR * 0.8), max: Math.round(maxHR * 0.9) },
      { zone: 5, name: 'VO2max', min: Math.round(maxHR * 0.9), max: maxHR },
    ];
    return zones;
  }

  /**
   * Calculate pace zones based on threshold pace
   * @param {number} thresholdPaceMinPerKm - Threshold pace in min/km
   * @returns {Array} Pace zones
   */
  static calculatePaceZones(thresholdPaceMinPerKm) {
    const zones = [
      { zone: 1, name: 'Recovery', pace: thresholdPaceMinPerKm * 1.3 },
      { zone: 2, name: 'Endurance', pace: thresholdPaceMinPerKm * 1.15 },
      { zone: 3, name: 'Tempo', pace: thresholdPaceMinPerKm * 1.05 },
      { zone: 4, name: 'Threshold', pace: thresholdPaceMinPerKm * 1.0 },
      { zone: 5, name: 'VO2max', pace: thresholdPaceMinPerKm * 0.9 },
    ];
    return zones.map((z) => ({
      ...z,
      paceMinPerKm: z.pace.toFixed(2),
      paceMinPerMile: (z.pace * 1.60934).toFixed(2),
    }));
  }
}

module.exports = SportsScienceModels;
