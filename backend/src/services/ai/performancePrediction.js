/**
 * Performance Prediction Engine
 *
 * Predicts race times for 5K, 10K, Half Marathon, Marathon
 * Uses VO2max, lactate threshold, and fatigue factors
 */

class PerformancePredictionEngine {
  /**
   * Helper to parse pace input from number (mins/km) or string ("MM:SS")
   */
  static parsePace(paceInput) {
    if (typeof paceInput === 'number') {
      return paceInput;
    }
    if (typeof paceInput === 'string') {
      const parts = paceInput.split(':');
      if (parts.length === 2) {
        const mins = parseInt(parts[0], 10);
        const secs = parseInt(parts[1], 10);
        if (!isNaN(mins) && !isNaN(secs) && secs >= 0 && secs < 60) {
          return mins + secs / 60;
        }
      }
      const parsed = parseFloat(paceInput);
      if (!isNaN(parsed)) return parsed;
    }
    return null;
  }

  /**
   * Predict race performance based on current fitness
   * @param {Object} fitnessData - Current fitness metrics
   * @returns {Object} Predictions for all distances
   */
  static predictPerformance(fitnessData = {}) {
    const data = fitnessData || {};

    // 1. Guard and clean VO2max (between 10 and 100)
    let cleanVO2max = parseFloat(data.vo2max);
    if (isNaN(cleanVO2max) || cleanVO2max <= 0) {
      cleanVO2max = 50.0; // Sensible default
    } else {
      cleanVO2max = Math.min(100, Math.max(10, cleanVO2max));
    }

    // 2. Guard and clean lactateThresholdPace (between 2.0 and 15.0 mins/km)
    const parsedPace = this.parsePace(data.lactateThresholdPace);
    let cleanPace = parsedPace;
    if (cleanPace === null || isNaN(cleanPace) || cleanPace <= 0) {
      // Estimate pace from VO2max: standard approximate relationship
      cleanPace = 300 / cleanVO2max; // e.g. VO2max 50 -> 6 mins/km threshold
    }
    cleanPace = Math.min(15.0, Math.max(2.0, cleanPace));

    // 3. Guard and clean fatigue, formScore, trainingAge
    let parsedFatigue = parseFloat(data.fatigue);
    if (isNaN(parsedFatigue)) parsedFatigue = 50;
    const cleanFatigue = Math.min(100, Math.max(0, parsedFatigue));

    let parsedForm = parseFloat(data.formScore);
    if (isNaN(parsedForm)) parsedForm = 50;
    const cleanForm = Math.min(100, Math.max(0, parsedForm));

    let parsedTrainingAge = parseInt(data.trainingAge, 10);
    if (isNaN(parsedTrainingAge)) parsedTrainingAge = 12;
    const cleanTrainingAge = Math.min(1000, Math.max(1, parsedTrainingAge));
    const recentRaceTimes = Array.isArray(data.recentRaceTimes)
      ? data.recentRaceTimes
      : Array.isArray(data.recentRaces)
        ? data.recentRaces
        : [];

    // Adjust predictions based on form and fatigue
    const formFactor = 1 + (cleanForm - 50) / 200; // 0.75 to 1.25
    const fatigueFactor = 1 + (cleanFatigue - 50) / 100; // 0.5 to 1.5

    // Limit racePace to prevent unreal bounds
    const racePace = Math.min(
      15.0,
      Math.max(2.0, cleanPace * (1 / formFactor) * (1 / fatigueFactor))
    );

    // Get recent race adjustments if available
    const recentAdjustment = this.calculateRecentRaceAdjustment(recentRaceTimes);

    // Calculate predictions using Riegel formula: T2 = T1 × (D2/D1)^1.06
    const predictions = {
      fiveK: this.predictFromThreshold(racePace, 5, recentAdjustment),
      tenK: this.predictFromThreshold(racePace, 10, recentAdjustment),
      halfMarathon: this.predictFromThreshold(racePace, 21.0975, recentAdjustment),
      marathon: this.predictFromThreshold(racePace, 42.195, recentAdjustment),
    };

    // Calculate VO2max efficiency (how well they use their VO2max) using marathon timeSeconds
    const vo2maxEfficiency = this.calculateVO2maxEfficiency(
      predictions.marathon.timeSeconds,
      cleanVO2max
    );

    return {
      predictions,
      vo2maxEfficiency: Math.round(vo2maxEfficiency * 100) / 100,
      predictedVO2max: cleanVO2max,
      confidence: this.calculatePredictionConfidence({
        vo2max: cleanVO2max,
        lactateThresholdPace: cleanPace,
        recentRaceTimes,
        trainingAge: cleanTrainingAge,
      }),
      modelVersion: '1.2.0',
      modelType: 'calculated_heuristics',
    };
  }

