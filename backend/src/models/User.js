const db = require('../config/database');

class User {
  static async findById(id) {
    const result = await db.query('SELECT * FROM users WHERE id = $1', [id]);
    return result.rows[0] || null;
  }

  static async findByEmail(email) {
    const result = await db.query('SELECT * FROM users WHERE email = $1', [email]);
    return result.rows[0] || null;
  }

  static async create({ id, email }) {
    const hasExplicitId = Boolean(id);
    const result = await db.query(
      hasExplicitId
        ? 'INSERT INTO users (id, email) VALUES ($1, $2) RETURNING *'
        : 'INSERT INTO users (email) VALUES ($1) RETURNING *',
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

  static async update(id, { email }) {
    const result = await db.query(
      'UPDATE users SET email = COALESCE($2, email), updated_at = NOW() WHERE id = $1 RETURNING *',
      [id, email]
    );
    return result.rows[0];
  }

  static async delete(id) {
    await db.query('DELETE FROM users WHERE id = $1', [id]);
  }
}

module.exports = User;
