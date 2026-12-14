/**
 * Race Strategy AI Service
 *
 * Generates pacing plans, split strategies, and effort distribution
 * for race day performance optimization
 */

class RaceStrategyService {
  /**
   * Generate complete race day strategy
   * @param {Object} raceConfig - Race configuration
   * @param {Object} athleteProfile - Athlete fitness profile
   * @returns {Object} Complete race strategy
   */
  static generateRaceStrategy(raceConfig, athleteProfile) {
    const { distance, targetTime, weather, courseProfile, aidStations, startTime } = raceConfig;

    const { thresholdPace, vo2max, recentRaceTimes, trainingHistory, strength, weakness } =
      athleteProfile;

    // Calculate target splits
    const targetPace = this.calculateTargetPace(targetTime, distance);

    // Generate pacing plan
    const pacingPlan = this.generatePacingPlan(targetPace, distance, courseProfile, athleteProfile);

    // Generate effort distribution
    const effortDistribution = this.calculateEffortDistribution(
      distance,
      courseProfile,
      athleteProfile
    );

    // Calculate nutrition strategy
    const nutritionStrategy = this.generateNutritionStrategy(distance, targetTime);

    // Hydration plan
    const hydrationPlan = this.generateHydrationPlan(distance, weather);

    // Mental strategy
    const mentalStrategy = this.generateMentalStrategy(distance, targetTime, athleteProfile);

    // Race day timeline
    const timeline = this.generateRaceDayTimeline(startTime);

    // Contingency plans
    const contingencies = this.generateContingencyPlans(distance, pacingPlan);

    return {
      race: { distance, targetTime, targetPace },
      pacingPlan,
      effortDistribution,
      nutritionStrategy,
      hydrationPlan,
      mentalStrategy,
      timeline,
      contingencies,
      confidence: this.calculateStrategyConfidence(athleteProfile, recentRaceTimes),
    };
  }

  /**
   * Calculate target pace from goal time
   * @param {number} targetTime - Target time in seconds
   * @param {number} distanceKm - Distance in km
   * @returns {Object} Pace data
   */
  static calculateTargetPace(targetTime, distanceKm) {
    const targetPaceSecPerKm = targetTime / distanceKm;
    const targetPaceMinPerKm = targetPaceSecPerKm / 60;
    const targetPaceMinPerMile = targetPaceMinPerKm * 1.60934;

    return {
      secPerKm: Math.round(targetPaceSecPerKm),
      minPerKm: targetPaceMinPerKm.toFixed(2),
      minPerMile: targetPaceMinPerMile.toFixed(2),
      formatted: this.formatPace(targetPaceSecPerKm),
    };
  }

  /**
   * Generate detailed pacing plan
   * @param {Object} targetPace - Target pace data
   * @param {number} distanceKm - Distance in km
   * @param {Object} courseProfile - Course elevation profile
   * @param {Object} athlete - Athlete data
   * @returns {Object} Pacing plan
   */
  static generatePacingPlan(targetPace, distanceKm, courseProfile, athlete) {
    const splits = [];
    const segmentDistance = distanceKm <= 10 ? 1 : distanceKm <= 30 ? 2 : 5;
    const totalSegments = Math.ceil(distanceKm / segmentDistance);

    let cumulativeDistance = 0;
    let cumulativeTime = 0;

    for (let i = 0; i < totalSegments; i++) {
      const segmentKm = i === totalSegments - 1 ? distanceKm - cumulativeDistance : segmentDistance;

      const isFirst = i === 0;
      const isLast = i === totalSegments - 1;
      const progress = i / totalSegments;

      // Pace adjustments
      let paceModifier = 1.0;
      let effortLevel = 'target';

      // First 5-10% slightly slower (avoid going out too fast)
      if (progress < 0.08) {
        paceModifier = 1.03;
        effortLevel = 'easy_start';
      }
      // Final 10% kick (if athlete has finish speed)
      else if (progress > 0.9 && athlete.strength === 'finish_speed') {
        paceModifier = 0.97;
        effortLevel = 'kick';
      }
      // Course profile adjustments
      else if (courseProfile?.hills?.[i]) {
        const hill = courseProfile.hills[i];
        if (hill.type === 'uphill') {
          paceModifier = 1.08;
          effortLevel = 'hill_climb';
        } else {
          paceModifier = 0.98;
          effortLevel = 'downhill_recovery';
        }
      }
      // Mid-race: even or slightly negative
      else if (progress > 0.3 && progress < 0.7) {
        paceModifier = 1.01; // Slight positive split is natural
        effortLevel = 'steady';
      }

      const splitTime = targetPace.secPerKm * segmentKm * paceModifier;
      cumulativeTime += splitTime;
      cumulativeDistance += segmentKm;

      splits.push({
        segment: i + 1,
        distanceKm: segmentKm,
        cumulativeDistance: Math.round(cumulativeDistance * 10) / 10,
        targetPaceSecPerKm: Math.round(targetPace.secPerKm * paceModifier),
        splitTime: Math.round(splitTime),
        splitTimeFormatted: this.formatTime(Math.round(splitTime)),
        cumulativeTime: Math.round(cumulativeTime),
        cumulativeTimeFormatted: this.formatTime(Math.round(cumulativeTime)),
        paceModifier,
        effortLevel,
        instruction: this.getSplitInstruction(effortLevel, i, totalSegments),
      });
    }

    // Calculate projected finish
    const projectedFinish = splits[totalSegments - 1].cumulativeTime;

    return {
      splits,
      projectedFinish,
      projectedFinishFormatted: this.formatTime(projectedFinish),
      strategy: this.getPacingStrategyDescription(distanceKm),
    };
  }

