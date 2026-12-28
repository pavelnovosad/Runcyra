/**
 * Analyzes splits for insights
 */
function analyzeSplits(splits) {
  if (!splits || splits.length < 2) {
    return {
      fastestSplit: null,
      slowestSplit: null,
      paceConsistency: null,
      fatigueFactor: null,
      splitTrend: 'insufficient_data',
    };
  }

  const paces = splits.filter((s) => s.paceSeconds != null).map((s) => s.paceSeconds);

  if (paces.length === 0) {
    return {
      fastestSplit: null,
      slowestSplit: null,
      paceConsistency: null,
      fatigueFactor: null,
      splitTrend: 'insufficient_data',
    };
  }

  const fastestIndex = paces.indexOf(Math.min(...paces));
  const slowestIndex = paces.indexOf(Math.max(...paces));
  const avgPace = paces.reduce((a, b) => a + b, 0) / paces.length;

  // Calculate pace consistency (coefficient of variation)
  const variance = paces.reduce((sum, pace) => sum + Math.pow(pace - avgPace, 2), 0) / paces.length;
  const stdDev = Math.sqrt(variance);
  const consistency = 100 - (stdDev / avgPace) * 100;

  // Calculate fatigue factor (pace drop from first half to second half)
  const midpoint = Math.floor(paces.length / 2);
  const firstHalfAvg = paces.slice(0, midpoint).reduce((a, b) => a + b, 0) / midpoint;
  const secondHalfAvg =
    paces.slice(midpoint).reduce((a, b) => a + b, 0) / (paces.length - midpoint);
  const fatigueFactor =
    secondHalfAvg > 0 ? ((secondHalfAvg - firstHalfAvg) / firstHalfAvg) * 100 : 0;

  // Determine trend
  let splitTrend = 'even';
  if (fatigueFactor > 10) {
    splitTrend = 'fade';
  } else if (fatigueFactor < -10) {
    splitTrend = 'negative_split';
  }

  return {
    fastestSplit: {
      index: fastestIndex,
      pace: paces[fastestIndex],
      paceFormatted: formatPace(paces[fastestIndex]),
    },
    slowestSplit: {
      index: slowestIndex,
      pace: paces[slowestIndex],
      paceFormatted: formatPace(paces[slowestIndex]),
    },
    paceConsistency: consistency.toFixed(1),
    fatigueFactor: fatigueFactor.toFixed(1),
    splitTrend,
    averagePace: avgPace,
    averagePaceFormatted: formatPace(avgPace),
  };
}

function formatPace(secondsPerKm) {
  if (!secondsPerKm || secondsPerKm <= 0) return '--:--';
  const mins = Math.floor(secondsPerKm / 60);
  const secs = Math.round(secondsPerKm % 60);
  return `${mins}:${secs.toString().padStart(2, '0')}`;
}

module.exports = {
  analyzeSplits,
  formatPace,
};
