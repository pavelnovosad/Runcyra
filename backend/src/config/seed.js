/**
 * Runcyra Database Seeder
 * Populates staging/demo environments with rich athlete data.
 */
require('dotenv').config();
const { dbClient } = require('../core/database/DatabaseClient');

const seed = async () => {
  console.log('🌱 Starting database seeding...');

  try {
    // 1. Seed users
    const usersResult = await dbClient.query(
      'SeedUsers',
      `
      INSERT INTO users (email, estimated_vo2max, threshold_pace, max_heart_rate, current_phase, training_age_weeks, sleep_quality, previous_injuries)
      VALUES 
        ('demo@runcyra.com', 52.4, 4.15, 192, 'build', 48, 8.2, '[]'::jsonb),
        ('beginner@runcyra.com', 36.5, 6.30, 180, 'base', 4, 7.0, '[]'::jsonb)
      ON CONFLICT (email) DO UPDATE 
      SET estimated_vo2max = EXCLUDED.estimated_vo2max,
          threshold_pace = EXCLUDED.threshold_pace,
          max_heart_rate = EXCLUDED.max_heart_rate,
          current_phase = EXCLUDED.current_phase,
          training_age_weeks = EXCLUDED.training_age_weeks,
          sleep_quality = EXCLUDED.sleep_quality
      RETURNING id, email;
    `
    );

    console.log(`✓ Seeded ${usersResult.rows.length} users`);

    const demoUser = usersResult.rows.find((u) => u.email === 'demo@runcyra.com');
    const beginnerUser = usersResult.rows.find((u) => u.email === 'beginner@runcyra.com');

    if (!demoUser || !beginnerUser) {
      throw new Error('Failed to retrieve seeded users');
    }

    // 2. Seed strava connections
    await dbClient.query(
      'SeedStravaConnections',
      `
      INSERT INTO strava_connections (user_id, strava_athlete_id, access_token, refresh_token, token_expires_at, athlete_name, athlete_avatar)
      VALUES 
        ($1, 'strava-demo-athlete-123', 'fake_access_token_123', 'fake_refresh_token_123', NOW() + INTERVAL '6 hours', 'Demo Athlete', 'https://avatar.runcyra.com/demo.jpg'),
        ($2, 'strava-beginner-athlete-456', 'fake_access_token_456', 'fake_refresh_token_456', NOW() + INTERVAL '6 hours', 'Beginner Runner', 'https://avatar.runcyra.com/beginner.jpg')
      ON CONFLICT (strava_athlete_id) DO NOTHING;
    `,
      [demoUser.id, beginnerUser.id]
    );

    console.log('✓ Seeded Strava connections');

    // 3. Seed activities
    const activitiesData = [
      // Demo Athlete activities (high performance)
      {
        userId: demoUser.id,
        stravaId: 'demo-activity-1',
        name: 'Tempo Run in the Park',
        type: 'run',
        startDate: new Date(Date.now() - 1 * 24 * 60 * 60 * 1000).toISOString(), // 1 day ago
        distance: 10000.0, // 10km
        movingTime: 2500, // 41:40
        elapsedTime: 2550,
        elevationGain: 120.0,
        avgSpeed: 4.0, // 4.0 m/s = 4:10/km
        maxSpeed: 5.2,
        avgHr: 165.0,
        maxHr: 180.0,
        load: 95.0,
        routePoints:
          '[{"latitude": 50.0755, "longitude": 14.4378}, {"latitude": 50.0792, "longitude": 14.4410}]',
      },
      {
        userId: demoUser.id,
        stravaId: 'demo-activity-2',
        name: 'Sunday Long Run',
        type: 'run',
        startDate: new Date(Date.now() - 3 * 24 * 60 * 60 * 1000).toISOString(), // 3 days ago
        distance: 21097.0, // Half marathon
        movingTime: 5700, // 1h 35m
        elapsedTime: 5800,
        elevationGain: 350.0,
        avgSpeed: 3.7,
        maxSpeed: 4.8,
        avgHr: 152.0,
        maxHr: 170.0,
        load: 180.0,
        routePoints:
          '[{"latitude": 50.0755, "longitude": 14.4378}, {"latitude": 50.0801, "longitude": 14.4560}]',
      },
      // Beginner Athlete activities (base phase)
      {
        userId: beginnerUser.id,
        stravaId: 'beginner-activity-1',
        name: 'Easy Afternoon Jog',
        type: 'run',
        startDate: new Date(Date.now() - 2 * 24 * 60 * 60 * 1000).toISOString(), // 2 days ago
        distance: 5000.0, // 5km
        movingTime: 1950, // 32:30
        elapsedTime: 2000,
        elevationGain: 40.0,
        avgSpeed: 2.56, // 6:30/km
        maxSpeed: 3.2,
        avgHr: 145.0,
        maxHr: 160.0,
        load: 40.0,
        routePoints:
          '[{"latitude": 50.0755, "longitude": 14.4378}, {"latitude": 50.0720, "longitude": 14.4320}]',
      },
    ];

    for (const act of activitiesData) {
      await dbClient.query(
        'SeedActivity',
        `
        INSERT INTO activities (user_id, strava_activity_id, name, activity_type, start_date, timezone, distance, moving_time, elapsed_time, total_elevation_gain, average_speed, max_speed, average_heartrate, max_heartrate, training_load, route_points)
        VALUES ($1, $2, $3, $4, $5, 'Europe/Prague', $6, $7, $8, $9, $10, $11, $12, $13, $14, $15::jsonb)
        ON CONFLICT (strava_activity_id) DO UPDATE
        SET name = EXCLUDED.name,
            distance = EXCLUDED.distance,
            moving_time = EXCLUDED.moving_time,
            average_heartrate = EXCLUDED.average_heartrate,
            training_load = EXCLUDED.training_load;
      `,
        [
          act.userId,
          act.stravaId,
          act.name,
          act.type,
          act.startDate,
          act.distance,
          act.movingTime,
          act.elapsedTime,
          act.elevationGain,
          act.avgSpeed,
          act.maxSpeed,
          act.avgHr,
          act.maxHr,
          act.load,
          act.routePoints,
        ]
      );
    }

    console.log('✓ Seeded mock activities');

    // 4. Seed nutrition logs
    const todayStr = new Date().toISOString().split('T')[0];
    const yesterdayStr = new Date(Date.now() - 24 * 60 * 60 * 1000).toISOString().split('T')[0];

    const nutritionData = [
      {
        userId: demoUser.id,
        date: todayStr,
        mealType: 'breakfast',
        calories: 650,
        carbs: 90,
        protein: 30,
        fat: 15,
        hydration: 500,
      },
      {
        userId: demoUser.id,
        date: todayStr,
        mealType: 'lunch',
        calories: 850,
        carbs: 120,
        protein: 45,
        fat: 22,
        hydration: 600,
      },
      {
        userId: demoUser.id,
        date: todayStr,
        mealType: 'dinner',
        calories: 950,
        carbs: 140,
        protein: 50,
        fat: 25,
        hydration: 750,
      },

      {
        userId: beginnerUser.id,
        date: todayStr,
        mealType: 'breakfast',
        calories: 450,
        carbs: 55,
        protein: 22,
        fat: 12,
        hydration: 350,
      },
      {
        userId: beginnerUser.id,
        date: todayStr,
        mealType: 'lunch',
        calories: 650,
        carbs: 75,
        protein: 35,
        fat: 18,
        hydration: 450,
      },
      {
        userId: beginnerUser.id,
        date: todayStr,
        mealType: 'dinner',
        calories: 750,
        carbs: 85,
        protein: 40,
        fat: 20,
        hydration: 500,
      },
    ];

    for (const nut of nutritionData) {
      await dbClient.query(
        'SeedNutrition',
        `
        INSERT INTO nutrition_logs (user_id, date, meal_type, calories, carbs, protein, fat, fiber, sodium, hydration, meal_time)
        VALUES ($1, $2, $3, $4, $5, $6, $7, 5, 200, $8, NOW())
        ON CONFLICT (user_id, date, meal_type) DO UPDATE
        SET calories = EXCLUDED.calories,
            carbs = EXCLUDED.carbs,
            protein = EXCLUDED.protein,
            fat = EXCLUDED.fat,
            hydration = EXCLUDED.hydration;
      `,
        [
          nut.userId,
          nut.date,
          nut.mealType,
          nut.calories,
          nut.carbs,
          nut.protein,
          nut.fat,
          nut.hydration,
        ]
      );
    }

    console.log('✓ Seeded mock nutrition logs');

    // 5. Seed user metrics
    await dbClient.query(
      'SeedUserMetricsDemo',
      `
      INSERT INTO user_metrics (user_id, fatigue_score, form_score, vo2max, threshold_pace, discipline, weekly_distance, acute_load_ratio)
      VALUES ($1, 45.2, 75.8, 52.4, 4.15, 'running', 65.2, 1.15)
      ON CONFLICT (user_id) DO UPDATE
      SET fatigue_score = EXCLUDED.fatigue_score,
          form_score = EXCLUDED.form_score,
          vo2max = EXCLUDED.vo2max,
          weekly_distance = EXCLUDED.weekly_distance,
          acute_load_ratio = EXCLUDED.acute_load_ratio;
    `,
      [demoUser.id]
    );

    await dbClient.query(
      'SeedUserMetricsBeginner',
      `
      INSERT INTO user_metrics (user_id, fatigue_score, form_score, vo2max, threshold_pace, discipline, weekly_distance, acute_load_ratio)
      VALUES ($1, 15.0, 45.0, 36.5, 6.30, 'running', 15.0, 1.02)
      ON CONFLICT (user_id) DO UPDATE
      SET fatigue_score = EXCLUDED.fatigue_score,
          form_score = EXCLUDED.form_score,
          vo2max = EXCLUDED.vo2max,
          weekly_distance = EXCLUDED.weekly_distance,
          acute_load_ratio = EXCLUDED.acute_load_ratio;
    `,
      [beginnerUser.id]
    );

    console.log('✓ Seeded user metrics');

    // 6. Seed leaderboards
    await dbClient.query(
      'SeedLeaderboardDemo',
      `
      INSERT INTO leaderboard (user_id, discipline, rank, weekly_distance)
      VALUES ($1, 'running', 4, 65.2)
      ON CONFLICT (user_id, discipline) DO UPDATE
      SET rank = EXCLUDED.rank,
          weekly_distance = EXCLUDED.weekly_distance;
    `,
      [demoUser.id]
    );

    await dbClient.query(
      'SeedLeaderboardBeginner',
      `
      INSERT INTO leaderboard (user_id, discipline, rank, weekly_distance)
      VALUES ($1, 'running', 22, 15.0)
      ON CONFLICT (user_id, discipline) DO UPDATE
      SET rank = EXCLUDED.rank,
          weekly_distance = EXCLUDED.weekly_distance;
    `,
      [beginnerUser.id]
    );

    console.log('✓ Seeded leaderboard positions');

    // 7. Seed AI Coach chat sessions & messages
    await dbClient.query(
      'DeleteChatSessions',
      `
      DELETE FROM chat_sessions WHERE user_id = $1
    `,
      [demoUser.id]
    );

    const chatSessionResult = await dbClient.query(
      'SeedChatSession',
      `
      INSERT INTO chat_sessions (user_id, title)
      VALUES ($1, 'Běžecká příprava a zóna 2')
      RETURNING id;
    `,
      [demoUser.id]
    );

    if (chatSessionResult.rows[0]) {
      const chatSessionId = chatSessionResult.rows[0].id;

      await dbClient.query(
        'SeedChatMessages',
        `
        INSERT INTO chat_messages (session_id, sender, message, created_at)
        VALUES 
          ($1, 'user', 'Ahoj, jak mám správně nastavit tempo pro běhy v zóně 2?', NOW() - INTERVAL '10 minutes'),
          ($1, 'coach', 'Ahoj! Pro zónu 2 se drž konverzačního tempa, tedy v rozmezí 5:15 - 5:45 min/km. Měl bys být schopen mluvit v celých větách bez lapání po dechu.', NOW() - INTERVAL '9 minutes'),
          ($1, 'user', 'Díky! A co když mi tep vyletí výš?', NOW() - INTERVAL '5 minutes'),
          ($1, 'coach', 'Pokud tep vyletí, zpomal, klidně přejdi do rychlé chůze. Cílem je udržet aerobní adaptaci, ne se zničit.', NOW() - INTERVAL '4 minutes')
      `,
        [chatSessionId]
      );
      console.log('✓ Seeded chat sessions and messages');
    }

    console.log('🌱 Seeding completed successfully!');
  } catch (error) {
    console.error('❌ Seeding failed:', error.message);
  } finally {
    await dbClient.end();
  }
};

if (require.main === module) {
  seed().catch((err) => {
    console.error(err);
    process.exit(1);
  });
}

module.exports = seed;
