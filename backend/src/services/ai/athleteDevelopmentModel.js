/**
 * Athlete Development Model
 *
 * Long-term progression prediction and bottleneck identification
 * Models 3-12 month development curves
 */

class AthleteDevelopmentModel {
  /**
   * Calculate long-term development trajectory
   * @param {Object} athleteData - Historical and current data
   * @returns {Object} Development projection
   */
  static predictDevelopment(athleteData) {
    const {
      currentFitness,
      vo2maxTrend,
      trainingAge,
      consistency,
      injuryHistory,
      age,
      yearsOfSeriousTraining,
    } = athleteData;

    // Estimate current trajectory
    const monthlyImprovement = this.estimateMonthlyImprovement(athleteData);

    // Project 3, 6, 12 month outcomes
    const projections = {
      threeMonth: this.projectFitness(currentFitness, monthlyImprovement, 3),
      sixMonth: this.projectFitness(currentFitness, monthlyImprovement, 6),
      twelveMonth: this.projectFitness(currentFitness, monthlyImprovement, 12),
    };

    // Identify potential bottlenecks
    const bottlenecks = this.identifyBottlenecks(athleteData);

    // Calculate ceiling estimate
    const ceiling = this.estimateCeiling(athleteData);

    return {
      currentFitness,
      monthlyImprovement,
      projections,
      bottlenecks,
      ceiling,
      timeline: this.generateTimeline(projections),
    };
  }

  static estimateMonthlyImprovement(data) {
    const { vo2max, trainingAge, consistency, recentImprovementRate } = data;

    // Base improvement rate (ml/kg/min per month)
    let monthlyVO2max;

    if (trainingAge < 3) {
      // New athletes improve faster
      monthlyVO2max = vo2max < 45 ? 1.2 : vo2max < 55 ? 0.8 : 0.4;
    } else if (trainingAge < 12) {
      monthlyVO2max = vo2max < 50 ? 0.6 : vo2max < 58 ? 0.4 : 0.2;
    } else {
      monthlyVO2max = vo2max < 55 ? 0.3 : 0.15;
    }

    // Adjust for consistency
    monthlyVO2max *= 0.7 + consistency * 0.6;

    // Adjust for recent rate if available
    if (recentImprovementRate !== undefined) {
      monthlyVO2max = (monthlyVO2max + recentImprovementRate) / 2;
    }

    return {
      vo2max: Math.round(monthlyVO2max * 100) / 100,
      paceImprovementMinPerKm: Math.round(monthlyVO2max * 0.05 * 100) / 100, // Approximate
      confidence: consistency > 0.8 ? 'high' : consistency > 0.6 ? 'medium' : 'low',
    };
  }

  static projectFitness(currentFitness, monthlyImprovement, months) {
    const projectedVO2max = currentFitness.vo2max + monthlyImprovement.vo2max * months;

    return {
      projectedVO2max: Math.round(projectedVO2max * 10) / 10,
      projectedMarathonTime: this.estimateMarathonTime(projectedVO2max),
      projectedHalfTime: this.estimateHalfTime(projectedVO2max),
      improvement: Math.round((projectedVO2max - currentFitness.vo2max) * 10) / 10,
      improvementPercent:
        Math.round(((projectedVO2max - currentFitness.vo2max) / currentFitness.vo2max) * 1000) / 10,
    };
  }

  static estimateMarathonTime(vo2max) {
    // Jack Daniels formula approximation
    const vo2maxCost = 3.5; // ml/kg/min per m/min
    const maxSpeed = ((vo2max / vo2maxCost) * 1000) / 60; // km/h

    // Marathon pace typically 85-90% of max
    const marathonPace = maxSpeed * 0.87;
    const timeHours = 42.195 / marathonPace;

    const hours = Math.floor(timeHours);
    const minutes = Math.floor((timeHours - hours) * 60);
    const seconds = Math.round(((timeHours - hours) * 60 - minutes) * 60);

    return `${hours}:${minutes.toString().padStart(2, '0')}:${seconds.toString().padStart(2, '0')}`;
  }

  static estimateHalfTime(vo2max) {
    const vo2maxCost = 3.5;
    const maxSpeed = ((vo2max / vo2maxCost) * 1000) / 60;
    const halfPace = maxSpeed * 0.9;
    const timeHours = 21.0975 / halfPace;

    const hours = Math.floor(timeHours);
    const minutes = Math.floor((timeHours - hours) * 60);

    return hours > 0 ? `${hours}:${minutes.toString().padStart(2, '0')}` : `${minutes}`;
  }

