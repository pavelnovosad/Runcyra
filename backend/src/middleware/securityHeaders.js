/**
 * Security HTTP response headers middleware.
 *
 * Sets the standard hardening headers that all API responses should carry.
 * This is intentionally lightweight (no external dependency) so it works
 * in all deployment environments without npm packages.
 */
const securityHeaders = (req, res, next) => {
  // Prevent MIME-type sniffing
  res.setHeader('X-Content-Type-Options', 'nosniff');

  // Disallow the response from being framed (clickjacking protection)
  res.setHeader('X-Frame-Options', 'DENY');

  // Disable legacy XSS filter (modern browsers ignore it; old ones can misfire)
  res.setHeader('X-XSS-Protection', '0');

  // Only send the origin as Referer, not the full URL
  res.setHeader('Referrer-Policy', 'strict-origin-when-cross-origin');

  // Prevent Internet Explorer from executing downloads in site context
  res.setHeader('X-Download-Options', 'noopen');

  // Restrict Flash / PDF cross-domain policy documents
  res.setHeader('X-Permitted-Cross-Domain-Policies', 'none');

  // Process isolation hint for modern browsers
  res.setHeader('Origin-Agent-Cluster', '?1');

  // Restrict powerful browser features
  res.setHeader(
    'Permissions-Policy',
    'accelerometer=(), autoplay=(), camera=(), display-capture=(), encrypted-media=(), fullscreen=(), geolocation=(), gyroscope=(), interest-cohort=(), magnetometer=(), microphone=(), midi=(), payment=(), usb=()',
  );

  // HSTS — tell browsers to always use HTTPS (1 year, include subdomains, preload)
  res.setHeader(
    'Strict-Transport-Security',
    'max-age=31536000; includeSubDomains; preload',
  );

  // Content Security Policy for the API (no HTML served, strict lockdown)
  res.setHeader(
    'Content-Security-Policy',
    "default-src 'none'; frame-ancestors 'none'; base-uri 'none'; form-action 'none'; sandbox",
  );

  // Cross-Origin Isolation & Embedding protection
  res.setHeader('Cross-Origin-Embedder-Policy', 'require-corp');
  res.setHeader('Cross-Origin-Opener-Policy', 'same-origin');
  res.setHeader('Cross-Origin-Resource-Policy', 'same-site');

  // Remove server fingerprint
  if (typeof res.removeHeader === 'function') {
    res.removeHeader('X-Powered-By');
  }

  next();
};

module.exports = securityHeaders;