  /**
   * Calculate effort distribution across race
   * @param {number} distance - Distance in km
   * @param {Object} courseProfile - Course profile
   * @param {Object} athlete - Athlete data
   * @returns {Object} Effort zones
   */
  static calculateEffortDistribution(distance, courseProfile, athlete) {
    // Base distribution patterns
    const patterns = {
      '5k': { start: 18, middle: 52, finish: 30 },
      '10k': { start: 17, middle: 50, finish: 33 },
      halfmarathon: { start: 15, middle: 52, finish: 33 },
      marathon: { start: 15, middle: 50, finish: 35 },
    };

    const basePattern = patterns[distance] || patterns['10k'];

    // Adjust for course profile
    let adjustedPattern = { ...basePattern };
    if (courseProfile?.totalClimbing > 500) {
      // Hilly course - shift more effort to middle
      adjustedPattern = {
        start: basePattern.start - 2,
        middle: basePattern.middle + 4,
        finish: basePattern.finish - 2,
      };
    }

    // Adjust for athlete strengths/weaknesses
    if (athlete.weakness === 'hills') {
      adjustedPattern.start -= 2;
      adjustedPattern.finish += 2;
    }

    // Calculate HR targets
    const maxHR = athlete.maxHR || 185;
    const zones = [
      {
        zone: 1,
        name: 'Recovery',
        effort: 10,
        hrRange: [Math.round(maxHR * 0.6), Math.round(maxHR * 0.7)],
      },
      {
        zone: 2,
        name: 'Easy',
        effort: 25,
        hrRange: [Math.round(maxHR * 0.7), Math.round(maxHR * 0.75)],
      },
      {
        zone: 3,
        name: 'Steady',
        effort: 35,
        hrRange: [Math.round(maxHR * 0.75), Math.round(maxHR * 0.82)],
      },
      {
        zone: 4,
        name: 'Threshold',
        effort: 25,
        hrRange: [Math.round(maxHR * 0.82), Math.round(maxHR * 0.88)],
      },
      { zone: 5, name: 'VO2max', effort: 5, hrRange: [Math.round(maxHR * 0.88), maxHR] },
    ];

    return {
      effortPattern: adjustedPattern,
      perceivedEffort: {
        start: 6,
        middle: 7,
        finish: 8,
      },
      targetHeartRate: {
        start: zones[2].hrRange,
        middle: zones[3].hrRange,
        finish: zones[4].hrRange,
      },
      zones,
      description: this.getEffortDescription(distance, adjustedPattern),
    };
  }