  static identifyBottlenecks(data) {
    const bottlenecks = [];

    // Training frequency bottleneck
    if (data.trainingDaysPerWeek < 4) {
      bottlenecks.push({
        area: 'training_frequency',
        severity: 'high',
        description: 'Training only 3-4 days limits adaptation ceiling',
        suggestion: 'Adding 1-2 training days could significantly accelerate progress',
        potentialImpact: '15-20% improvement in trajectory',
      });
    }

    // Volume bottleneck
    if (data.weeklyVolumeKm < 50 && data.trainingAge > 6) {
      bottlenecks.push({
        area: 'volume_capacity',
        severity: 'medium',
        description: 'Aerobic base may be limiting further development',
        suggestion: 'Gradually increase weekly volume by 10% per month',
        potentialImpact: '10-15% improvement potential',
      });
    }

    // Speed work bottleneck
    if (!data.speedWorkFrequency || data.speedWorkFrequency < 1) {
      bottlenecks.push({
        area: 'speed_development',
        severity: 'medium',
        description: 'Limited speed work may cap VO2max ceiling',
        suggestion: 'Add 1 quality speed session per week',
        potentialImpact: '5-10% improvement in race performance',
      });
    }

    // Recovery bottleneck
    if (data.sleepHours < 7 || data.recoveryScore < 60) {
      bottlenecks.push({
        area: 'recovery_capacity',
        severity: 'high',
        description: 'Recovery is limiting training adaptation',
        suggestion: 'Prioritize sleep quality and stress management',
        potentialImpact: 'Could unlock 20%+ improvement if addressed',
      });
    }

    // Consistency bottleneck
    if (data.consistency < 0.7) {
      bottlenecks.push({
        area: 'training_consistency',
        severity: 'high',
        description: 'Inconsistent training limits compounding gains',
        suggestion: 'Focus on building habits rather than intensity',
        potentialImpact: 'Consistency is the #1 factor for long-term improvement',
      });
    }

    return bottlenecks;
  }

  static estimateCeiling(data) {
    const { vo2max, age, trainingAge, geneticFactors } = data;

    // Age-based adjustments
    let ageFactor;
    if (age < 30) ageFactor = 1.15;
    else if (age < 40) ageFactor = 1.05;
    else if (age < 50) ageFactor = 0.95;
    else ageFactor = 0.85;

    // Training age factor (more trained = less room to improve)
    let trainingFactor;
    if (trainingAge < 6) trainingFactor = 1.3;
    else if (trainingAge < 12) trainingFactor = 1.15;
    else if (trainingAge < 24) trainingFactor = 1.0;
    else trainingFactor = 0.85;

    // Genetic factor (if available, 0.8-1.2)
    const geneticFactor = geneticFactors || 1.0;

    // Calculate ceiling VO2max
    const baseCeiling = 75; // Elite baseline
    const vo2maxCeiling = baseCeiling * ageFactor * trainingFactor * geneticFactor;

    const roomForImprovement = vo2maxCeiling - vo2max;
    const improvementPercent = (roomForImprovement / vo2max) * 100;

    return {
      vo2maxCeiling: Math.round(vo2maxCeiling * 10) / 10,
      currentVO2max: vo2max,
      roomForImprovement: Math.round(roomForImprovement * 10) / 10,
      improvementPotential: Math.round(improvementPercent * 10) / 10,
      realisticCeilingMarathon: this.estimateMarathonTime(vo2maxCeiling),
      timelineEstimate:
        roomForImprovement > 10
          ? '2-3 years'
          : roomForImprovement > 5
            ? '1-2 years'
            : '6-12 months',
      keyToUnlocking: this.suggestKeyFactor(data),
    };
  }

  static suggestKeyFactor(data) {
    // Identify what would have biggest impact
    if (data.sleepHours < 7) return 'sleep_optimization';
    if (data.trainingDaysPerWeek < 5) return 'increased_frequency';
    if (data.weeklyVolumeKm < 60) return 'volume_increase';
    if (data.speedWorkFrequency < 1) return 'speed_work';
    return 'maintain_consistency';
  }

  static generateTimeline(projections) {
    const milestones = [];

    // Check 5K predictions
    if (projections.threeMonth.projectedVO2max > 50) {
      milestones.push({
        time: '3 months',
        achievement: 'Sub-25 min 5K potential',
        vo2max: projections.threeMonth.projectedVO2max,
      });
    }

    if (projections.sixMonth.projectedVO2max > 55) {
      milestones.push({
        time: '6 months',
        achievement: 'Sub-20 min 5K / Sub-1:30 half marathon potential',
        vo2max: projections.sixMonth.projectedVO2max,
      });
    }

    if (projections.twelveMonth.projectedVO2max > 58) {
      milestones.push({
        time: '12 months',
        achievement: 'Elite amateur potential (sub-3 marathon)',
        vo2max: projections.twelveMonth.projectedVO2max,
      });
    }

    return milestones;
  }
}

module.exports = AthleteDevelopmentModel;
