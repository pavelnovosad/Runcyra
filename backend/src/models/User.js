const db = require('../config/database');

class User {
  static async findById(id) {
    const result = await db.query(
      'SELECT id, email, external_auth_id, subscription_tier, created_at, updated_at FROM users WHERE id = $1 LIMIT 1',
      [id]
    );
    return result.rows[0] || null;
  }

  static async findByEmail(email) {
    const result = await db.query(
      'SELECT id, email, external_auth_id, subscription_tier, created_at, updated_at FROM users WHERE email = $1 LIMIT 1',
      [email]
    );
    return result.rows[0] || null;
  }

  static async create({ id, email }) {
    const hasExplicitId = Boolean(id);
    const result = await db.query(
      hasExplicitId
        ? 'INSERT INTO users (id, email) VALUES ($1, $2) RETURNING id, email, external_auth_id, subscription_tier, created_at, updated_at'
        : 'INSERT INTO users (email) VALUES ($1) RETURNING id, email, external_auth_id, subscription_tier, created_at, updated_at',
      hasExplicitId ? [id, email] : [email]
    );
    return result.rows[0];
  }

  static async findOrCreate({ id, email }) {
    let user = null;

    if (id) {
      user = await this.findById(id);
    }

    if (!user && email) {
      user = await this.findByEmail(email);
    }

    if (!user) {
      user = await this.create({ id, email });
    }

    // An existing row is never re-addressed here. This used to overwrite the
    // found user's email with whatever the caller supplied, so a request naming
    // someone else's id could move their account to an attacker's address.
    // Changing an email is a deliberate, authenticated operation — not a side
    // effect of a lookup.
    return user;
  }

  /**
   * Resolves or creates a PostgreSQL user anchored to an external OIDC identity
   * (e.g. `apple:<sub>` or `google:<sub>`), supporting email-less Apple Sign-In
   * while returning a canonical UUID for RevenueCat `app_user_id` alignment.
   */
  static async findOrCreateByExternalAuth({ externalAuthId, email = null, emailVerified = false }) {
    const extRes = await db.query(
      'SELECT id, email, external_auth_id, subscription_tier, created_at, updated_at FROM users WHERE external_auth_id = $1 LIMIT 1',
      [externalAuthId]
    );
    if (extRes.rows[0]) {
      return extRes.rows[0];
    }

    const verifiedEmail =
      emailVerified && typeof email === 'string' && email.trim() ? email.trim() : null;
    if (verifiedEmail) {
      const emailRes = await db.query(
        'SELECT id, email, external_auth_id, subscription_tier, created_at, updated_at FROM users WHERE LOWER(email) = LOWER($1) LIMIT 1',
        [verifiedEmail]
      );
      const existing = emailRes.rows[0];
      if (existing) {
        if (!existing.external_auth_id) {
          const bound = await db.query(
            'UPDATE users SET external_auth_id = $2, updated_at = NOW() WHERE id = $1 AND external_auth_id IS NULL RETURNING id, email, external_auth_id, subscription_tier, created_at, updated_at',
            [existing.id, externalAuthId]
          );
          if (bound.rows[0]) {
            return bound.rows[0];
          }
        }
        // Existing email belongs to another external_auth_id; isolate rather than hijacking.
        const isolated = await db.query(
          'INSERT INTO users (email, external_auth_id) VALUES ($1, $2) RETURNING id, email, external_auth_id, subscription_tier, created_at, updated_at',
          [null, externalAuthId]
        );
        return isolated.rows[0];
      }
    }

    const inserted = await db.query(
      'INSERT INTO users (email, external_auth_id) VALUES ($1, $2) RETURNING id, email, external_auth_id, subscription_tier, created_at, updated_at',
      [verifiedEmail, externalAuthId]
    );
    return inserted.rows[0];
  }

  static async update(id, { email }) {
    const result = await db.query(
      'UPDATE users SET email = COALESCE($2, email), updated_at = NOW() WHERE id = $1 RETURNING id, email, external_auth_id, subscription_tier, created_at, updated_at',
      [id, email]
    );
    return result.rows[0];
  }

  static async delete(id) {
    await db.query('DELETE FROM users WHERE id = $1', [id]);
  }
}

module.exports = User;
