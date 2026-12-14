/**
 * Input & Physiological Metrics Validation Middleware
 */

const validatePhysiologicalMetrics = (req, res, next) => {
  const {
    vo2max,
    maxHeartRate,
    averageHeartrate,
    maxHeartrate,
    distance,
    fatigue,
    formScore,
    lactateThresholdPace,
  } = { ...req.body, ...req.query };

  const errors = {};

  if (vo2max !== undefined && vo2max !== null) {
    const val = Number(vo2max);
    if (isNaN(val) || !isFinite(val) || val < 25 || val > 95) {
      errors.vo2max = 'VO2max must be a numeric value between 25 and 95 ml/kg/min';
    }
  }

  if (maxHeartRate !== undefined && maxHeartRate !== null) {
    const val = Number(maxHeartRate);
    if (
      isNaN(val) ||
      !isFinite(val) ||
      !Number.isInteger(val) ||
      val < 30 ||
      val > 240 ||
      val === 50
    ) {
      errors.maxHeartRate =
        val === 50
          ? 'Max Heart Rate cannot be 50 bpm (division by zero risk)'
          : 'Max Heart Rate must be an integer between 30 and 240 bpm';
    }
  }

  if (averageHeartrate !== undefined && averageHeartrate !== null) {
    const val = Number(averageHeartrate);
    if (isNaN(val) || !isFinite(val) || !Number.isInteger(val) || val < 30 || val > 240) {
      errors.averageHeartrate = 'Average Heart Rate must be an integer between 30 and 240 bpm';
    }
  }

  if (maxHeartrate !== undefined && maxHeartrate !== null) {
    const val = Number(maxHeartrate);
    if (
      isNaN(val) ||
      !isFinite(val) ||
      !Number.isInteger(val) ||
      val < 30 ||
      val > 240 ||
      val === 50
    ) {
      errors.maxHeartrate =
        val === 50
          ? 'Max Heart Rate cannot be 50 bpm (division by zero risk)'
          : 'Max Heart Rate must be an integer between 30 and 240 bpm';
    }
  }

  if (distance !== undefined && distance !== null) {
    const val = Number(distance);
    if (isNaN(val) || !isFinite(val) || val < 0 || val > 500000) {
      errors.distance = 'Distance must be a non-negative finite numeric value';
    }
  }

  if (fatigue !== undefined && fatigue !== null) {
    const val = Number(fatigue);
    if (isNaN(val) || !isFinite(val) || val < 0 || val > 100) {
      errors.fatigue = 'Fatigue score must be a number between 0 and 100';
    }
  }

  if (formScore !== undefined && formScore !== null) {
    const val = Number(formScore);
    if (isNaN(val) || !isFinite(val) || val < 0 || val > 100) {
      errors.formScore = 'Form score must be a number between 0 and 100';
    }
  }

  if (lactateThresholdPace !== undefined && lactateThresholdPace !== null) {
    let isValid = false;
    if (
      typeof lactateThresholdPace === 'number' &&
      !isNaN(lactateThresholdPace) &&
      isFinite(lactateThresholdPace) &&
      lactateThresholdPace >= 2.0 &&
      lactateThresholdPace <= 15.0
    ) {
      isValid = true;
    } else if (typeof lactateThresholdPace === 'string') {
      const match = lactateThresholdPace.match(/^(\d{1,2}):(\d{2})$/);
      if (match) {
        const mins = parseInt(match[1], 10);
        const secs = parseInt(match[2], 10);
        const totalSecs = mins * 60 + secs;
        if (secs < 60 && totalSecs >= 120 && totalSecs <= 900) {
          isValid = true;
        }
      }
    }
    if (!isValid) {
      errors.lactateThresholdPace =
        'Lactate threshold pace must be a valid pace between 2:00 and 15:00 min/km';
    }
  }

  if (Object.keys(errors).length > 0) {
    return res.status(422).json({
      error: 'Physiological safety bounds validation failed',
      code: 'VALIDATION_ERROR',
      details: errors,
      degraded: false,
    });
  }

  next();
};

/**
 * Validates biological profile constraints.
 */
