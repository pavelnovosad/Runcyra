/**
 * Calculates splits from activity stream data
 * Groups data points by distance (1km or 1 mile)
 */

function calculateSplitsFromStream(streamData, unit = 'km') {
  if (!streamData || !streamData.length) return [];

  const splitDistance = unit === 'mile' ? 1609.34 : 1000; // meters
  const splits = [];
  let currentSplit = {
    distance: 0,
    elapsedTime: 0,
    movingTime: 0,
    elevationDifference: 0,
    heartrateSamples: [],
  };
  let splitStartTime = 0;
  let lastElevation = null;

  for (let i = 0; i < streamData.length; i++) {
    const point = streamData[i];
    const nextPoint = streamData[i + 1];

    // Accumulate distance
    if (point.distance && nextPoint && nextPoint.distance) {
      const distDiff = nextPoint.distance - point.distance;
      currentSplit.distance += distDiff;
      currentSplit.elapsedTime = point.elapsedTime || 0;

      // Track moving time if velocity > 0
      if (point.velocity && point.velocity > 0) {
        currentSplit.movingTime += nextPoint.elapsedTime - point.elapsedTime;
      }

      // Elevation change
      if (point.altitude != null && lastElevation != null) {
        currentSplit.elevationDifference += point.altitude - lastElevation;
      }
      if (point.altitude != null) {
        lastElevation = point.altitude;
      }

      // Heart rate
      if (point.heartrate) {
        currentSplit.heartrateSamples.push(point.heartrate);
      }

      // Check if we've completed a split
      if (currentSplit.distance >= splitDistance) {
        splits.push({
          distance: currentSplit.distance,
          elapsedTime: currentSplit.elapsedTime,
          movingTime: currentSplit.movingTime,
          paceSeconds:
            currentSplit.distance > 0
              ? currentSplit.elapsedTime / (currentSplit.distance / 1000)
              : null,
          elevationDifference: currentSplit.elevationDifference,
          averageHeartrate:
            currentSplit.heartrateSamples.length > 0
              ? currentSplit.heartrateSamples.reduce((a, b) => a + b, 0) /
                currentSplit.heartrateSamples.length
              : null,
        });

        // Reset for next split
        currentSplit = {
          distance: 0,
          elapsedTime: 0,
          movingTime: 0,
          elevationDifference: 0,
          heartrateSamples: [],
        };
        lastElevation = null;
      }
    }
  }

  // Add any remaining data as a partial split
  if (currentSplit.distance > 0) {
    splits.push({
      distance: currentSplit.distance,
      elapsedTime: currentSplit.elapsedTime,
      movingTime: currentSplit.movingTime,
      paceSeconds:
        currentSplit.distance > 0
          ? currentSplit.elapsedTime / (currentSplit.distance / 1000)
          : null,
      elevationDifference: currentSplit.elevationDifference,
      averageHeartrate:
        currentSplit.heartrateSamples.length > 0
          ? currentSplit.heartrateSamples.reduce((a, b) => a + b, 0) /
            currentSplit.heartrateSamples.length
          : null,
    });
  }

  return splits;
}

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
  calculateSplitsFromStream,
  analyzeSplits,
  formatPace,
};
