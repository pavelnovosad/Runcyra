/**
 * AI Coach Service - Conversational coaching and training guidance
 */

class AICoachService {
  constructor() {
    this.coachingStyle = 'professional';
  }

  /**
   * Generate daily training recommendation
   * @param {Object} athleteProfile - Athlete data
   * @param {Object} currentStatus - Today's fitness status
   * @returns {Object} Training recommendation
   */
  static getDailyRecommendation(athleteProfile, currentStatus) {
    const {
      fitnessScore,
      fatigueLevel,
      formScore,
      recentLoad,
      daysSinceRest,
      vo2max,
      trainingPhase,
    } = currentStatus;

    let workout = {};
    let intensity = 'low';
    let focus = '';

    // Determine workout based on accumulated fatigue and form
    if (formScore < 30 || fatigueLevel > 75) {
      workout = {
        type: 'recovery',
        title: 'Active Recovery',
        description: 'Easy effort, focus on form and mobility',
        duration: '30-45 min',
        intensity: 'Low (Zone 1-2)',
        target: 'Maintenance and recovery',
      };
      focus = 'Recovery';
    } else if (formScore >= 80 && fatigueLevel < 40) {
      // High form, low fatigue - good day for hard workout
      intensity = 'high';
      if (trainingPhase === 'base') {
        workout = {
          type: 'tempo',
          title: 'Tempo Run',
          description: ' sustained effort at threshold pace',
          duration: '40-60 min',
          intensity: 'Medium-High (Zone 3-4)',
          target: 'Build lactate threshold',
        };
        focus = 'Threshold';
      } else if (trainingPhase === 'build') {
        workout = {
          type: 'intervals',
          title: 'VO2max Intervals',
          description: '5 x 3 min at 5K pace with 90 sec recovery',
          duration: '45-50 min',
          intensity: 'High (Zone 4-5)',
          target: 'Improve aerobic power',
        };
        focus = 'Speed';
      } else {
        workout = {
          type: 'race_pace',
          title: ' Race Pace Simulation',
          description: 'Run at target race pace for extended periods',
          duration: '50-70 min',
          intensity: 'High (Zone 4)',
          target: 'Race specificity',
        };
        focus = 'Race Ready';
      }
    } else if (formScore >= 60 && fatigueLevel < 55) {
      // Moderate form - easy to moderate workout
      intensity = 'moderate';
      workout = {
        type: 'endurance',
        title: 'Endurance Run',
        description: ' steady effort at conversational pace',
        duration: '60-90 min',
        intensity: 'Moderate (Zone 2)',
        target: 'Build aerobic base',
      };
      focus = 'Endurance';
    } else {
      // Neutral - moderate workout
      workout = {
        type: 'progressive',
        title: 'Progressive Run',
        description: 'Start easy, build to moderate pace by end',
        duration: '45-55 min',
        intensity: 'Moderate (Zone 2-3)',
        target: 'Maintain fitness',
      };
      focus = 'Maintenance';
    }

    return {
      workout,
      intensity,
      focus,
      fatigueWarning: fatigueLevel > 70,
      formOptimized: formScore >= 70,
      message: this.generateDailyMessage(formScore, fatigueLevel, focus),
    };
  }

  /**
   * Generate daily coaching message
   * @param {number} formScore - Current form score
   * @param {number} fatigueLevel - Current fatigue
   * @param {string} focus - Training focus
   * @returns {string} Coaching message
   */
  static generateDailyMessage(formScore, fatigueLevel, focus) {
    if (formScore >= 85 && fatigueLevel < 40) {
      return `You're primed for a great workout today. Your form is excellent and fatigue is low - this is an ideal day for ${focus.toLowerCase()} training. Make it count!`;
    } else if (formScore >= 70) {
      return `Good day ahead. Your form is solid and you're ready for a solid ${focus.toLowerCase()} session. Stay within yourself and focus on quality.`;
    } else if (formScore >= 50) {
      return `Moderate day - focus on consistency rather than intensity. Your body is managing ${focus.toLowerCase()} well. Keep the effort controlled.`;
    } else if (fatigueLevel > 70) {
      return `Heads up: fatigue is accumulating. Consider taking it easy today or swapping for active recovery. Tomorrow's training will be more effective if you recover today.`;
    } else {
      return `Trust the process. Even moderate sessions contribute to your long-term development. Today's focus: ${focus.toLowerCase()}.`;
    }
  }

