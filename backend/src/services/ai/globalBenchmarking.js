/**
 * Global Benchmarking Engine
 *
 * Compares athlete to global percentiles and rankings context
 */

class GlobalBenchmarkingEngine {
  // Reference data based on Strava/World Athletics population data
  static percentileData = {
    running: {
      // VO2max percentiles by age/gender
      vo2max: {
        '20-29_male': { p25: 42, p50: 48, p75: 54, p90: 60, p95: 65 },
        '30-39_male': { p25: 40, p50: 45, p75: 52, p90: 58, p95: 62 },
        '40-49_male': { p25: 38, p50: 43, p75: 49, p90: 55, p95: 60 },
        '50-59_male': { p25: 35, p50: 40, p75: 46, p90: 52, p95: 56 },
        '20-29_female': { p25: 38, p50: 42, p75: 48, p90: 54, p95: 58 },
        '30-39_female': { p25: 36, p50: 40, p75: 46, p90: 52, p95: 56 },
        '40-49_female': { p25: 34, p50: 38, p75: 44, p90: 50, p95: 54 },
        '50-59_female': { p25: 32, p50: 36, p75: 42, p90: 48, p95: 52 },
      },
      // Race time percentiles (minutes) for 5K
      fiveK: {
        '20-29_male': { p25: 28, p50: 24, p75: 21, p90: 19, p95: 18 },
        '30-39_male': { p25: 30, p50: 25, p75: 22, p90: 20, p95: 19 },
        '40-49_male': { p25: 33, p50: 27, p75: 24, p90: 21, p95: 20 },
        '50-59_male': { p25: 36, p50: 30, p75: 26, p90: 23, p95: 22 },
        '20-29_female': { p25: 32, p50: 27, p75: 24, p90: 22, p95: 21 },
        '30-39_female': { p25: 34, p50: 29, p75: 25, p90: 23, p95: 22 },
        '40-49_female': { p25: 37, p50: 31, p75: 27, p90: 24, p95: 23 },
        '50-59_female': { p25: 40, p50: 34, p75: 30, p90: 27, p95: 25 },
      },
      // Marathon percentiles
      marathon: {
        '20-29_male': { p25: 260, p50: 220, p75: 180, p90: 165, p95: 155 },
        '30-39_male': { p25: 280, p50: 230, p75: 195, p90: 175, p95: 165 },
        '40-49_male': { p25: 300, p50: 250, p75: 215, p90: 190, p95: 180 },
        '50-59_male': { p25: 330, p50: 280, p75: 240, p90: 215, p95: 200 },
        '20-29_female': { p25: 300, p50: 260, p75: 225, p90: 200, p95: 190 },
        '30-39_female': { p25: 320, p50: 275, p75: 240, p90: 215, p95: 200 },
        '40-49_female': { p25: 350, p50: 300, p75: 260, p90: 230, p95: 215 },
        '50-59_female': { p25: 380, p50: 330, p75: 285, p90: 255, p95: 240 },
      },
    },
  };

  /**
   * Get comprehensive benchmark comparison
   * @param {Object} athleteData - Athlete metrics
   * @returns {Object} Benchmark analysis
   */
  static getBenchmark(athleteData) {
    const { vo2max, raceTimes, age, gender, discipline } = athleteData;

    const category = `${age}-${gender}`;
    const benchmarks = this.percentileData[discipline] || this.percentileData.running;

    return {
      vo2max: this.compareVO2max(vo2max, category, benchmarks),
      raceTimes: this.compareRaceTimes(raceTimes, category, benchmarks),
      overall: this.calculateOverallPercentile(athleteData, benchmarks),
    };
  }

  static compareVO2max(vo2max, category, benchmarks) {
    const vo2Data = benchmarks.vo2max[category] || benchmarks.vo2max['30-39_male'];
    const percentile = this.calculatePercentile(vo2max, vo2Data);

    return {
      value: vo2max,
      percentile,
      percentileLabel: this.getPercentileLabel(percentile),
      comparison: this.getVO2maxComparison(vo2max, category),
      improvementSuggestion: this.suggestVO2maxImprovement(vo2max, vo2Data),
    };
  }

  static compareRaceTimes(raceTimes, category, benchmarks) {
    const results = {};

    for (const [distance, time] of Object.entries(raceTimes)) {
      const timeMinutes = this.convertToMinutes(time);
      const benchmarkData = benchmarks[distance] || benchmarks.fiveK;
      const categoryData = benchmarkData[category] || benchmarkData['30-39_male'];

      // For times, lower is better, so percentile calculation is inverted
      const percentile = this.calculateTimePercentile(timeMinutes, categoryData);

      results[distance] = {
        time,
        timeMinutes,
        percentile,
        percentileLabel: this.getPercentileLabel(percentile),
        comparison: this.getTimeComparison(timeMinutes, categoryData),
      };
    }

    return results;
  }

