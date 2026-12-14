/**
 * Injury Risk Detection and Prevention System
 *
 * Detects load spikes, chronic fatigue, training imbalances
 * Provides early warning for overtraining and injury risk
 */

class InjuryRiskEngine {
  /**
   * Calculate overall injury risk score
   * @param {Object} athleteData - Comprehensive athlete data
   * @returns {Object} Risk assessment
   */
  static calculateInjuryRisk(athleteData) {
    const {
      recentLoads,
      fatigueTrend,
      acuteChronicRatio,
      sleepQuality,
      trainingAge,
      previousInjuries,
      painReports,
    } = athleteData;

    let riskFactors = [];
    let riskScore = 20; // Base risk

    // Acute:Chronic workload ratio (RED-S monitoring)
    if (acuteChronicRatio !== undefined) {
      if (acuteChronicRatio > 1.5) {
        riskFactors.push({
          factor: 'AcuteLoadSpike',
          severity: 'high',
          description: 'Recent training load significantly exceeds your baseline',
        });
        riskScore += 30;
      } else if (acuteChronicRatio > 1.2) {
        riskFactors.push({
          factor: 'ModerateLoadIncrease',
          severity: 'medium',
          description: 'Training load is elevated above your normal',
        });
        riskScore += 15;
      }
    }

    // Fatigue trend analysis
    if (fatigueTrend > 20) {
      riskFactors.push({
        factor: 'ChronicFatigue',
        severity: 'high',
        description: 'Fatigue levels have been climbing consistently',
      });
      riskScore += 25;
    } else if (fatigueTrend > 10) {
      riskFactors.push({
        factor: 'AccumulatingFatigue',
        severity: 'medium',
        description: 'Fatigue is building over time',
      });
      riskScore += 10;
    }

    // Sleep quality impact
    if (sleepQuality && sleepQuality < 6) {
      riskFactors.push({
        factor: 'PoorSleep',
        severity: 'high',
        description: 'Sleep quality is below optimal for recovery',
      });
      riskScore += 20;
    } else if (sleepQuality && sleepQuality < 7) {
      riskFactors.push({
        factor: 'SuboptimalSleep',
        severity: 'medium',
        description: 'Could benefit from more sleep',
      });
      riskScore += 8;
    }

    // Training age (new athletes more susceptible)
    if (trainingAge < 12) {
      riskFactors.push({
        factor: 'NewAthlete',
        severity: 'medium',
        description: 'Less than 3 months training - body adapting to loads',
      });
      riskScore += 10;
    }

    // Previous injury history
    if (previousInjuries && previousInjuries.length > 0) {
      const recentInjury = previousInjuries[0];
      if (recentInjury.monthsAgo < 3) {
        riskFactors.push({
          factor: 'RecentInjury',
          severity: 'high',
          description: 'Recent injury history increases re-injury risk',
        });
        riskScore += 20;
      }
    }

    // Pain reports
    if (painReports && painReports.length > 0) {
      riskFactors.push({
        factor: 'ReportedPain',
        severity: 'high',
        description: 'Recent pain reports require attention',
      });
      riskScore += 25;
    }

    // Load spike detection (last 7 days vs previous 7 days)
    if (recentLoads && recentLoads.length >= 14) {
      const last7 = recentLoads.slice(0, 7).reduce((a, b) => a + b, 0);
      const prev7 = recentLoads.slice(7, 14).reduce((a, b) => a + b, 0);
      if (prev7 > 0) {
        const increase = ((last7 - prev7) / prev7) * 100;
        if (increase > 40) {
          riskFactors.push({
            factor: 'RapidLoadIncrease',
            severity: 'high',
            description: `Training load increased by ${Math.round(increase)}% week-over-week`,
          });
          riskScore += 25;
        } else if (increase > 25) {
          riskFactors.push({
            factor: 'LoadBuildUp',
            severity: 'medium',
            description: `Training load up ${Math.round(increase)}% this week`,
          });
          riskScore += 10;
        }
      }
    }

    // Determine risk level
    let riskLevel;
    let recommendations;

    if (riskScore >= 60) {
      riskLevel = 'HIGH';
      recommendations = [
        'Reduce training load by 40-60% immediately',
        'Focus on sleep and nutrition optimization',
        'Consider consulting sports medicine professional',
        'Monitor for pain and discomfort daily',
      ];
    } else if (riskScore >= 40) {
      riskLevel = 'MODERATE';
      recommendations = [
        'Reduce high-intensity training by 30%',
        'Add 1-2 additional recovery days',
        'Prioritize sleep quality (8+ hours)',
        'Avoid introducing new high-impact activities',
      ];
    } else if (riskScore >= 20) {
      riskLevel = 'LOW-MODERATE';
      recommendations = [
        'Maintain current training with monitoring',
        'Pay attention to recovery quality',
        'Watch for any unusual soreness patterns',
      ];
    } else {
      riskLevel = 'LOW';
      recommendations = [
        'Continue balanced training approach',
        'Maintain recovery practices',
        'No significant concerns at this time',
      ];
    }

    return {
      riskScore: Math.min(100, riskScore),
      riskLevel,
      riskFactors,
      recommendations,
      monitoring: riskScore >= 40 ? ['daily', 'symptom_check', 'sleep_quality'] : ['weekly'],
    };
  }