  /**
   * Generate weekly training summary
   * @param {Object} weeklyData - Training data for the week
   * @returns {Object} Weekly summary and insights
   */
  static generateWeeklySummary(weeklyData) {
    const {
      totalLoad,
      loadDistribution,
      fitnessChange,
      fatigueChange,
      vo2maxChange,
      trainingDays,
      restDays,
    } = weeklyData;

    const insights = [];
    let overallAssessment = '';

    // Analyze load distribution
    if (loadDistribution) {
      if (loadDistribution.highIntensity > 0.4) {
        insights.push(
          'You had a high proportion of intense sessions. Consider adding more easy days next week.'
        );
      } else if (loadDistribution.longRun > 0.3) {
        insights.push(
          'Great long run volume this week. Ensure adequate recovery before your next big session.'
        );
      }
    }

    // Analyze trends
    if (fitnessChange > 2) {
      insights.push('Your fitness is improving nicely - the training is working.');
    } else if (fitnessChange < -2) {
      insights.push('Fitness has dipped slightly. Review your recovery and sleep this week.');
    }

    if (vo2maxChange > 0.5) {
      insights.push('VO2max improvement detected - your speed work is paying off.');
    }

    // Training balance
    if (restDays < 1) {
      insights.push('Consider adding at least one full rest day next week for optimal adaptation.');
    }

    // Overall assessment
    if (fitnessChange > 0 && fatigueChange < 10) {
      overallAssessment = "Excellent week - you're balancing training stress with recovery well.";
    } else if (fitnessChange > 0 && fatigueChange > 20) {
      overallAssessment =
        'Good fitness gains but fatigue is building. Prioritize recovery next week.';
    } else if (fitnessChange < 0) {
      overallAssessment = 'Difficult week for fitness. Focus on quality rest and nutrition.';
    } else {
      overallAssessment = 'Steady week of training. Stay consistent and focus on recovery.';
    }

    return {
      overallAssessment,
      insights,
      stats: {
        totalLoad: Math.round(totalLoad),
        trainingDays,
        restDays,
        fitnessDelta: fitnessChange,
        fatigueDelta: fatigueChange,
      },
    };
  }

  /**
   * Explain a workout to the athlete
   * @param {Object} workout - Workout details
   * @returns {string} Explanation
   */
  static explainWorkout(workout) {
    const explanations = {
      recovery:
        'This easy effort allows your body to absorb recent training stress. The goal is movement, not stress - keep heart rate low and enjoy the motion.',
      tempo:
        'Tempo runs are performed at a "comfortably hard" pace - you can speak in short sentences but would rather not. This intensity improves your lactate threshold, allowing you to sustain faster paces for longer.',
      intervals:
        'Interval training alternates between high-intensity work and recovery. These sessions improve your VO2max - the maximum rate at which your body can use oxygen. Quality over quantity matters here.',
      endurance:
        'Long, easy runs build your aerobic base - the foundation of endurance performance. These sessions improve fat oxidation, capillary density, and mental toughness.',
      progressive:
        "Starting easy and finishing faster teaches your body to handle fatigue while maintaining form. This is race-specific training as you'll often fade in the final miles of a race if not practiced.",
      race_pace:
        'Running at target race pace trains your body to become efficient at that specific speed. It also builds mental confidence that you can sustain this intensity for your target duration.',
    };

    return (
      explanations[workout.type] ||
      'This workout is designed to improve your fitness. Focus on executing the prescribed effort levels.'
    );
  }

  /**
   * Respond to athlete question
   * @param {string} question - Athlete's question
   * @param {Object} context - Athlete profile and status
   * @returns {string} Coach response
   */
  static answerQuestion(question, context) {
    const lowerQuestion = question.toLowerCase();

    if (lowerQuestion.includes('recovery') || lowerQuestion.includes('rest')) {
      return this.getRecoveryAdvice(context);
    } else if (lowerQuestion.includes('injury') || lowerQuestion.includes('pain')) {
      return this.getInjuryAdvice(context);
    } else if (lowerQuestion.includes('pace') || lowerQuestion.includes('speed')) {
      return this.getPaceAdvice(context);
    } else if (lowerQuestion.includes('nutrition') || lowerQuestion.includes('carb')) {
      return this.getNutritionAdvice(context);
    } else if (lowerQuestion.includes('sleep') || lowerQuestion.includes('recovery')) {
      return this.getSleepAdvice(context);
    } else if (lowerQuestion.includes('motivation') || lowerQuestion.includes('feel')) {
      return this.getMotivationAdvice(context);
    }

    return "I'm here to help with your training. Ask me about recovery, injury prevention, pace strategy, nutrition, or anything else related to your athletic development.";
  }

  static getRecoveryAdvice(context) {
    if (context.fatigueLevel > 70) {
      return 'Your fatigue is elevated - prioritize recovery. Consider an extra rest day, massage, or contrast therapy. Sleep is your most powerful recovery tool right now.';
    }
    return 'Active recovery like easy swimming, cycling, or walking can help. Keep intensity very low and focus on mobility work.';
  }

  static getInjuryAdvice(context) {
    return "Sharp pain during activity is a warning sign - stop and assess. Persistent soreness that worsens needs attention. Share more details about what you're experiencing.";
  }

  static getPaceAdvice(context) {
    return `Based on your recent training, your threshold pace appears to be around ${context.thresholdPace || '5:00'}/km. Use this as your anchor for tempo and race-pace work.`;
  }

  static getNutritionAdvice(context) {
    return 'For endurance training, aim for 30-60g carbs per hour during extended sessions. Recovery nutrition should include protein within 30 minutes post-workout.';
  }

  static getSleepAdvice(context) {
    const sleepQuality = context.sleepQuality || 'moderate';
    return 'Target 8-9 hours of sleep for optimal recovery. Even one poor sleep night can blunt training adaptations. Prioritize rest as much as the training itself.';
  }

  static getMotivationAdvice(context) {
    if (context.formScore < 40) {
      return 'Low motivation can signal overtraining. Reflect on your goals and consider if a recovery phase would rekindle your drive. Sometimes stepping back leads to leaps forward.';
    }
    return 'Channel this energy into quality execution. Consistency over intensity - show up daily and the results compound.';
  }
}

module.exports = AICoachService;