  /**
   * Predict time for specific distance from threshold pace
   * Uses Jack Daniels' formula
   * @param {number} thresholdPaceMinPerKm - Pace in min/km
   * @param {number} distanceKm - Distance in km
   * @param {number} recentAdjustment - Adjustment factor from recent races
   * @returns {Object} Predicted time
   */
  static predictFromThreshold(thresholdPaceMinPerKm, distanceKm, recentAdjustment = 0) {
    // Riegel formula: T2 = T1 × (D2/D1)^1.06
    // Using marathon as reference (42.195 km)
    // Convert pace from minutes/km to seconds/km to calculate in seconds
    const thresholdPaceSecondsPerKm = thresholdPaceMinPerKm * 60;
    const marathonTimeSeconds = thresholdPaceSecondsPerKm * 42.195;
    const predictedTimeSeconds = marathonTimeSeconds * Math.pow(distanceKm / 42.195, 1.06);

    // Apply recent race adjustment if available
    const adjustedTimeSeconds = predictedTimeSeconds * (1 - recentAdjustment * 0.1);

    // Calculate actual pace for this specific distance in minutes/km
    const averagePaceMinPerKm = adjustedTimeSeconds / distanceKm / 60;

    return {
      timeSeconds: Math.round(adjustedTimeSeconds),
      timeFormatted: this.formatTime(adjustedTimeSeconds),
      paceMinPerKm: averagePaceMinPerKm.toFixed(2),
      paceMinPerMile: (averagePaceMinPerKm * 1.60934).toFixed(2),
    };
  }

  /**
   * Calculate recent race adjustment based on actual race times
   * @param {Array} raceTimes - Array of recent race results
   * @returns {number} Adjustment factor (-1 to +1)
   */
  static calculateRecentRaceAdjustment(raceTimes) {
    if (!raceTimes || !Array.isArray(raceTimes) || raceTimes.length === 0) return 0;

    let totalDeviation = 0;
    let validCount = 0;

    raceTimes.forEach((race) => {
      if (!race || typeof race !== 'object') return;
      const actual = parseFloat(race.actualSeconds);
      const predicted = parseFloat(race.predictedSeconds);

      if (!isNaN(actual) && !isNaN(predicted) && predicted > 0 && actual > 0) {
        const deviation = (actual - predicted) / predicted;
        // Limit individual deviation to prevent extreme outliers from breaking prediction (e.g. -50% to +50%)
        const boundedDeviation = Math.min(0.5, Math.max(-0.5, deviation));
        totalDeviation += boundedDeviation;
        validCount++;
      }
    });

    return validCount > 0 ? totalDeviation / validCount : 0;
  }

