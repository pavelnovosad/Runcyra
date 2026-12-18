const express = require('express');
const router = express.Router();
const { authenticate } = require('../middleware/auth');
const rateLimiter = require('../middleware/rateLimiter');

const crashReportLimiter = rateLimiter({
  scope: 'crash-reports',
  max: 30,
  windowMs: 15 * 60 * 1000,
});

function scrubSecrets(text) {
  return String(text || '')
    .replace(/Bearer\s+[^\s]+/gi, 'Bearer [REDACTED]')
    .replace(/eyJ[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+/g, '[REDACTED_JWT]');
}

router.post('/', authenticate, crashReportLimiter, (req, res) => {
  const body = req.body && typeof req.body === 'object' ? req.body : {};
  const rawError = typeof body.error === 'string' ? body.error.trim() : '';
  if (!rawError || rawError.length > 4000) {
    return res.status(400).json({ error: 'Valid crash error summary (1-4000 chars) is required' });
  }

  const sanitizedSummary = scrubSecrets(rawError).slice(0, 500);
  const reason = typeof body.reason === 'string' ? scrubSecrets(body.reason).slice(0, 200) : null;
  const severity = typeof body.severity === 'string' ? body.severity.slice(0, 32) : 'error';

  console.info(
    JSON.stringify({
      event: 'client_crash_report',
      userId: req.userId,
      severity,
      reason,
      summary: sanitizedSummary,
    })
  );

  return res.status(202).json({ accepted: true });
});

module.exports = router;
