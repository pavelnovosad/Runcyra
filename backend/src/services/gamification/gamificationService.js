/**
 * Gamification Service
 *
 * Achievements, streaks, badges, progress tracking
 */

class GamificationService {
  // Achievement definitions
  static achievements = {
    // Consistency achievements
    consistency: [
      {
        id: 'first_run',
        name: 'First Steps',
        description: 'Complete your first run',
        icon: '🎯',
        xp: 50,
      },
      {
        id: 'week_streak',
        name: 'Week Warrior',
        description: '7 day training streak',
        icon: '🔥',
        xp: 100,
      },
      {
        id: 'month_streak',
        name: 'Monthly Machine',
        description: '30 day training streak',
        icon: '💎',
        xp: 500,
      },
      {
        id: 'century_runs',
        name: 'Century Club',
        description: 'Complete 100 runs',
        icon: '🏆',
        xp: 300,
      },
      { id: '500_runs', name: 'Half K', description: 'Complete 500 runs', icon: '⭐', xp: 1000 },
    ],
    // Performance achievements
    performance: [
      {
        id: 'sub_30_5k',
        name: 'Breaking 30',
        description: 'Run a sub-30 minute 5K',
        icon: '⚡',
        xp: 400,
      },
      {
        id: 'sub_25_5k',
        name: 'Speed Demon',
        description: 'Run a sub-25 minute 5K',
        icon: '🚀',
        xp: 600,
      },
      {
        id: 'sub_20_5k',
        name: 'Elite Sprinter',
        description: 'Run a sub-20 minute 5K',
        icon: '🔥',
        xp: 1000,
      },
      {
        id: 'sub_4_marathon',
        name: 'Sub-4 Hour Marathon',
        description: 'Complete marathon under 4 hours',
        icon: '👑',
        xp: 1500,
      },
      {
        id: 'sub_3_marathon',
        name: 'Marathon Master',
        description: 'Complete marathon under 3 hours',
        icon: '💎',
        xp: 2500,
      },
    ],
    // Volume achievements
    volume: [
      {
        id: 'first_10k',
        name: 'Double Digits',
        description: 'Run 10km in a single session',
        icon: '🎯',
        xp: 100,
      },
      {
        id: 'first_half',
        name: 'Halfway There',
        description: 'Complete a half marathon',
        icon: '🏃',
        xp: 250,
      },
      {
        id: 'first_marathon',
        name: 'Marathon Finisher',
        description: 'Complete a full marathon',
        icon: '🏅',
        xp: 1000,
      },
      {
        id: '100km_week',
        name: 'Century Week',
        description: 'Run 100km in a single week',
        icon: '💪',
        xp: 400,
      },
      {
        id: '200km_week',
        name: 'Ultra Week',
        description: 'Run 200km in a single week',
        icon: '⚡',
        xp: 800,
      },
    ],
    // Special achievements
    special: [
      {
        id: 'early_bird',
        name: 'Early Bird',
        description: 'Complete a run before 6am',
        icon: '🌅',
        xp: 75,
      },
      {
        id: 'night_owl',
        name: 'Night Owl',
        description: 'Complete a run after 10pm',
        icon: '🌙',
        xp: 75,
      },
      {
        id: 'social_run',
        name: 'Team Player',
        description: 'Complete a group activity',
        icon: '👥',
        xp: 100,
      },
      {
        id: 'streak_breaker',
        name: 'Resilient',
        description: 'Return after 7+ day streak break',
        icon: '💪',
        xp: 150,
      },
    ],
  };

  /**
   * Check for new achievements
   * @param {Object} athleteStats - Current athlete statistics
   * @returns {Object} New achievements unlocked
   */
  static checkAchievements(athleteStats) {
    const { totalRuns, longestStreak, currentStreak, distances, times, weeklyVolume } =
      athleteStats;
    const newAchievements = [];

    // Check streak achievements
    if (currentStreak >= 30) {
      const achievement = this.achievements.consistency.find((a) => a.id === 'month_streak');
      if (!athleteStats.unlockedAchievements?.includes(achievement.id)) {
        newAchievements.push(achievement);
      }
    } else if (currentStreak >= 7) {
      const achievement = this.achievements.consistency.find((a) => a.id === 'week_streak');
      if (!athleteStats.unlockedAchievements?.includes(achievement.id)) {
        newAchievements.push(achievement);
      }
    }

    // Check total runs
    if (totalRuns >= 500) {
      const achievement = this.achievements.consistency.find((a) => a.id === '500_runs');
      if (!athleteStats.unlockedAchievements?.includes(achievement.id)) {
        newAchievements.push(achievement);
      }
    } else if (totalRuns >= 100) {
      const achievement = this.achievements.consistency.find((a) => a.id === 'century_runs');
      if (!athleteStats.unlockedAchievements?.includes(achievement.id)) {
        newAchievements.push(achievement);
      }
    }

    // Check distance achievements
    if (distances?.marathon >= 42195) {
      const achievement = this.achievements.volume.find((a) => a.id === 'first_marathon');
      if (!athleteStats.unlockedAchievements?.includes(achievement.id)) {
        newAchievements.push(achievement);
      }
    }
    if (distances?.halfMarathon >= 21097) {
      const achievement = this.achievements.volume.find((a) => a.id === 'first_half');
      if (!athleteStats.unlockedAchievements?.includes(achievement.id)) {
        newAchievements.push(achievement);
      }
    }

    // Check performance achievements
    if (times?.fiveK && times.fiveK < 30 * 60) {
      const achievement = this.achievements.performance.find((a) => a.id === 'sub_30_5k');
      if (!athleteStats.unlockedAchievements?.includes(achievement.id)) {
        newAchievements.push(achievement);
      }
    }

    // Check weekly volume
    if (weeklyVolume >= 200) {
      const achievement = this.achievements.volume.find((a) => a.id === '200km_week');
      if (!athleteStats.unlockedAchievements?.includes(achievement.id)) {
        newAchievements.push(achievement);
      }
    } else if (weeklyVolume >= 100) {
      const achievement = this.achievements.volume.find((a) => a.id === '100km_week');
      if (!athleteStats.unlockedAchievements?.includes(achievement.id)) {
        newAchievements.push(achievement);
      }
    }

    return {
      newAchievements,
      totalXP: newAchievements.reduce((sum, a) => sum + a.xp, 0),
      achievementCount: newAchievements.length,
    };
  }