  /**
   * Calculate how efficiently athlete uses their VO2max
   * @param {number} marathonTimeSeconds - Marathon time in seconds
   * @param {number} vo2max - VO2max value
   * @returns {number} Efficiency percentage
   */
  static calculateVO2maxEfficiency(marathonTimeSeconds, vo2max) {
    // World-class marathoners run at ~85-90% VO2max
    // Recreational runners at ~70-80%
    // Estimate: marathon pace VO2 = (time_factor / vo2max) * 100

    // VO2 at marathon pace ≈ 3.5 * (marathon pace m/min) / body weight kg
    // Simplified: efficiency = typical marathon VO2% / actual VO2%

    // For a 3:30 marathon (12600 sec), pace is ~5:00/km = 300 sec/km
    // Elite 2:08 marathon = ~3:02/km = 182 sec/km
    const pacePerKm = marathonTimeSeconds / 42.195;
    const vo2AtMarathon = (1000 / pacePerKm) * 3.5; // Rough estimate

    const vo2maxPercent = (vo2AtMarathon / vo2max) * 100;

    // World class is ~90%, average is ~75%
    const efficiency = vo2maxPercent / 85; // Normalized to world class
    return Math.min(1.2, Math.max(0.6, efficiency));
  }

  /**
   * Calculate prediction confidence based on data quality
   * @param {Object} fitnessData - Available fitness data
   * @returns {number} Confidence percentage
   */
  static calculatePredictionConfidence(fitnessData) {
    let confidence = 50; // Base confidence

    if (fitnessData.vo2max) confidence += 15;
    if (fitnessData.lactateThresholdPace) confidence += 15;
    if (fitnessData.recentRaceTimes && fitnessData.recentRaceTimes.length > 0) {
      confidence += 10 + Math.min(10, fitnessData.recentRaceTimes.length * 3);
    }
    if (fitnessData.trainingAge > 12) confidence += 10;

    return Math.min(95, confidence);
  }

  /**
   * Format seconds to HH:MM:SS
   * @param {number} seconds - Time in seconds
   * @returns {string} Formatted time
   */
  static formatTime(seconds) {
    const hrs = Math.floor(seconds / 3600);
    const mins = Math.floor((seconds % 3600) / 60);
    const secs = Math.round(seconds % 60);

    if (hrs > 0) {
      return `${hrs}:${mins.toString().padStart(2, '0')}:${secs.toString().padStart(2, '0')}`;
    }
    return `${mins}:${secs.toString().padStart(2, '0')}`;
  }

  /**
   * Calculate ideal race pace strategy
   * @param {number} targetTimeSeconds - Target race time
   * @param {string} distance - Race distance
   * @returns {Object} Pacing strategy
   */
  static calculatePacingStrategy(targetTimeSeconds, distance) {
    const distanceKm = this.getDistanceKm(distance);
    const targetPace = targetTimeSeconds / distanceKm;

    // Split the race into segments
    const segments =
      distance === 'marathon' || distance === 'halfmarathon'
        ? ['start', 'firstHalf', 'secondHalf', 'finish']
        : ['start', 'middle', 'finish'];

    const strategy = {};
    segments.forEach((segment, i) => {
      let paceModifier;
      let splitDistance;
      let cumulativeDistance;

      if (distance === 'marathon') {
        // Negative split strategy
        if (segment === 'start') {
          paceModifier = 1.05; // 5% slower
          splitDistance = 5;
          cumulativeDistance = 5;
        } else if (segment === 'firstHalf') {
          paceModifier = 1.02;
          splitDistance = 16.1;
          cumulativeDistance = 21.1;
        } else if (segment === 'secondHalf') {
          paceModifier = 0.98; // Start pushing
          splitDistance = 21.095;
          cumulativeDistance = 42.195;
        } else {
          paceModifier = 0.95;
          splitDistance = 0.1;
          cumulativeDistance = 42.195;
        }
      } else if (distance === 'halfmarathon') {
        if (segment === 'start') {
          paceModifier = 1.03;
          splitDistance = 5;
          cumulativeDistance = 5;
        } else if (segment === 'firstHalf') {
          paceModifier = 1.0;
          splitDistance = 5.55;
          cumulativeDistance = 10.55;
        } else if (segment === 'secondHalf') {
          paceModifier = 0.98;
          splitDistance = 10.55;
          cumulativeDistance = 21.1;
        } else {
          paceModifier = 0.97;
          splitDistance = 0.1;
          cumulativeDistance = 21.1;
        }
      } else {
        // 5K/10K - even pacing with slight finish kick
        if (segment === 'start') {
          paceModifier = 1.02;
          splitDistance = distanceKm * 0.3;
          cumulativeDistance = distanceKm * 0.3;
        } else if (segment === 'middle') {
          paceModifier = 1.0;
          splitDistance = distanceKm * 0.4;
          cumulativeDistance = distanceKm * 0.7;
        } else {
          paceModifier = 0.98;
          splitDistance = distanceKm * 0.3;
          cumulativeDistance = distanceKm;
        }
      }

      const splitTime = targetPace * splitDistance * paceModifier;
      strategy[segment] = {
        splitDistance,
        cumulativeDistance,
        paceModifier,
        splitTimeSeconds: Math.round(splitTime),
        splitTimeFormatted: this.formatTime(splitTime),
        paceMinPerKm: (targetPace * paceModifier).toFixed(2),
      };
    });

    return {
      targetTime: this.formatTime(targetTimeSeconds),
      targetPaceMinPerKm: targetPace.toFixed(2),
      targetPaceMinPerMile: (targetPace * 1.60934).toFixed(2),
      splits: strategy,
      strategyType: distance === 'marathon' ? 'negative' : 'even',
    };
  }