  static calculateOverallPercentile(athleteData, benchmarks) {
    const { vo2max, raceTimes, consistency, trainingAge } = athleteData;

    // Weight factors for overall score
    let score = 0;
    let weights = 0;

    // VO2max contributes 30%
    const vo2Data = benchmarks.vo2max['30-39_male'];
    score += this.calculatePercentile(vo2max, vo2Data) * 0.3;
    weights += 0.3;

    // Race times contribute 50%
    if (raceTimes.fiveK) {
      const timeMinutes = this.convertToMinutes(raceTimes.fiveK);
      const fiveKData = benchmarks.fiveK['30-39_male'];
      score += this.calculateTimePercentile(timeMinutes, fiveKData) * 0.2;
      weights += 0.2;
    }

    if (raceTimes.marathon) {
      const timeMinutes = this.convertToMinutes(raceTimes.marathon);
      const marathonData = benchmarks.marathon['30-39_male'];
      score += this.calculateTimePercentile(timeMinutes, marathonData) * 0.3;
      weights += 0.3;
    }

    // Consistency contributes 20%
    score += consistency * 100 * 0.2;
    weights += 0.2;

    return {
      overallPercentile: Math.round(score / weights),
      percentileLabel: this.getPercentileLabel(Math.round(score / weights)),
      category: this.getCategoryLabel(score / weights),
    };
  }

  static calculatePercentile(value, benchmarkData) {
    if (value >= benchmarkData.p95) return 95;
    if (value >= benchmarkData.p90) return 90;
    if (value >= benchmarkData.p75) return 75;
    if (value >= benchmarkData.p50) return 50;
    if (value >= benchmarkData.p25) return 25;
    return 10;
  }

  static calculateTimePercentile(timeMinutes, benchmarkData) {
    // Invert because lower time is better
    if (timeMinutes <= benchmarkData.p25) return 95;
    if (timeMinutes <= benchmarkData.p50) return 75;
    if (timeMinutes <= benchmarkData.p75) return 50;
    if (timeMinutes <= benchmarkData.p90) return 25;
    return 10;
  }

  static getPercentileLabel(percentile) {
    if (percentile >= 90) return 'Elite';
    if (percentile >= 75) return 'Advanced';
    if (percentile >= 50) return 'Intermediate';
    if (percentile >= 25) return 'Recreational';
    return 'Beginner';
  }

  static getCategoryLabel(percentile) {
    if (percentile >= 90) return 'World Class';
    if (percentile >= 80) return 'Elite';
    if (percentile >= 60) return 'Advanced';
    if (percentile >= 40) return 'Intermediate';
    if (percentile >= 20) return 'Developing';
    return 'Beginner';
  }

  static getVO2maxComparison(vo2max, category) {
    const comparisons = {
      '30-39_male': {
        p25: 'Better than 25% of similar athletes',
        p50: 'Better than 50% of similar athletes',
        p75: 'Better than 75% of similar athletes - excellent!',
        p90: 'Top 10% - elite level VO2max',
        p95: 'Top 5% - world-class potential',
      },
    };

    const data = comparisons[category] || comparisons['30-39_male'];
    // This is simplified - in production would use actual lookup
    return vo2max >= 60 ? data.p90 : vo2max >= 50 ? data.p75 : data.p50;
  }

  static getTimeComparison(timeMinutes, benchmarkData) {
    if (timeMinutes <= benchmarkData.p25) return 'Top 25% - very fast!';
    if (timeMinutes <= benchmarkData.p50) return 'Top 50% - competitive';
    if (timeMinutes <= benchmarkData.p75) return 'Top 75% - solid recreational';
    return 'Keep pushing - consistent training will improve this';
  }

  static suggestVO2maxImprovement(vo2max, benchmarkData) {
    const gap = benchmarkData.p75 - vo2max;
    if (gap <= 0) return "You're in great shape! Focus on race-specific training.";
    if (gap < 5)
      return `Add ${Math.round(gap)} ml/kg/min to reach top 25%. Speed work and tempo runs will help.`;
    return `Significant gap to top performers. Build aerobic base with consistent easy running first.`;
  }

  static convertToMinutes(time) {
    if (typeof time === 'number') return time;
    if (typeof time === 'string') {
      const parts = time.split(':');
      return parseInt(parts[0]) * 60 + parseInt(parts[1]);
    }
    return 0;
  }
}

module.exports = GlobalBenchmarkingEngine;