  /**
   * Generate nutrition strategy for race
   * @param {number} distance - Distance in km
   * @param {number} targetTime - Target time in seconds
   * @returns {Object} Nutrition plan
   */
  static generateNutritionStrategy(distance, targetTime) {
    const durationHours = targetTime / 3600;
    const needsCarb = durationHours >= 1.5;

    const recommendations = [];

    // Pre-race (2-3 hours before)
    recommendations.push({
      timing: 'pre_race',
      time: '2-3 hours before',
      recommendation:
        '1.5-2g carbs per kg body weight. Low-fiber, low-fat. Example: bagel with nut butter, banana, sports drink.',
      examples: ['Oatmeal with banana', 'White bread with honey', 'Sports drink with energy bar'],
    });

    // Pre-race (30 min)
    recommendations.push({
      timing: 'pre_race_30min',
      time: '30 minutes before',
      recommendation: 'Small amount of quick carbs. Example: energy gel or half a banana.',
      examples: ['Energy gel', 'Banana', 'Sports chews'],
    });

    // During race
    if (distance >= 10) {
      const carbGramsPerHour = durationHours >= 2.5 ? 60 : 45;
      const totalCarbs = Math.round(carbGramsPerHour * durationHours);

      recommendations.push({
        timing: 'during_race',
        interval: distance >= 30 ? 'Every 30 minutes' : 'Every 20 minutes',
        carbTarget: `${carbGramsPerHour}g carbs per hour`,
        totalCarbTarget: `${totalCarbs}g total during race`,
        recommendation:
          'Practice nutrition during training long runs. Aim for 30-60g carbs per hour depending on duration and intensity.',
        options: [
          { type: 'gels', amount: '1 gel = 20-25g carbs', frequency: 'Every 20-30 min' },
          { type: ' chews', amount: '2-3 pieces = 20-30g carbs', frequency: 'Every 25-30 min' },
          {
            type: 'sports_drink',
            amount: '8oz = 15-20g carbs',
            frequency: 'Every 15-20 min at aid stations',
          },
          { type: 'real_food', amount: 'banana, dates', frequency: 'If tolerable' },
        ],
      });
    }

    // Post-race recovery
    recommendations.push({
      timing: 'post_race',
      time: 'Within 30-60 minutes',
      recommendation:
        'Recovery window - consume 1-1.5g carbs per kg body weight with protein (20-30g). Example: chocolate milk, protein shake, or meal.',
      target: {
        carbs: '1-1.5g per kg',
        protein: '20-30g',
      },
    });

    return {
      recommendations,
      warning:
        'Test all nutrition products during training - race day is not the time to try new products',
      keyPrinciple: 'Practice your race nutrition during long training runs',
    };
  }

  /**
   * Generate hydration plan
   * @param {number} distance - Distance in km
   * @param {Object} weather - Weather conditions
   * @returns {Object} Hydration plan
   */
  static generateHydrationPlan(distance, weather) {
    const temp = weather?.temperature || 15; // Celsius
    const humidity = weather?.humidity || 60;

    const isHot = temp > 22;
    const isHumid = humidity > 70;

    const recommendations = [];

    // Pre-race hydration
    recommendations.push({
      timing: 'pre_race',
      time: '3 hours before',
      recommendation: isHot
        ? 'Drink 500-600ml water or sports drink. Continue sipping up to 1 hour before.'
        : 'Drink 400-500ml water in the hour leading up to race.',
      priority: 'high',
    });

    // During race
    if (distance >= 5) {
      const ozPerHour = isHot ? 24 : 16;
      const intervals = distance >= 30 ? 'Every aid station' : 'Every 5-7km';

      recommendations.push({
        timing: 'during_race',
        interval: intervals,
        amount: `${ozPerHour} oz (~${Math.round(ozPerHour / 30)} cups) per hour`,
        note: isHot
          ? 'Increase in heat - consider sports drink for electrolytes'
          : 'Monitor thirst - drinking too much can be as problematic as too little',
        priority: 'high',
      });
    }

    // electrolytes
    if (isHot || isHumid) {
      recommendations.push({
        timing: 'electrolytes',
        recommendation:
          'In hot/humid conditions, prioritize sodium replacement. Aim for 300-600mg sodium per hour. Consider salt tablets or electrolyte drinks.',
        priority: 'high',
      });
    }

    return {
      recommendations,
      weatherConditions: { temp, humidity },
      assessment:
        isHot && isHumid
          ? 'HOT AND HUMID - Extra attention to hydration and electrolytes critical'
          : isHot
            ? 'WARM - Increase hydration focus'
            : 'MODERATE - Standard hydration protocol',
      caution:
        'Do not overdrink - exercise-associated hyponatremia is a real risk. Drink to thirst.',
    };
  }