  /**
   * Get distance in km from string
   * @param {string} distance - Distance name
   * @returns {number} Distance in km
   */
  static getDistanceKm(distance) {
    const distances = {
      '5k': 5,
      '10k': 10,
      halfmarathon: 21.0975,
      marathon: 42.195,
    };
    return distances[distance.toLowerCase()] || 0;
  }

  /**
   * Predict performance ceiling based on current trajectory
   * @param {Object} athleteData - Long-term training data
   * @returns {Object} Potential performance estimates
   */
  static predictPerformanceCeiling(athleteData) {
    const { currentVO2max, age, yearsTraining, trainingConsistency } = athleteData;

    // Estimate genetic ceiling based on age and training age
    // Typical ceilings: recreational 50-55, dedicated amateur 60-65, elite 70-75, world-class 80+
    let vo2maxCeiling;
    if (age < 30) {
      vo2maxCeiling = currentVO2max * 1.25; // 25% improvement possible
    } else if (age < 40) {
      vo2maxCeiling = currentVO2max * 1.15;
    } else {
      vo2maxCeiling = currentVO2max * 1.05;
    }

    // Adjust based on training years
    if (yearsTraining < 2) {
      vo2maxCeiling *= 1.1;
    }

    // Predict ceiling times
    // Formula: 300 / vo2max gives pace in mins/km. * 60 gives seconds/km.
    const ceilingPaceSeconds = (300 / vo2maxCeiling) * 60;

    return {
      vo2maxCeiling: Math.round(vo2maxCeiling * 10) / 10,
      marathonCeiling: this.formatTime(ceilingPaceSeconds * 42.195),
      halfMarathonCeiling: this.formatTime(ceilingPaceSeconds * 21.0975),
      tenKCeiling: this.formatTime(ceilingPaceSeconds * 10),
      fiveKCeiling: this.formatTime(ceilingPaceSeconds * 5),
      improvementPotential: Math.round((vo2maxCeiling - currentVO2max) * 10) / 10,
      timeToImprovement: yearsTraining < 3 ? '2-3 years' : '6-12 months',
    };
  }

  /**
   * Downsamples high-frequency GPS coordinate streams for high perceived client performance
   * Uses a simplified radial distance downsampling algorithm
   * @param {Array} points - Array of {lat, lng, time, altitude} coordinates
   * @param {number} targetPointsCount - Maximum number of points to keep (default: 100)
   * @returns {Array} Downsampled coordinate stream
   */
  static downsampleTelemetry(points = [], targetPointsCount = 100) {
    if (!points || !Array.isArray(points) || points.length <= targetPointsCount) {
      return points;
    }

    const len = points.length;
    const factor = Math.floor(len / targetPointsCount) || 1;
    const downsampled = [];

    // Always keep the start point
    downsampled.push(points[0]);

    for (let i = factor; i < len - 1; i += factor) {
      downsampled.push(points[i]);
    }

    // Always keep the end point
    if (len > 1) {
      downsampled.push(points[len - 1]);
    }

    return downsampled;
  }

