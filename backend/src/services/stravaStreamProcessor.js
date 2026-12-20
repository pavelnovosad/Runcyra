'use strict';

const path = require('path');
const { Worker } = require('worker_threads');

const DEFAULT_WORKER_THRESHOLD_SECONDS = 600;
const MAX_STREAM_SECONDS = 86400;
const DEFAULT_WORKER_TIMEOUT_MS = 10000;
const DEFAULT_WORKER_RESOURCE_LIMITS = {
  maxOldGenerationSizeMb: 128,
  maxYoungGenerationSizeMb: 32,
};
const WORKER_SCRIPT_PATH = path.join(__dirname, 'stravaStreamWorker.js');

/**
 * Compute total duration in seconds from activity metadata and Strava time stream.
 */
function computeTotalSeconds(streams, activityData) {
  const timeSeries = Array.isArray(streams?.time?.data) ? streams.time.data : [];
  const lastStreamSecond =
    timeSeries.length > 0 ? Math.max(0, Math.round(timeSeries[timeSeries.length - 1] || 0)) : 0;
  return Math.max(Math.round(Number(activityData?.elapsed_time) || 0), lastStreamSecond);
}

/**
 * Single-pass O(N + totalSeconds) stream expansion without intermediate Map<second, object>
 * allocations. Pre-serializes all 7 JSONB columns so the caller avoids blocking JSON.stringify
 * on the main event loop when invoked inside a worker thread.
 */
function expandAndSerializeStreams(
  streams,
  activityData,
  { maxStreamSeconds = MAX_STREAM_SECONDS } = {}
) {
  const timeSeries = Array.isArray(streams?.time?.data) ? streams.time.data : [];
  const distanceSeries = Array.isArray(streams?.distance?.data) ? streams.distance.data : [];
  const altitudeSeries = Array.isArray(streams?.altitude?.data) ? streams.altitude.data : [];
  const heartRateSeries = Array.isArray(streams?.heartrate?.data) ? streams.heartrate.data : [];
  const speedSeries = Array.isArray(streams?.velocity_smooth?.data)
    ? streams.velocity_smooth.data
    : [];
  const wattsSeries = Array.isArray(streams?.watts?.data) ? streams.watts.data : [];
  const latlngSeries = Array.isArray(streams?.latlng?.data) ? streams.latlng.data : [];

  const totalSeconds = computeTotalSeconds(streams, activityData);
  if (!Number.isFinite(totalSeconds) || totalSeconds < 0 || totalSeconds > maxStreamSeconds) {
    throw new RangeError(
      `Activity stream duration (${totalSeconds}s) exceeds maximum allowed (${maxStreamSeconds}s)`
    );
  }
  const sampleCount = timeSeries.length;

  const heartRateBySecond = new Array(totalSeconds + 1);
  const paceBySecond = new Array(totalSeconds + 1);
  const speedBySecond = new Array(totalSeconds + 1);
  const powerBySecond = new Array(totalSeconds + 1);
  const elevationBySecond = new Array(totalSeconds + 1);
  const distanceBySecond = new Array(totalSeconds + 1);

  let lastDistanceKm = 0;
  let lastElevation = null;
  let lastHeartRate = null;
  let lastSpeedKmh = 0;
  let lastPaceSeconds = 0;
  let lastPower = 0;
  let minElevation = null;
  let maxElevation = null;
  let totalElevationLoss = 0;
  let bestPace = null;
  let maxPower = null;
  let powerSum = 0;
  let powerCount = 0;

  let hasHeartRate = false;
  let hasPace = false;
  let hasSpeed = false;
  let hasPower = false;
  let hasElevation = false;
  let hasDistance = false;

  let cursor = 0;
  for (let second = 0; second <= totalSeconds; second++) {
    // Consume all samples at or before the current second (last sample wins, matching Map.set)
    while (cursor < sampleCount) {
      const sampleSecond = Math.max(0, Math.round(timeSeries[cursor] || 0));
      if (sampleSecond > second) break;

      const d = distanceSeries[cursor];
      if (typeof d === 'number') {
        lastDistanceKm = d / 1000;
      }

      const elev = altitudeSeries[cursor];
      if (typeof elev === 'number') {
        if (lastElevation != null && elev < lastElevation - 2) {
          totalElevationLoss += lastElevation - elev;
        }
        lastElevation = elev;
        minElevation = minElevation == null ? elev : Math.min(minElevation, elev);
        maxElevation = maxElevation == null ? elev : Math.max(maxElevation, elev);
      }

      const hr = heartRateSeries[cursor];
      if (typeof hr === 'number') {
        lastHeartRate = hr;
      }

      const vel = speedSeries[cursor];
      if (typeof vel === 'number') {
        lastSpeedKmh = vel * 3.6;
        if (vel > 0) {
          lastPaceSeconds = 1000 / vel;
          bestPace = bestPace == null ? lastPaceSeconds : Math.min(bestPace, lastPaceSeconds);
        }
      }

      const watts = wattsSeries[cursor];
      if (typeof watts === 'number') {
        lastPower = watts;
        maxPower = maxPower == null ? watts : Math.max(maxPower, watts);
        powerSum += watts;
        powerCount += 1;
      }

      cursor++;
    }

    const elevOut = lastElevation ?? 0;
    const hrOut = lastHeartRate ?? 0;

    distanceBySecond[second] = lastDistanceKm;
    elevationBySecond[second] = elevOut;
    heartRateBySecond[second] = hrOut;
    speedBySecond[second] = lastSpeedKmh;
    paceBySecond[second] = lastPaceSeconds;
    powerBySecond[second] = lastPower;

    if (!hasDistance && lastDistanceKm > 0) hasDistance = true;
    if (!hasElevation && elevOut !== 0) hasElevation = true;
    if (!hasHeartRate && hrOut > 0) hasHeartRate = true;
    if (!hasSpeed && lastSpeedKmh > 0) hasSpeed = true;
    if (!hasPace && lastPaceSeconds > 0) hasPace = true;
    if (!hasPower && lastPower > 0) hasPower = true;
  }

  const routePoints = [];
  for (let i = 0; i < latlngSeries.length; i++) {
    const point = latlngSeries[i];
    if (Array.isArray(point) && point.length >= 2) {
      routePoints.push({
        latitude: point[0],
        longitude: point[1],
      });
    }
  }

  return {
    routePointsJson: JSON.stringify(routePoints),
    routePointsCount: routePoints.length,
    minElevation,
    maxElevation,
    totalElevationLoss,
    averagePower: powerCount > 0 ? powerSum / powerCount : null,
    maxPower,
    bestPace,
    heartRateBySecondJson: hasHeartRate ? JSON.stringify(heartRateBySecond) : null,
    paceBySecondJson: hasPace ? JSON.stringify(paceBySecond) : null,
    speedBySecondJson: hasSpeed ? JSON.stringify(speedBySecond) : null,
    powerBySecondJson: hasPower ? JSON.stringify(powerBySecond) : null,
    elevationBySecondJson: hasElevation ? JSON.stringify(elevationBySecond) : null,
    distanceBySecondJson: hasDistance ? JSON.stringify(distanceBySecond) : null,
  };
}