  /**
   * Generate mental strategy
   * @param {number | string} distance - Distance in km or race label
   * @param {number} targetTime - Target time in seconds
   * @param {Object} athlete - Athlete data
   * @returns {Object} Mental strategy
   */
  static generateMentalStrategy(distance, targetTime, athlete) {
    const strategies = [];

    // Visualization
    strategies.push({
      phase: 'pre_race',
      title: 'Visualization',
      practice:
        "2-3 days before race, visualize the entire course: terrain, crowds, how you'll handle challenging sections. See yourself executing your pacing plan and finishing strong.",
      duration: '5-10 minutes daily',
    });

    // Mantras
    const mantras = {
      '5k': ['Trust your training', 'Strong and steady', 'Every km counts'],
      '10k': ['Relax and flow', 'One step at a time', "You're built for this"],
      halfmarathon: ['Embrace the journey', 'Patience pays', 'One mile at a time'],
      marathon: ['Start slow, finish strong', 'This is your time', 'Trust the process', 'Dig deep'],
    };

    strategies.push({
      phase: 'during_race',
      title: 'Race Mantras',
      mantras: mantras[distance] || mantras['10k'],
      instruction:
        'Choose 1-2 mantras that resonate. Repeat during difficult moments, especially at mile 20 in marathon or final 3km in shorter races.',
    });

    // Pain management
    strategies.push({
      phase: 'during_race',
      title: 'Pain Management',
      approach:
        distance === 'marathon'
          ? 'Split race into three parts: 0-32km (enjoy it), 32-38km (embrace the hurt), 38-42km (commit to the finish)'
          : 'Divide mentally in halves or thirds. Focus only on the current segment.',
      keyInsight: 'Acknowledge discomfort without judgment. Pain is temporary, pride is forever.',
    });

    // Focus points
    strategies.push({
      phase: 'during_race',
      title: 'Focus Points',
      points: [
        'Form: Shoulders relaxed, arms swinging naturally, cadence smooth',
        'Breathing: Deep and rhythmic when struggling',
        'Effort: Maintain target effort, not target pace',
        'Environment: Use crowds, scenery, other runners for energy',
      ],
    });

    return {
      strategies,
      topTip: this.getTopTip(distance, targetTime, athlete),
    };
  }

  /**
   * Generate race day timeline
   * @param {string} startTime - Race start time (HH:MM)
   * @returns {Object} Timeline
   */
  static generateRaceDayTimeline(startTime) {
    const [hours, minutes] = (startTime || '07:00').split(':').map(Number);
    const startDate = new Date();
    startDate.setHours(hours, minutes, 0, 0);

    const wakeTime = new Date(startDate.getTime() - 3 * 60 * 60 * 1000); // 3 hours before
    const breakfastTime = new Date(startDate.getTime() - 2.5 * 60 * 60 * 1000);
    const leaveTime = new Date(startDate.getTime() - 1.5 * 60 * 60 * 1000);
    const arriveTime = new Date(startDate.getTime() - 45 * 60 * 1000);
    const warmupTime = new Date(startDate.getTime() - 20 * 60 * 1000);

    const formatTime = (date) => date.toTimeString().slice(0, 5);

    return {
      wake: { time: formatTime(wakeTime), activity: 'Wake up, light stretching, bathroom' },
      breakfast: {
        time: formatTime(breakfastTime),
        activity: 'Pre-race meal (see nutrition strategy)',
      },
      hydrate: {
        time: formatTime(new Date(startDate.getTime() - 2 * 60 * 60 * 1000)),
        activity: 'Continue hydrating with water/sports drink',
      },
      leave: { time: formatTime(leaveTime), activity: 'Leave for race venue' },
      arrive: { time: formatTime(arriveTime), activity: 'Arrive, locate start, drop gear bag' },
      warmup: {
        time: formatTime(warmupTime),
        activity: 'Easy jog 10-15 min, dynamic stretching, 2-3 strides',
      },
      start: { time: startTime, activity: 'RACE START - Trust your training' },
      finish: { time: 'TBD', activity: 'Finish line - congratulations!' },
    };
  }

