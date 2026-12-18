const FINGERPRINT_REGEX = /^[0-9A-F]{2}(:[0-9A-F]{2}){31}$/;
const SAMPLE_FINGERPRINT_DENYLIST = new Set([
  '14:6D:E9:83:C5:73:06:50:D8:EE:B9:95:2F:34:FC:64:16:A0:83:42:E6:1D:BE:A8:8A:04:96:B2:3F:CF:44:E5',
]);

function parseFingerprints(rawValue) {
  const tokens = String(rawValue || '')
    .split(',')
    .map((entry) => entry.trim().toUpperCase())
    .filter(Boolean);
  if (tokens.length === 0) {
    return null;
  }
  for (const fp of tokens) {
    if (!FINGERPRINT_REGEX.test(fp) || SAMPLE_FINGERPRINT_DENYLIST.has(fp)) {
      return null;
    }
  }
  return tokens;
}

function buildAssetLinksPayload(rawValue) {
  const fingerprints = parseFingerprints(rawValue);
  if (!fingerprints) {
    return null;
  }
  return [
    {
      relation: ['delegate_permission/common.handle_all_urls'],
      target: {
        namespace: 'android_app',
        package_name: 'com.athletics.athletics_app',
        sha256_cert_fingerprints: fingerprints,
      },
    },
  ];
}

function handler(_req, res) {
  const raw =
    process.env.ANDROID_APP_LINKS_SHA256_FINGERPRINTS ||
    process.env.ANDROID_APP_LINKS_SHA256_FINGERPRINT ||
    '';
  const payload = buildAssetLinksPayload(raw);
  if (!payload) {
    res.statusCode = 503;
    res.setHeader('Content-Type', 'application/json');
    res.setHeader('Cache-Control', 'no-store');
    res.end(
      JSON.stringify({
        error: 'Android App Links SHA-256 certificate fingerprints are not configured or invalid',
      })
    );
    return;
  }
  res.statusCode = 200;
  res.setHeader('Content-Type', 'application/json');
  res.setHeader('Cache-Control', 'public, max-age=300');
  res.end(JSON.stringify(payload, null, 2));
}

handler.buildAssetLinksPayload = buildAssetLinksPayload;
handler.SAMPLE_FINGERPRINT_DENYLIST = SAMPLE_FINGERPRINT_DENYLIST;

module.exports = handler;