function runInWorker(
  streams,
  activityData,
  { timeoutMs = DEFAULT_WORKER_TIMEOUT_MS, resourceLimits = DEFAULT_WORKER_RESOURCE_LIMITS } = {}
) {
  return new Promise((resolve, reject) => {
    let settled = false;
    let worker;
    let timer = null;

    const cleanup = () => {
      if (timer) {
        clearTimeout(timer);
        timer = null;
      }
    };

    try {
      worker = new Worker(WORKER_SCRIPT_PATH, {
        workerData: { streams, activityData },
        resourceLimits,
      });
    } catch (err) {
      reject(err);
      return;
    }

    timer = setTimeout(() => {
      if (!settled) {
        settled = true;
        worker.terminate().catch(() => {});
        reject(new Error(`stravaStreamWorker timed out after ${timeoutMs}ms`));
      }
    }, timeoutMs);
    if (typeof timer.unref === 'function') {
      timer.unref();
    }

    worker.once('message', (result) => {
      if (!settled) {
        settled = true;
        cleanup();
        resolve(result);
      }
    });

    worker.once('error', (err) => {
      if (!settled) {
        settled = true;
        cleanup();
        reject(err);
      }
    });

    worker.once('exit', (code) => {
      if (!settled) {
        settled = true;
        cleanup();
        reject(new Error(`stravaStreamWorker exited with code ${code} before returning data`));
      }
    });
  });
}

/**
 * Expand and serialize Strava telemetry streams. Rejects streams exceeding
 * maxStreamSeconds and offloads dense activities (>= 600s) to a bounded
 * worker thread — failing closed without falling back to the main event loop.
 */
async function processActivityStreams(
  streams,
  activityData,
  {
    workerThresholdSeconds = DEFAULT_WORKER_THRESHOLD_SECONDS,
    maxStreamSeconds = MAX_STREAM_SECONDS,
    workerTimeoutMs = DEFAULT_WORKER_TIMEOUT_MS,
    workerResourceLimits = DEFAULT_WORKER_RESOURCE_LIMITS,
  } = {}
) {
  const totalSeconds = computeTotalSeconds(streams, activityData);
  if (!Number.isFinite(totalSeconds) || totalSeconds < 0 || totalSeconds > maxStreamSeconds) {
    throw new RangeError(
      `Activity stream duration (${totalSeconds}s) exceeds maximum allowed (${maxStreamSeconds}s)`
    );
  }
  if (totalSeconds >= workerThresholdSeconds) {
    return runInWorker(streams, activityData, {
      timeoutMs: workerTimeoutMs,
      resourceLimits: workerResourceLimits,
    });
  }
  return expandAndSerializeStreams(streams, activityData, { maxStreamSeconds });
}

module.exports = {
  DEFAULT_WORKER_THRESHOLD_SECONDS,
  MAX_STREAM_SECONDS,
  DEFAULT_WORKER_TIMEOUT_MS,
  DEFAULT_WORKER_RESOURCE_LIMITS,
  computeTotalSeconds,
  expandAndSerializeStreams,
  processActivityStreams,
};
