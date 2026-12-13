require('dotenv').config();
const { pool } = require('./src/config/database');
const axios = require('axios');

async function setupUser() {
  console.log('Setting up user...');

  try {
    // Create user
    const userResult = await pool.query(`
      INSERT INTO users (email) VALUES ('pavel_strava')
      ON CONFLICT (email) DO UPDATE SET email = 'pavel_strava'
      RETURNING id
    `);
    const userId = userResult.rows[0].id;
    console.log('User ID:', userId);

    // Create Strava connection
    await pool.query(`
      INSERT INTO strava_connections (user_id, strava_athlete_id, access_token, refresh_token, token_expires_at, athlete_name, athlete_avatar)
      VALUES ($1, '35287866', 'REDACTED_STRAVA_ACCESS_TOKEN', 'REDACTED_STRAVA_REFRESH_TOKEN', NOW() + INTERVAL '6 hours', 'Pavel Novosad', 'https://dgalywyr863hv.cloudfront.net/pictures/athletes/35287866/10422964/2/medium.jpg')
      ON CONFLICT (strava_athlete_id) DO UPDATE SET
        user_id = $1,
        access_token = 'REDACTED_STRAVA_ACCESS_TOKEN',
        refresh_token = 'REDACTED_STRAVA_REFRESH_TOKEN'
    `, [userId]);
    console.log('Strava connection created!');

    // Fetch activities from Strava
    try {
      const res = await axios.get('https://www.strava.com/api/v3/athlete/activities', {
        headers: { Authorization: 'Bearer REDACTED_STRAVA_ACCESS_TOKEN' },
        params: { per_page: 10 }
      });

      console.log('\nRecent activities:', res.data.length);
      res.data.slice(0, 5).forEach(a => {
        console.log('-', a.name, '|', (a.distance/1000).toFixed(2), 'km');
      });
    } catch (e) {
      console.log('\n⚠️ Could not fetch activities (token may be expired)');
      console.log('This will be fixed when user does OAuth flow in app');
    }

    await pool.end();
    console.log('\n✅ Setup complete!');
    console.log('\nYour user ID is:', userId);
    console.log('Use this ID to test the API.');
  } catch (e) {
    console.error('Error:', e.message);
    process.exit(1);
  }
}

setupUser();