  /**
   * Detect training imbalances that could lead to injury
   * @param {Object} trainingHistory - Historical training data
   * @returns {Object} Imbalance analysis
   */
  static detectTrainingImbalances(trainingHistory) {
    const { activityTypes, intensityDistribution, weeklyLoadTrend } = trainingHistory;
    const imbalances = [];

    // Check running volume progression
    if (weeklyLoadTrend && weeklyLoadTrend.length >= 4) {
      const increases = weeklyLoadTrend.slice(-4);
      let consecutiveUp = 0;
      for (let i = 1; i < increases.length; i++) {
        if (increases[i] > increases[i - 1] * 1.1) {
          consecutiveUp++;
        }
      }
      if (consecutiveUp >= 3) {
        imbalances.push({
          type: 'rapid_volume_increase',
          severity: 'high',
          description: 'Training volume has increased 3+ consecutive weeks',
          suggestion: 'Consider a deload week to allow adaptation',
        });
      }
    }

    // Check intensity distribution
    if (intensityDistribution) {
      if (intensityDistribution.highIntensity > 0.5) {
        imbalances.push({
          type: 'excessive_high_intensity',
          severity: 'medium',
          description: 'Too much high-intensity training (>50% of sessions)',
          suggestion: 'Aim for 80/20 rule: 80% easy, 20% hard',
        });
      }
      if (intensityDistribution.zone5 > 0.15) {
        imbalances.push({
          type: 'excessive_vo2max_work',
          severity: 'medium',
          description: 'Too many VO2max sessions increases injury risk',
          suggestion: 'Limit VO2max sessions to 1-2 per week',
        });
      }
    }

    // Check for adequate recovery weeks
    const loadHistory = weeklyLoadTrend || [];
    if (loadHistory.length >= 8) {
      const avgLoad = loadHistory.slice(-8).reduce((a, b) => a + b, 0) / 8;
      const recentWeeks = loadHistory.slice(-3);
      const allAboveAvg = recentWeeks.every((w) => w > avgLoad * 1.1);
      if (allAboveAvg) {
        imbalances.push({
          type: 'no_deload_weeks',
          severity: 'medium',
          description: 'No recovery weeks in recent training',
          suggestion: 'Plan a deload week every 3-4 weeks',
        });
      }
    }

    return {
      imbalances,
      overallBalance:
        imbalances.length === 0 ? 'good' : imbalances.length === 1 ? 'moderate' : 'needs_attention',
      suggestion:
        imbalances.length === 0 ? 'Training balance looks good' : imbalances[0].suggestion,
    };
  }

  /**
   * Calculate return-to-training timeline after injury
   * @param {Object} injuryData - Injury details and recovery status
   * @returns {Object} Training timeline
   */
  static calculateReturnTimeline(injuryData) {
    const { injuryType, severity, weeksSinceInjury, healingRate } = injuryData;

    const baseTimelines = {
      muscle_strain: { mild: 1, moderate: 3, severe: 6 },
      tendon_overuse: { mild: 2, moderate: 6, severe: 12 },
      stress_fracture: { mild: 4, moderate: 8, severe: 16 },
      ligament_sprain: { mild: 2, moderate: 8, severe: 24 },
    };

    const timeline = baseTimelines[injuryType] || { mild: 2, moderate: 6, severe: 12 };
    let returnWeeks = timeline[severity] || 6;

    // Adjust for individual healing rate
    if (healingRate === 'fast') returnWeeks *= 0.8;
    if (healingRate === 'slow') returnWeeks *= 1.3;

    // Calculate current phase
    const progress = weeksSinceInjury / returnWeeks;
    let phase;
    if (progress < 0.3) phase = 'acute';
    else if (progress < 0.7) phase = 'recovery';
    else if (progress < 1.0) phase = 'return_to_training';
    else phase = 'full_training';

    return {
      estimatedReturnWeeks: Math.ceil(returnWeeks),
      currentPhase: phase,
      progress: Math.round(progress * 100),
      recommendations: this.getPhaseRecommendations(phase, injuryType),
    };
  }

  static getPhaseRecommendations(phase, injuryType) {
    const allPhases = {
      acute: [
        'Focus on rest and inflammation reduction',
        'No running or high-impact activities',
        'Follow RICE protocol (Rest, Ice, Compression, Elevation)',
      ],
      recovery: [
        'Begin range of motion exercises',
        'Start cross-training (swimming, cycling if pain-free)',
        'Gradually introduce strengthening exercises',
      ],
      return_to_training: [
        'Begin walk/run intervals at low intensity',
        'Monitor pain levels closely',
        'Progress distance slowly (10% weekly max)',
      ],
      full_training: [
        'Gradually return to normal training load',
        'Continue strength work to prevent re-injury',
        'Monitor for any return of symptoms',
      ],
    };
    return allPhases[phase] || allPhases['recovery'];
  }
}

module.exports = InjuryRiskEngine;