  /**
   * Arbitrates data quality based on sensor trust weights and resolves signal conflicts
   * @param {Object} sensorData - Telemetry from different sources (Apple Watch, Garmin, Phone)
   * @returns {Object} Resolves conflict and returns unified trusted metrics
   */
  static resolveSensorConflict(sensorData = {}) {
    // Standard trust scores: Garmin (high HRV/GPS), Apple Health (medium HRV, high sleep), Phone (low)
    const trustWeights = {
      garmin: 0.9,
      appleWatch: 0.8,
      appleHealth: 0.7,
      phoneInference: 0.4,
    };

    const resolved = {
      hrv: null,
      restingHr: null,
      sleepMinutes: null,
      conflicts: [],
      confidence: 1.0,
    };

    // 1. Resolve Heart Rate / HRV Conflicts
    const hrvSources = [];
    if (sensorData.garmin && sensorData.garmin.hrv) {
      hrvSources.push({
        val: sensorData.garmin.hrv,
        source: 'garmin',
        weight: trustWeights.garmin,
      });
    }
    if (sensorData.appleWatch && sensorData.appleWatch.hrv) {
      hrvSources.push({
        val: sensorData.appleWatch.hrv,
        source: 'appleWatch',
        weight: trustWeights.appleWatch,
      });
    }

    if (hrvSources.length > 1) {
      const diff = Math.abs(hrvSources[0].val - hrvSources[1].val);
      if (diff > 15) {
        resolved.conflicts.push(
          `HRV conflict detected: ${hrvSources[0].source} (${hrvSources[0].val}ms) vs ${hrvSources[1].source} (${hrvSources[1].val}ms)`
        );
        resolved.confidence = 0.75;
      }

      // Weight average
      let totalWeight = 0;
      let weightedSum = 0;
      hrvSources.forEach((s) => {
        weightedSum += s.val * s.weight;
        totalWeight += s.weight;
      });
      resolved.hrv = Math.round(weightedSum / totalWeight);
    } else if (hrvSources.length === 1) {
      resolved.hrv = hrvSources[0].val;
    }

    // 2. Resolve Sleep Conflicts
    const sleepSources = [];
    if (sensorData.appleHealth && sensorData.appleHealth.sleepMinutes) {
      sleepSources.push({
        val: sensorData.appleHealth.sleepMinutes,
        source: 'appleHealth',
        weight: trustWeights.appleHealth,
      });
    }
    if (sensorData.garmin && sensorData.garmin.sleepMinutes) {
      sleepSources.push({
        val: sensorData.garmin.sleepMinutes,
        source: 'garmin',
        weight: trustWeights.garmin,
      });
    }

    if (sleepSources.length > 1) {
      const diff = Math.abs(sleepSources[0].val - sleepSources[1].val);
      if (diff > 60) {
        resolved.conflicts.push(
          `Sleep duration conflict detected: ${sleepSources[0].source} (${sleepSources[0].val}m) vs ${sleepSources[1].source} (${sleepSources[1].val}m)`
        );
        resolved.confidence = Math.min(resolved.confidence, 0.7);
      }

      // Sleep goes to the highest trusted source
      const bestSource = sleepSources.reduce((prev, current) =>
        prev.weight > current.weight ? prev : current
      );
      resolved.sleepMinutes = bestSource.val;
    } else if (sleepSources.length === 1) {
      resolved.sleepMinutes = sleepSources[0].val;
    }

    return resolved;
  }
}

module.exports = PerformancePredictionEngine;