  /**
   * Calculate XP and level from achievements and activity
   * @param {number} currentXP - Current XP
   * @param {number} achievementXP - XP from new achievements
   * @param {number} activityXP - XP from recent activity
   * @returns {Object} Level and progress
   */
  static calculateLevel(currentXP, achievementXP = 0, activityXP = 0) {
    const totalXP = currentXP + achievementXP + activityXP;
    const level = Math.floor(totalXP / 1000) + 1;
    const xpForCurrentLevel = totalXP % 1000;
    const xpForNextLevel = 1000;

    return {
      level,
      totalXP,
      xpForCurrentLevel,
      xpForNextLevel,
      progressPercent: Math.round((xpForCurrentLevel / xpForNextLevel) * 100),
    };
  }

  /**
   * Generate streak information
   * @param {Array} activityDates - Array of activity dates
   * @returns {Object} Streak data
   */
  static calculateStreaks(activityDates) {
    if (!activityDates || activityDates.length === 0) {
      return { currentStreak: 0, longestStreak: 0, lastActivity: null };
    }

    // Sort dates descending
    const sortedDates = activityDates.sort((a, b) => new Date(b).getTime() - new Date(a).getTime());
    const today = new Date();
    today.setHours(0, 0, 0, 0);

    // Check if most recent activity is today or yesterday
    const lastActivity = new Date(sortedDates[0]);
    lastActivity.setHours(0, 0, 0, 0);

    const daysSinceLast = Math.floor(
      (today.getTime() - lastActivity.getTime()) / (1000 * 60 * 60 * 24)
    );

    // Calculate current streak
    let currentStreak = 0;
    if (daysSinceLast <= 1) {
      currentStreak = 1;
      let checkDate = lastActivity;

      for (let i = 1; i < sortedDates.length; i++) {
        const prevDate = new Date(sortedDates[i]);
        prevDate.setHours(0, 0, 0, 0);

        const diff = Math.floor((checkDate.getTime() - prevDate.getTime()) / (1000 * 60 * 60 * 24));
        if (diff === 1) {
          currentStreak++;
          checkDate = prevDate;
        } else {
          break;
        }
      }
    }

    // Calculate longest streak
    let longestStreak = 0;
    let tempStreak = 1;

    for (let i = 0; i < sortedDates.length - 1; i++) {
      const current = new Date(sortedDates[i]);
      const next = new Date(sortedDates[i + 1]);
      current.setHours(0, 0, 0, 0);
      next.setHours(0, 0, 0, 0);

      const diff = Math.floor((current.getTime() - next.getTime()) / (1000 * 60 * 60 * 24));
      if (diff === 1) {
        tempStreak++;
      } else {
        longestStreak = Math.max(longestStreak, tempStreak);
        tempStreak = 1;
      }
    }
    longestStreak = Math.max(longestStreak, tempStreak);

    return {
      currentStreak,
      longestStreak,
      lastActivity: sortedDates[0],
      streakActive: currentStreak > 0,
      streakWarning: currentStreak > 0 && daysSinceLast === 1,
    };
  }

  /**
   * Get progress towards next achievement
   * @param {Object} athleteStats - Current stats
   * @returns {Array} Progress items
   */
  static getProgressToNextAchievements(athleteStats) {
    const progress = [];

    // Check all achievements not yet unlocked
    const allAchievements = Object.values(this.achievements).flat();

    for (const achievement of allAchievements) {
      if (athleteStats.unlockedAchievements?.includes(achievement.id)) continue;

      let current = 0;
      let target = 1;
      let description = '';

      if (achievement.id === 'week_streak') {
        current = athleteStats.currentStreak || 0;
        target = 7;
        description = `${current}/${target} day streak`;
      } else if (achievement.id === 'month_streak') {
        current = athleteStats.currentStreak || 0;
        target = 30;
        description = `${current}/${target} day streak`;
      } else if (achievement.id === 'century_runs') {
        current = athleteStats.totalRuns || 0;
        target = 100;
        description = `${current}/${target} runs`;
      } else if (achievement.id === 'first_marathon') {
        current = athleteStats.farthestRun || 0;
        target = 42195;
        description = current > 0 ? `${(current / 1000).toFixed(1)}/${42.195}km` : '0/42.195km';
      }

      progress.push({
        achievement,
        current,
        target,
        progressPercent: Math.min(100, Math.round((current / target) * 100)),
        description,
        estimatedCompletions: this.estimateCompletion(achievement, athleteStats),
      });
    }

    // Return top 5 closest
    return progress.sort((a, b) => b.progressPercent - a.progressPercent).slice(0, 5);
  }

  static estimateCompletion(achievement, athleteStats) {
    // Simple estimation based on current rate
    if (achievement.id.includes('streak')) {
      const currentStreak = athleteStats.currentStreak || 0;
      if (currentStreak === 0) return 'Start training!';
      return 'Keep the streak going!';
    }

    return 'Keep training consistently';
  }
}

module.exports = GamificationService;