const validateProfileMetrics = (req, res, next) => {
  const { weight, height, birthYear, gender } = { ...req.body, ...req.query };
  const errors = {};

  if (weight !== undefined && weight !== null) {
    const val = Number(weight);
    if (isNaN(val) || !isFinite(val) || val < 30 || val > 250) {
      errors.weight = 'Weight must be a numeric value between 30 and 250 kg';
    }
  }

  if (height !== undefined && height !== null) {
    const val = Number(height);
    if (isNaN(val) || !isFinite(val) || val < 100 || val > 250) {
      errors.height = 'Height must be a numeric value between 100 and 250 cm';
    }
  }

  if (birthYear !== undefined && birthYear !== null) {
    const val = Number(birthYear);
    const currentYear = new Date().getFullYear();
    if (isNaN(val) || !isFinite(val) || !Number.isInteger(val) || val < 1920 || val > currentYear) {
      errors.birthYear = `Birth Year must be an integer between 1920 and ${currentYear}`;
    }
  }

  if (gender !== undefined && gender !== null) {
    const allowed = ['female', 'male', 'nonBinary', 'undisclosed'];
    if (!allowed.includes(gender)) {
      errors.gender = 'Gender must be strictly female, male, nonBinary, or undisclosed';
    }
  }

  if (Object.keys(errors).length > 0) {
    return res.status(422).json({
      error: 'Profile input constraints validation failed',
      code: 'VALIDATION_ERROR',
      details: errors,
    });
  }

  next();
};

/**
 * Strips <script>...</script> tags, generic HTML tags, and null bytes from standard strings
 * using an O(n) linear-time scanner to prevent regex backtracking (ReDoS).
 */
const sanitizeString = (str) => {
  if (typeof str !== 'string') return str;
  const noNulls = str.replace(/\x00/g, '');
  const len = noNulls.length;
  const parts = [];
  let copyStart = 0;
  let i = 0;

  while (i < len) {
    const lt = noNulls.indexOf('<', i);
    if (lt === -1) break;

    if (
      lt + 7 <= len &&
      noNulls.slice(lt, lt + 7).toLowerCase() === '<script' &&
      (lt + 7 === len || /[\s>\/]/.test(noNulls[lt + 7]))
    ) {
      parts.push(noNulls.slice(copyStart, lt));
      const openEnd = noNulls.indexOf('>', lt + 7);
      if (openEnd === -1) {
        copyStart = len;
        break;
      }
      let searchIdx = openEnd + 1;
      let closedAt = -1;
      while (searchIdx < len) {
        const closeStart = noNulls.indexOf('</', searchIdx);
        if (closeStart === -1) break;
        if (
          closeStart + 8 <= len &&
          noNulls.slice(closeStart + 2, closeStart + 8).toLowerCase() === 'script'
        ) {
          const closeGt = noNulls.indexOf('>', closeStart + 8);
          if (closeGt !== -1) {
            closedAt = closeGt + 1;
            break;
          }
          closedAt = len;
          break;
        }
        searchIdx = closeStart + 2;
      }
      i = closedAt === -1 ? len : closedAt;
      copyStart = i;
      continue;
    }

    const gt = noNulls.indexOf('>', lt + 1);
    if (gt === -1) {
      // No closing '>' remains anywhere after lt; further '<' scanning is O(n^2) and futile.
      break;
    }

    parts.push(noNulls.slice(copyStart, lt));
    i = gt + 1;
    copyStart = i;
  }

  if (copyStart < len) {
    parts.push(noNulls.slice(copyStart));
  }
  return parts.join('').trim();
};

/**
 * Recursively walks and sanitizes payload fields with bounded recursion depth
 * to eliminate call stack exhaustion (RangeError).
 */
const sanitizePayload = (obj, depth = 0) => {
  if (!obj || typeof obj !== 'object' || depth > 10) return obj;
  for (const key in obj) {
    // Protect against prototype pollution keys
    if (key === '__proto__' || key === 'constructor' || key === 'prototype') {
      continue;
    }
    if (Object.prototype.hasOwnProperty.call(obj, key)) {
      if (typeof obj[key] === 'string') {
        obj[key] = sanitizeString(obj[key]);
      } else if (typeof obj[key] === 'object' && obj[key] !== null) {
        sanitizePayload(obj[key], depth + 1);
      }
    }
  }
  return obj;
};

/**
 * Global input sanitization interceptor to completely prevent persistent/reflected XSS
 * and safely handle malformed or recursive inputs.
 */
const sanitizeInputMiddleware = (req, res, next) => {
  try {
    if (req.body) sanitizePayload(req.body);
    if (req.query) sanitizePayload(req.query);
    if (req.params) sanitizePayload(req.params);
    next();
  } catch (err) {
    if (err instanceof RangeError) {
      return res.status(400).json({
        error: 'Payload complexity exceeds permitted limits',
        code: 'BAD_REQUEST',
      });
    }
    next(err);
  }
};

module.exports = {
  validatePhysiologicalMetrics,
  validateProfileMetrics,
  sanitizePayload,
  sanitizeString,
  sanitizeInputMiddleware,
};