  /**
   * Generate contingency plans
   * @param {number} distance - Distance in km
   * @param {Object} pacingPlan - Pacing plan
   * @returns {Array} Contingency plans
   */
  static generateContingencyPlans(distance, pacingPlan) {
    const contingencies = [];

    // If starting too fast
    contingencies.push({
      scenario: 'Starting too fast (first 2km)',
      trigger: 'Feeling out of breath or HR too high in first 5 minutes',
      response:
        'Acknowledge the mistake, DO NOT SLOW DOWN further, just hold target pace. First km is done - reset to plan.',
      keyPoint: 'Do not chase others who went out fast',
    });

    // If hitting the wall (marathon)
    if (distance >= 40) {
      contingencies.push({
        scenario: 'Hitting the wall (km 30-35)',
        trigger: "Sudden energy drop, heavy legs, can't maintain pace",
        response:
          'Walk for 30 seconds, take in nutrition/hydration, start running again at slower pace. Break remaining distance into 5km chunks.',
        keyPoint: 'The wall is mental - your body has more fuel than your brain thinks',
      });
    }

    // If weather changes
    contingencies.push({
      scenario: 'Weather turns hot',
      trigger: 'Feeling overheated, excessive sweating, nausea',
      response:
        'Slow pace by 5-10%, dump water on head at each aid station, take electrolytes. Accept time loss.',
      keyPoint: 'Heat illness is serious - safety first',
    });

    // If stomach issues
    contingencies.push({
      scenario: 'Stomach/GI issues',
      trigger: 'Nausea, bloating, cramping, need to use restroom',
      response:
        'If mild: back off effort,固体食物. If severe: walk, assess, consider DNF if not improving.',
      keyPoint: 'A DNF is better than a DNS (did not start) due to GI issues',
    });

    return contingencies;
  }

  // Helper methods
  static formatPace(secondsPerKm) {
    const mins = Math.floor(secondsPerKm / 60);
    const secs = Math.round(secondsPerKm % 60);
    return `${mins}:${secs.toString().padStart(2, '0')}/km`;
  }

  static formatTime(seconds) {
    const hrs = Math.floor(seconds / 3600);
    const mins = Math.floor((seconds % 3600) / 60);
    const secs = Math.round(seconds % 60);

    if (hrs > 0) {
      return `${hrs}:${mins.toString().padStart(2, '0')}:${secs.toString().padStart(2, '0')}`;
    }
    return `${mins}:${secs.toString().padStart(2, '0')}`;
  }

  static getSplitInstruction(effortLevel, segmentIndex, totalSegments) {
    const instructions = {
      easy_start: 'Settle in, stay relaxed, find your rhythm',
      steady: 'Hold target effort, stay locked in',
      hill_climb: 'Shorten stride, increase effort, power to the top',
      downhill_recovery: 'Let gravity work, maintain form, use the descent',
      kick: 'Time to push - empty the tank',
      target: 'On pace, execute your plan',
    };
    return instructions[effortLevel] || instructions['target'];
  }

  static getPacingStrategyDescription(distance) {
    const strategies = {
      '5k': 'Even pacing with a strong finish is optimal for 5K. Start controlled, build through middle, finish fast.',
      '10k': 'Even to slightly positive split works well. Go out at threshold pace and hold.',
      halfmarathon: 'Start conservative, build into race effort by halfway, push the second half.',
      marathon:
        'Start very conservative (-3 to -5 sec/km). Negative split strategy: finish stronger than you start.',
    };
    return strategies[distance] || strategies['10k'];
  }

  static getEffortDescription(distance, pattern) {
    if (distance >= 40) {
      return `Marathon effort distribution: ${pattern.start}% easy start, ${pattern.middle}% steady state, ${pattern.finish}% finishing effort`;
    }
    return `Effort distribution: ${pattern.start}% controlled start, ${pattern.middle}% race effort, ${pattern.finish}% strong finish`;
  }

  static getTopTip(distance, targetTime, athlete) {
    const tips = {
      '5k': "The 5K is over before you know it - commit to the pain early and it'll be done.",
      '10k': 'Your body wants to go slower than your brain thinks - trust your training.',
      halfmarathon: 'Half marathons are won in the first 10K by not going out too hard.',
      marathon: 'Respect the distance. The marathon truly begins at mile 20.',
    };

    if (athlete.targetPace) {
      const tipByPace = {
        '5:00': 'At your pace, 5:00/km is sustainable - trust it.',
        '4:00': 'Sub-4/km pace requires discipline - hold back early.',
        '3:30': 'Elite pace - every second counts. Execute perfectly.',
      };
      return tipByPace[athlete.targetPace] || tips[distance];
    }
    return tips[distance] || 'Trust your training.';
  }

  static calculateStrategyConfidence(athlete, recentRaceTimes) {
    let confidence = 50;

    if (athlete.thresholdPace) confidence += 20;
    if (athlete.vo2max) confidence += 10;
    if (recentRaceTimes && recentRaceTimes.length > 0) {
      confidence += 15 + Math.min(10, recentRaceTimes.length * 2);
    }
    if (athlete.trainingHistory?.length > 12) confidence += 10;

    return Math.min(95, confidence);
  }
}

module.exports = RaceStrategyService;
