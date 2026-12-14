/**
 * Competition Engine
 *
 * Challenges, head-to-head races, rankings, race events
 */

class CompetitionEngine {
  /**
   * Create a new challenge
   * @param {Object} challengeData - Challenge parameters
   * @returns {Object} Challenge
   */
  static createChallenge(challengeData) {
    const {
      creatorId,
      type, // 'distance', 'time', 'consistency'
      target,
      duration, // days
      participants = [],
    } = challengeData;

    return {
      id: this.generateId(),
      creatorId,
      type,
      target,
      duration,
      startDate: new Date().toISOString(),
      endDate: this.calculateEndDate(duration),
      participants: participants.length > 0 ? participants : [{ userId: creatorId, progress: 0 }],
      status: 'active',
      createdAt: new Date().toISOString(),
    };
  }

  /**
   * Join an existing challenge
   * @param {Object} challenge - Challenge to join
   * @param {string} userId - User joining
   * @returns {Object} Updated challenge
   */
  static joinChallenge(challenge, userId) {
    if (challenge.participants.find((p) => p.userId === userId)) {
      return { error: 'Already joined' };
    }

    return {
      ...challenge,
      participants: [
        ...challenge.participants,
        { userId, progress: 0, joinedAt: new Date().toISOString() },
      ],
    };
  }

  /**
   * Update challenge progress
   * @param {Object} challenge - Challenge
   * @param {string} userId - User updating
   * @param {number} progress - New progress value
   * @returns {Object} Updated challenge
   */
  static updateProgress(challenge, userId, progress) {
    const participants = challenge.participants.map((p) =>
      p.userId === userId ? { ...p, progress, lastUpdate: new Date().toISOString() } : p
    );

    return {
      ...challenge,
      participants,
    };
  }

  /**
   * Get challenge leaderboard
   * @param {Object} challenge - Challenge with participants
   * @returns {Array} Sorted leaderboard
   */
  static getLeaderboard(challenge) {
    return [...challenge.participants]
      .sort((a, b) => b.progress - a.progress)
      .map((p, index) => ({
        rank: index + 1,
        ...p,
      }));
  }

  /**
   * Calculate head-to-head race result
   * @param {Object} raceData - Race data for both athletes
   * @returns {Object} Race analysis
   */
  static calculateHeadToHead(raceData) {
    const { athlete1, athlete2, distance } = raceData;

    // Compare performance
    const perf1 = this.normalizePerformance(athlete1.time, distance);
    const perf2 = this.normalizePerformance(athlete2.time, distance);

    const winner = perf1 < perf2 ? athlete1.userId : athlete2.userId;
    const margin = Math.abs(perf1 - perf2);

    return {
      winner,
      margin: Math.round(margin * 10) / 10,
      athlete1Performance: Math.round(perf1 * 100) / 100,
      athlete2Performance: Math.round(perf2 * 100) / 100,
      advantage: winner === athlete1.userId ? 'athlete1' : 'athlete2',
      predictedNext: this.predictNextRaceOutcome(perf1, perf2),
    };
  }

  static normalizePerformance(timeSeconds, distanceMeters) {
    // Normalize to seconds per km
    return (timeSeconds / distanceMeters) * 1000;
  }

  static predictNextRaceOutcome(perf1, perf2) {
    const avgPerformance = (perf1 + perf2) / 2;
    const difference = Math.abs(perf1 - perf2);

    // Athlete with better performance likely to win again
    const winnerPerf = Math.min(perf1, perf2);

    return {
      likelyWinner: perf1 < perf2 ? 'athlete1' : 'athlete2',
      confidence: Math.min(95, 50 + difference * 10),
      expectedMargin: Math.round(difference * 0.8 * 10) / 10,
    };
  }

  /**
   * Generate race event predictions
   * @param {Object} athleteData - Athlete info
   * @param {Array} upcomingRaces - Race calendar
   * @returns {Object} Race predictions
   */
  static generateRacePredictions(athleteData, upcomingRaces) {
    return upcomingRaces.map((race) => {
      const prediction = this.predictRacePerformance(athleteData, race.distance);

      return {
        race,
        predictedTime: prediction.timeFormatted,
        predictedPace: prediction.paceMinPerKm,
        confidence: prediction.confidence,
        comparison: race.targetTime
          ? this.compareToTarget(prediction.timeSeconds, race.targetTime)
          : null,
      };
    });
  }

  static predictRacePerformance(athleteData, distance) {
    const { vo2max, lactateThresholdPace } = athleteData;

    // Use threshold pace for estimation
    const pace = lactateThresholdPace || 5.5;
    const timeSeconds = pace * 60 * distance;

    return {
      timeSeconds: Math.round(timeSeconds),
      timeFormatted: this.formatTime(timeSeconds),
      paceMinPerKm: pace.toFixed(2),
      confidence: 70 + (athleteData.recentRaces?.length || 0) * 5,
    };
  }

  static compareToTarget(predictedSeconds, targetSeconds) {
    const difference = predictedSeconds - targetSeconds;
    return {
      differenceSeconds: Math.round(difference),
      differenceFormatted: this.formatTime(Math.abs(difference)),
      beatTarget: difference < 0,
      percentDifference: Math.round((difference / targetSeconds) * 100 * 10) / 10,
    };
  }

  /**
   * Get weekly competition summary
   * @param {Array} challenges - Active challenges
   * @param {Object} weeklyStats - Weekly statistics
   * @returns {Object} Competition summary
   */
  static getWeeklySummary(challenges, weeklyStats) {
    const activeChallenges = challenges.filter((c) => c.status === 'active');
    const completedChallenges = challenges.filter((c) => c.status === 'completed');

    return {
      activeChallenges: activeChallenges.length,
      challengesWon: completedChallenges.filter((c) => c.winner === weeklyStats.userId).length,
      rankingChanges: weeklyStats.rankingChange || 0,
      competitionsEntered: completedChallenges.length,
      topFinishes: this.getTopFinishes(completedChallenges, weeklyStats.userId),
    };
  }

  static getTopFinishes(completedChallenges, userId) {
    return completedChallenges
      .filter((c) => c.participants.find((p) => p.userId === userId))
      .map((c) => {
        const standings = this.getLeaderboard(c);
        const userStanding = standings.find((s) => s.userId === userId);
        return { challengeId: c.id, rank: userStanding?.rank || 0 };
      })
      .filter((s) => s.rank <= 3);
  }

  static generateId() {
    return `challenge_${Date.now()}_${Math.random().toString(36).slice(2, 11)}`;
  }

  static calculateEndDate(days) {
    const date = new Date();
    date.setDate(date.getDate() + days);
    return date.toISOString();
  }

  static formatTime(seconds) {
    const hrs = Math.floor(seconds / 3600);
    const mins = Math.floor((seconds % 3600) / 60);
    const secs = Math.round(seconds % 60);
    return hrs > 0
      ? `${hrs}:${mins.toString().padStart(2, '0')}:${secs.toString().padStart(2, '0')}`
      : `${mins}:${secs.toString().padStart(2, '0')}`;
  }
}

module.exports = CompetitionEngine;
