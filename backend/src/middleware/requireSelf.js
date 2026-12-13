const { authenticate } = require('./auth');

/**
 * Guard for routes addressed by `:userId`.
 *
 * These routes took the user id straight from the URL and never checked it
 * against the caller, so `GET /activities/:userId`, `GET /stats/:userId` and
 * `GET /nutrition/history/:userId` returned any athlete's training and nutrition
 * history to an unauthenticated request. The ids needed to walk that are handed
 * out by `GET /gamification/leaderboard`, which is itself unauthenticated and
 * returns up to 200 `userId` values — so the chain was closed:
 *
 *     GET /api/gamification/leaderboard   ->  200 user ids
 *     GET /activities/<id>                ->  that athlete's sessions
 *     GET /stats/<id>                     ->  their aggregates
 *     GET /nutrition/history/<id>         ->  what they ate
 *
 * This is the same shape as the hole found in the sibling Python Lambda
 * (`GET /backup?user_id=`). The fix is the same: prove identity, then prove the
 * record belongs to that identity.
 */

/**
 * Require a valid token AND that the token's subject matches the `:userId`
 * segment of the route.
 *
 * The id comparison is done as strings: the token carries whatever the issuer
 * put in it, and the path segment is always a string, so comparing loosely would
 * let `1` match `'1 '` or `'01'` depending on the store.
 */
function requireSelf(paramName = 'userId') {
  return [
    authenticate,
    (req, res, next) => {
      const target = req.params[paramName];
      const caller = req.userId;

      if (target === undefined || target === null || target === '') {
        return res.status(400).json({ error: 'Missing user id' });
      }

      if (caller === undefined || caller === null) {
        // authenticate() should have rejected already; this is belt and braces
        // so a future change to that middleware cannot silently open the route.
        return res.status(401).json({ error: 'No token provided' });
      }

      if (String(target) !== String(caller)) {
        // 403, not 404: the caller is authenticated, they simply may not read
        // this record. Returning 404 here would also be defensible, but a
        // distinct code makes a genuine client bug easier to diagnose.
        return res.status(403).json({ error: 'Forbidden' });
      }

      return next();
    },
  ];
}

/**
 * Ownership check for a record already loaded by the handler.
 *
 * Routes addressed by a record id (`/activity/:activityId`) cannot be checked
 * before the lookup, so the controller calls this once it has the row.
 * Returns true when the caller may see it; the caller is responsible for
 * responding when it returns false.
 */
function ownsRecord(req, record, ownerField = 'user_id') {
  if (!record) return false;
  const owner = record[ownerField] ?? record.userId ?? record.userID;
  if (owner === undefined || owner === null) return false;
  return String(owner) === String(req.userId);
}

module.exports = { requireSelf, ownsRecord };
