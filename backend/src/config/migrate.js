require('dotenv').config();
const { Pool } = require('pg');
const { encryptToken } = require('../utils/tokenCrypto');
const { isProductionLikeEnv } = require('../utils/runtimeEnv');

const useSsl =
  isProductionLikeEnv() ||
  (process.env.DATABASE_URL || '').includes('amazonaws.com') ||
  process.env.DB_SSL === 'true';

const pool = new Pool({
  connectionString: process.env.DATABASE_URL,
  ssl: useSsl ? { rejectUnauthorized: process.env.PG_SSL_REJECT_UNAUTHORIZED !== 'false' } : false,
});

const MIGRATION_LOCK_KEY = 842719301;

/**
 * Versioned forward/backward database migrations.
 * @type {Array<{ version: string, description: string, up: (client: any) => Promise<void>, down: (client: any) => Promise<void> }>}
 */
const MIGRATIONS = [
  {
    version: '2026-12-15_baseline',
    description:
      'Baseline schema: core tables, Strava OAuth encryption backfill, social feed & live beacons',
    up: async (client) => {
      // Create users table
      await client.query(`
        CREATE TABLE IF NOT EXISTS users (
          id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
          email VARCHAR(255) UNIQUE,
          created_at TIMESTAMP DEFAULT NOW(),
          updated_at TIMESTAMP DEFAULT NOW()
        );
      `);
      console.log('Created users table');

      // Add user profile fields (for AI engine)
      await client.query(`
        ALTER TABLE users ADD COLUMN IF NOT EXISTS estimated_vo2max DECIMAL(5,2);
      `);
      await client.query(`
        ALTER TABLE users ADD COLUMN IF NOT EXISTS subscription_tier VARCHAR(32) DEFAULT 'free';
      `);
      await client.query(`
        ALTER TABLE users ADD COLUMN IF NOT EXISTS external_auth_id VARCHAR(255) UNIQUE;
      `);
      await client.query(`
        ALTER TABLE users ADD COLUMN IF NOT EXISTS last_revenuecat_event_id VARCHAR(128);
      `);
      await client.query(`
        ALTER TABLE users ADD COLUMN IF NOT EXISTS last_revenuecat_event_ts BIGINT DEFAULT 0;
      `);
      await client.query(`
        ALTER TABLE users ADD COLUMN IF NOT EXISTS threshold_pace DECIMAL(6,2);
      `);
      await client.query(`
        ALTER TABLE users ADD COLUMN IF NOT EXISTS max_heart_rate INTEGER;
      `);
      await client.query(`
        ALTER TABLE users ADD COLUMN IF NOT EXISTS current_phase VARCHAR(50);
      `);
      await client.query(`
        ALTER TABLE users ADD COLUMN IF NOT EXISTS training_age_weeks INTEGER;
      `);
      await client.query(`
        ALTER TABLE users ADD COLUMN IF NOT EXISTS sleep_quality DECIMAL(3,1);
      `);
      await client.query(`
        ALTER TABLE users ADD COLUMN IF NOT EXISTS previous_injuries JSONB;
      `);
      await client.query(`
        ALTER TABLE users ADD COLUMN IF NOT EXISTS training_load DECIMAL(10,2);
      `);
      console.log('Added user profile fields');

      // Create strava_connections table
      await client.query(`
        CREATE TABLE IF NOT EXISTS strava_connections (
          id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
          user_id UUID REFERENCES users(id) ON DELETE CASCADE,
          strava_athlete_id VARCHAR(50) UNIQUE NOT NULL,
          access_token TEXT NOT NULL,
          refresh_token TEXT NOT NULL,
          token_expires_at TIMESTAMP NOT NULL,
          athlete_name VARCHAR(255),
          athlete_avatar VARCHAR(500),
          created_at TIMESTAMP DEFAULT NOW(),
          updated_at TIMESTAMP DEFAULT NOW()
        );
      `);
      console.log('Created strava_connections table');

      // Create index on user_id for faster lookups
      await client.query(`
        CREATE INDEX IF NOT EXISTS idx_strava_connections_user_id
        ON strava_connections(user_id);
      `);

      // Backfill any legacy plaintext Strava OAuth tokens to AES-256-GCM enc:v1: envelopes
      const legacyTokensRes = await client.query(
        `SELECT id, access_token, refresh_token
         FROM strava_connections
         WHERE access_token NOT LIKE 'enc:v1:%' OR refresh_token NOT LIKE 'enc:v1:%'`
      );
      for (const row of legacyTokensRes.rows) {
        await client.query(
          `UPDATE strava_connections
           SET access_token = $2, refresh_token = $3, updated_at = NOW()
           WHERE id = $1`,
          [row.id, encryptToken(row.access_token), encryptToken(row.refresh_token)]
        );
      }
      if (legacyTokensRes.rows.length > 0) {
        console.log(`Encrypted ${legacyTokensRes.rows.length} legacy Strava OAuth token row(s).`);
      }

      // Create activities table
      await client.query(`
        CREATE TABLE IF NOT EXISTS activities (
          id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
          user_id UUID REFERENCES users(id) ON DELETE CASCADE,
          strava_activity_id VARCHAR(50) UNIQUE NOT NULL,
          name VARCHAR(255),
          activity_type VARCHAR(50),
          start_date TIMESTAMP,
          timezone VARCHAR(100),
          distance DECIMAL(12,2),
          moving_time INTEGER,
          elapsed_time INTEGER,
          total_elevation_gain DECIMAL(10,2),
          average_speed DECIMAL(8,4),
          max_speed DECIMAL(8,4),
          average_heartrate DECIMAL(5,1),
          max_heartrate DECIMAL(5,1),
          training_load DECIMAL(10,2),
          route_points JSONB,
          start_latlng JSONB,
          end_latlng JSONB,
          created_at TIMESTAMP DEFAULT NOW(),
          updated_at TIMESTAMP DEFAULT NOW()
        );
      `);
      console.log('Created activities table');

      await client.query(`
        ALTER TABLE activities ADD COLUMN IF NOT EXISTS min_elevation DECIMAL(10,2);
      `);
      await client.query(`
        ALTER TABLE activities ADD COLUMN IF NOT EXISTS max_elevation DECIMAL(10,2);
      `);
      await client.query(`
        ALTER TABLE activities ADD COLUMN IF NOT EXISTS total_elevation_loss DECIMAL(10,2);
      `);
      await client.query(`
        ALTER TABLE activities ADD COLUMN IF NOT EXISTS average_power DECIMAL(8,2);
      `);
      await client.query(`
        ALTER TABLE activities ADD COLUMN IF NOT EXISTS max_power DECIMAL(8,2);
      `);
      await client.query(`
        ALTER TABLE activities ADD COLUMN IF NOT EXISTS best_pace DECIMAL(10,2);
      `);
      await client.query(`
        ALTER TABLE activities ADD COLUMN IF NOT EXISTS heart_rate_by_second JSONB;
      `);
      await client.query(`
        ALTER TABLE activities ADD COLUMN IF NOT EXISTS pace_by_second JSONB;
      `);
      await client.query(`
        ALTER TABLE activities ADD COLUMN IF NOT EXISTS speed_by_second JSONB;
      `);
      await client.query(`
        ALTER TABLE activities ADD COLUMN IF NOT EXISTS power_by_second JSONB;
      `);
      await client.query(`
        ALTER TABLE activities ADD COLUMN IF NOT EXISTS elevation_by_second JSONB;
      `);
      await client.query(`
        ALTER TABLE activities ADD COLUMN IF NOT EXISTS distance_by_second JSONB;
      `);
      console.log('Added detailed activity data columns');

      // Create indexes for activities
      await client.query(`
        CREATE INDEX IF NOT EXISTS idx_activities_user_id
        ON activities(user_id);
      `);
      await client.query(`
        CREATE INDEX IF NOT EXISTS idx_activities_start_date
        ON activities(start_date);
      `);
      await client.query(`
        CREATE INDEX IF NOT EXISTS idx_activities_strava_activity_id
        ON activities(strava_activity_id);
      `);
      await client.query(`
        CREATE INDEX IF NOT EXISTS idx_activities_user_id_start_date
        ON activities(user_id, start_date DESC);
      `);

      // Create activity_splits table
      await client.query(`
        CREATE TABLE IF NOT EXISTS activity_splits (
          id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
          activity_id UUID REFERENCES activities(id) ON DELETE CASCADE,
          split_number INTEGER NOT NULL,
          distance DECIMAL(8,2),
          elapsed_time INTEGER,
          moving_time INTEGER,
          pace_seconds DECIMAL(8,2),
          elevation_difference DECIMAL(8,2),
          average_heartrate DECIMAL(5,1),
          created_at TIMESTAMP DEFAULT NOW(),
          UNIQUE(activity_id, split_number)
        );
      `);
      console.log('Created activity_splits table');

      // Create nutrition_logs table
      await client.query(`
        CREATE TABLE IF NOT EXISTS nutrition_logs (
          id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
          user_id UUID REFERENCES users(id) ON DELETE CASCADE,
          date DATE NOT NULL,
          meal_type VARCHAR(20),
          calories INTEGER,
          carbs INTEGER,
          protein INTEGER,
          fat INTEGER,
          fiber INTEGER,
          sodium INTEGER,
          hydration INTEGER,
          meal_time TIMESTAMP,
          created_at TIMESTAMP DEFAULT NOW(),
          updated_at TIMESTAMP DEFAULT NOW(),
          UNIQUE(user_id, date, meal_type)
        );
      `);
      console.log('Created nutrition_logs table');

      // Create nutrition_analysis table
      await client.query(`
        CREATE TABLE IF NOT EXISTS nutrition_analysis (
          id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
          user_id UUID REFERENCES users(id) ON DELETE CASCADE,
          date DATE NOT NULL,
          calorie_balance INTEGER,
          calorie_needs INTEGER,
          calorie_deficit INTEGER,
          macro_balance VARCHAR(20),
          hydration_status VARCHAR(20),
          nutrition_score INTEGER,
          under_fueling_risk VARCHAR(20),
          feedback JSONB,
          recommendations JSONB,
          warnings JSONB,
          created_at TIMESTAMP DEFAULT NOW(),
          UNIQUE(user_id, date)
        );
      `);
      console.log('Created nutrition_analysis table');

      // Create indexes
      await client.query(`
        CREATE INDEX IF NOT EXISTS idx_nutrition_user_date ON nutrition_logs(user_id, date);
      `);
      await client.query(`
        CREATE INDEX IF NOT EXISTS idx_nutrition_analysis_user_date ON nutrition_analysis(user_id, date);
      `);

      // Create index for splits
      await client.query(`
        CREATE INDEX IF NOT EXISTS idx_activity_splits_activity_id
        ON activity_splits(activity_id);
      `);

      // Create sync_jobs table for background sync state tracking
      await client.query(`
        CREATE TABLE IF NOT EXISTS sync_jobs (
          id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
          user_id UUID REFERENCES users(id) ON DELETE CASCADE,
          strava_athlete_id VARCHAR(50) NOT NULL,
          strava_activity_id VARCHAR(50) NOT NULL,
          status VARCHAR(20) NOT NULL DEFAULT 'queued',
          retry_count INTEGER NOT NULL DEFAULT 0,
          error_message TEXT,
          created_at TIMESTAMP DEFAULT NOW(),
          updated_at TIMESTAMP DEFAULT NOW(),
          UNIQUE(strava_athlete_id, strava_activity_id)
        );
      `);
      console.log('Created sync_jobs table');

      // Create feature_usage table
      await client.query(`
        CREATE TABLE IF NOT EXISTS feature_usage (
          id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
          user_id VARCHAR(255) NOT NULL,
          feature_name VARCHAR(255) NOT NULL,
          accessed_at TIMESTAMP DEFAULT NOW(),
          UNIQUE(user_id, feature_name, accessed_at)
        );
      `);
      console.log('Created feature_usage table');

      // Create user_metrics table
      await client.query(`
        CREATE TABLE IF NOT EXISTS user_metrics (
          id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
          user_id UUID UNIQUE REFERENCES users(id) ON DELETE CASCADE,
          fatigue_score DECIMAL(5,2) DEFAULT 0,
          form_score DECIMAL(5,2) DEFAULT 0,
          vo2max DECIMAL(5,2) DEFAULT 0,
          threshold_pace DECIMAL(6,2) DEFAULT 0,
          discipline VARCHAR(50) DEFAULT 'running',
          weekly_distance DECIMAL(10,2) DEFAULT 0,
          acute_load_ratio DECIMAL(5,2) DEFAULT 1.0,
          created_at TIMESTAMP DEFAULT NOW(),
          updated_at TIMESTAMP DEFAULT NOW()
        );
      `);
      console.log('Created user_metrics table');

      // Create leaderboard table
      await client.query(`
        CREATE TABLE IF NOT EXISTS leaderboard (
          id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
          user_id UUID REFERENCES users(id) ON DELETE CASCADE,
          discipline VARCHAR(50) NOT NULL,
          rank INTEGER DEFAULT 1,
          weekly_distance DECIMAL(10,2) DEFAULT 0,
          created_at TIMESTAMP DEFAULT NOW(),
          updated_at TIMESTAMP DEFAULT NOW(),
          UNIQUE(user_id, discipline)
        );
      `);
      console.log('Created leaderboard table');

      // Create audit_logs table
      await client.query(`
        CREATE TABLE IF NOT EXISTS audit_logs (
          id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
          user_id VARCHAR(255) DEFAULT 'anonymous',
          action VARCHAR(255) NOT NULL,
          ip_address VARCHAR(100),
          details JSONB,
          created_at TIMESTAMP DEFAULT NOW()
        );
      `);
      console.log('Created audit_logs table');

      // Create system_alerts table
      await client.query(`
        CREATE TABLE IF NOT EXISTS system_alerts (
          id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
          alert_type VARCHAR(100) NOT NULL,
          severity VARCHAR(50) DEFAULT 'warning',
          message TEXT NOT NULL,
          details JSONB,
          resolved BOOLEAN DEFAULT false,
          created_at TIMESTAMP DEFAULT NOW()
        );
      `);
      console.log('Created system_alerts table');

      // Create chat_sessions table
      await client.query(`
        CREATE TABLE IF NOT EXISTS chat_sessions (
          id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
          user_id UUID REFERENCES users(id) ON DELETE CASCADE,
          title VARCHAR(255) NOT NULL,
          created_at TIMESTAMP DEFAULT NOW(),
          updated_at TIMESTAMP DEFAULT NOW()
        );
      `);
      console.log('Created chat_sessions table');

      await client.query(`
        CREATE INDEX IF NOT EXISTS idx_chat_sessions_user_id ON chat_sessions(user_id);
      `);

      // Create chat_messages table
      await client.query(`
        CREATE TABLE IF NOT EXISTS chat_messages (
          id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
          session_id UUID REFERENCES chat_sessions(id) ON DELETE CASCADE,
          sender VARCHAR(50) NOT NULL,
          message TEXT NOT NULL,
          created_at TIMESTAMP DEFAULT NOW()
        );
      `);
      console.log('Created chat_messages table');

      await client.query(`
        CREATE INDEX IF NOT EXISTS idx_chat_messages_session_id ON chat_messages(session_id);
      `);

      // Create health_snapshots table
      await client.query(`
        CREATE TABLE IF NOT EXISTS health_snapshots (
          id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
          user_id UUID REFERENCES users(id) ON DELETE CASCADE,
          snapshot_date DATE NOT NULL,
          resting_hr INTEGER,
          hrv_rmssd DECIMAL(6,2),
          sleep_hours DECIMAL(4,2),
          recovery_score INTEGER,
          created_at TIMESTAMP DEFAULT NOW(),
          UNIQUE(user_id, snapshot_date)
        );
      `);
      console.log('Created health_snapshots table');

      await client.query(`
        CREATE INDEX IF NOT EXISTS idx_health_snapshots_user_date ON health_snapshots(user_id, snapshot_date);
      `);

      // Create training_plans table
      await client.query(`
        CREATE TABLE IF NOT EXISTS training_plans (
          id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
          user_id UUID REFERENCES users(id) ON DELETE CASCADE,
          target_event VARCHAR(100),
          event_date DATE,
          plan_data JSONB NOT NULL,
          is_active BOOLEAN DEFAULT true,
          created_at TIMESTAMP DEFAULT NOW(),
          updated_at TIMESTAMP DEFAULT NOW()
        );
      `);
      console.log('Created training_plans table');

      await client.query(`
        CREATE INDEX IF NOT EXISTS idx_training_plans_user_id ON training_plans(user_id);
      `);

      // Create user_achievements table
      await client.query(`
        CREATE TABLE IF NOT EXISTS user_achievements (
          id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
          user_id UUID REFERENCES users(id) ON DELETE CASCADE,
          badge_id VARCHAR(100) NOT NULL,
          unlocked_at TIMESTAMP DEFAULT NOW(),
          metadata JSONB,
          UNIQUE(user_id, badge_id)
        );
      `);
      console.log('Created user_achievements table');

      await client.query(`
        CREATE INDEX IF NOT EXISTS idx_user_achievements_user_id ON user_achievements(user_id);
      `);

      // Create social_feed_activities, kudos, and comments tables
      await client.query(`
        CREATE TABLE IF NOT EXISTS public.social_feed_activities (
          id TEXT PRIMARY KEY,
          user_id VARCHAR(255) NOT NULL,
          user_name TEXT NOT NULL,
          user_avatar_url TEXT,
          title TEXT NOT NULL,
          activity_type TEXT NOT NULL DEFAULT 'running',
          distance_km DOUBLE PRECISION NOT NULL DEFAULT 0,
          duration_seconds INTEGER NOT NULL DEFAULT 0,
          highlight_badge TEXT,
          tonnage_kg DOUBLE PRECISION,
          average_pace_label TEXT,
          created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
        );
      `);

      await client.query(`
        CREATE INDEX IF NOT EXISTS idx_social_feed_activities_created_at
        ON public.social_feed_activities(created_at DESC);
      `);

      await client.query(`
        CREATE INDEX IF NOT EXISTS idx_social_feed_activities_user_id
        ON public.social_feed_activities(user_id);
      `);

      await client.query(`
        CREATE TABLE IF NOT EXISTS public.social_feed_kudos (
          activity_id TEXT NOT NULL REFERENCES public.social_feed_activities(id) ON DELETE CASCADE,
          user_id VARCHAR(255) NOT NULL,
          created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
          PRIMARY KEY (activity_id, user_id)
        );
      `);

      await client.query(`
        CREATE TABLE IF NOT EXISTS public.social_feed_comments (
          id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
          activity_id TEXT NOT NULL REFERENCES public.social_feed_activities(id) ON DELETE CASCADE,
          user_id VARCHAR(255) NOT NULL,
          author_name TEXT NOT NULL,
          body TEXT NOT NULL,
          created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
        );
      `);

      await client.query(`
        CREATE INDEX IF NOT EXISTS idx_social_feed_comments_activity
        ON public.social_feed_comments(activity_id, created_at ASC);
      `);

      // Create live_beacons and live_beacon_cheers tables
      await client.query(`
        CREATE TABLE IF NOT EXISTS public.live_beacons (
          token VARCHAR(64) PRIMARY KEY,
          user_id VARCHAR(255) NOT NULL,
          athlete_name VARCHAR(120) NOT NULL,
          activity_type VARCHAR(50) NOT NULL DEFAULT 'running',
          latitude DOUBLE PRECISION,
          longitude DOUBLE PRECISION,
          distance_km DOUBLE PRECISION NOT NULL DEFAULT 0,
          elapsed_seconds INTEGER NOT NULL DEFAULT 0,
          current_pace_label VARCHAR(40),
          is_active BOOLEAN NOT NULL DEFAULT true,
          expires_at TIMESTAMP NOT NULL DEFAULT (NOW() + INTERVAL '24 hours'),
          updated_at TIMESTAMP NOT NULL DEFAULT NOW()
        );
      `);

      await client.query(`
        CREATE TABLE IF NOT EXISTS public.live_beacon_cheers (
          id VARCHAR(64) PRIMARY KEY,
          beacon_token VARCHAR(64) NOT NULL REFERENCES public.live_beacons(token) ON DELETE CASCADE,
          sender_name VARCHAR(40) NOT NULL DEFAULT 'Fanoušek',
          message VARCHAR(140) NOT NULL,
          created_at TIMESTAMP NOT NULL DEFAULT NOW()
        );
      `);
    },
    down: async (client) => {
      // Drop in reverse foreign-key dependency order
      await client.query('DROP TABLE IF EXISTS public.live_beacon_cheers;');
      await client.query('DROP TABLE IF EXISTS public.live_beacons;');
      await client.query('DROP TABLE IF EXISTS public.social_feed_comments;');
      await client.query('DROP TABLE IF EXISTS public.social_feed_kudos;');
      await client.query('DROP TABLE IF EXISTS public.social_feed_activities;');
      await client.query('DROP TABLE IF EXISTS user_achievements;');
      await client.query('DROP TABLE IF EXISTS training_plans;');
      await client.query('DROP TABLE IF EXISTS health_snapshots;');
      await client.query('DROP TABLE IF EXISTS chat_messages;');
      await client.query('DROP TABLE IF EXISTS chat_sessions;');
      await client.query('DROP TABLE IF EXISTS system_alerts;');
      await client.query('DROP TABLE IF EXISTS audit_logs;');
      await client.query('DROP TABLE IF EXISTS leaderboard;');
      await client.query('DROP TABLE IF EXISTS user_metrics;');
      await client.query('DROP TABLE IF EXISTS feature_usage;');
      await client.query('DROP TABLE IF EXISTS sync_jobs;');
      await client.query('DROP TABLE IF EXISTS nutrition_analysis;');
      await client.query('DROP TABLE IF EXISTS nutrition_logs;');
      await client.query('DROP TABLE IF EXISTS activity_splits;');
      await client.query('DROP TABLE IF EXISTS activities;');
      await client.query('DROP TABLE IF EXISTS strava_connections;');
      await client.query('DROP TABLE IF EXISTS users;');
    },
  },
  {
    version: '2026-12-16_security_indexes_and_revocations',
    description: 'Add durable token_revocations table and performance/security composite indexes',
    up: async (client) => {
      await client.query(`
        CREATE INDEX IF NOT EXISTS idx_live_beacon_cheers_token_created
        ON public.live_beacon_cheers(beacon_token, created_at);
      `);

      await client.query(`
        CREATE TABLE IF NOT EXISTS public.token_revocations (
          revocation_key TEXT PRIMARY KEY,
          user_id VARCHAR(255),
          revoked_at BIGINT NOT NULL,
          expires_at TIMESTAMPTZ NOT NULL
        );
      `);

      await client.query(`
        CREATE INDEX IF NOT EXISTS idx_token_revocations_expires_at
        ON public.token_revocations(expires_at);
      `);

      await client.query(`
        CREATE INDEX IF NOT EXISTS idx_sync_jobs_status_updated
        ON sync_jobs(status, updated_at DESC);
      `);

      await client.query(`
        CREATE INDEX IF NOT EXISTS idx_chat_messages_session_created
        ON chat_messages(session_id, created_at DESC);
      `);

      await client.query(`
        CREATE INDEX IF NOT EXISTS idx_system_alerts_resolved_created
        ON system_alerts(resolved, created_at DESC);
      `);

      await client.query(`
        CREATE INDEX IF NOT EXISTS idx_user_metrics_discipline_vo2max
        ON user_metrics(discipline, vo2max DESC);
      `);
    },
    down: async (client) => {
      await client.query('DROP INDEX IF EXISTS idx_user_metrics_discipline_vo2max;');
      await client.query('DROP INDEX IF EXISTS idx_system_alerts_resolved_created;');
      await client.query('DROP INDEX IF EXISTS idx_chat_messages_session_created;');
      await client.query('DROP INDEX IF EXISTS idx_sync_jobs_status_updated;');
      await client.query('DROP INDEX IF EXISTS idx_token_revocations_expires_at;');
      await client.query('DROP TABLE IF EXISTS public.token_revocations;');
      await client.query('DROP INDEX IF EXISTS idx_live_beacon_cheers_token_created;');
    },
  },
  {
    version: '2026-12-19_performance_indexes_and_summaries',
    description:
      'Add missing leading user_id composite indexes and precomputed user_gamification_summary table for O(1) leaderboard reads',
    up: async (client) => {
      await client.query(`
        CREATE INDEX IF NOT EXISTS idx_audit_logs_user_created
        ON audit_logs(user_id, created_at DESC);
      `);

      await client.query(`
        CREATE INDEX IF NOT EXISTS idx_live_beacons_user_updated
        ON public.live_beacons(user_id, updated_at DESC);
      `);

      await client.query(`
        CREATE INDEX IF NOT EXISTS idx_social_feed_comments_user_created
        ON public.social_feed_comments(user_id, created_at DESC);
      `);

      await client.query(`
        CREATE INDEX IF NOT EXISTS idx_social_feed_kudos_user_created
        ON public.social_feed_kudos(user_id, created_at DESC);
      `);

      await client.query(`
        CREATE INDEX IF NOT EXISTS idx_sync_jobs_user_updated
        ON sync_jobs(user_id, updated_at DESC);
      `);

      await client.query(`
        CREATE INDEX IF NOT EXISTS idx_chat_sessions_user_updated
        ON chat_sessions(user_id, updated_at DESC);
      `);

      await client.query(`
        CREATE INDEX IF NOT EXISTS idx_feature_usage_user_accessed
        ON feature_usage(user_id, accessed_at DESC);
      `);

      await client.query(`
        CREATE TABLE IF NOT EXISTS user_gamification_summary (
          user_id UUID PRIMARY KEY REFERENCES users(id) ON DELETE CASCADE,
          total_runs INTEGER NOT NULL DEFAULT 0,
          total_distance_meters DOUBLE PRECISION NOT NULL DEFAULT 0,
          farthest_run DOUBLE PRECISION NOT NULL DEFAULT 0,
          current_streak INTEGER NOT NULL DEFAULT 0,
          longest_streak INTEGER NOT NULL DEFAULT 0,
          total_xp INTEGER NOT NULL DEFAULT 0,
          level INTEGER NOT NULL DEFAULT 1,
          last_activity_date DATE,
          updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
        );
      `);

      await client.query(`
        CREATE INDEX IF NOT EXISTS idx_user_gamification_summary_rank
        ON user_gamification_summary(total_xp DESC, total_distance_meters DESC, total_runs DESC);
      `);

      await client.query(`
        INSERT INTO user_gamification_summary (
          user_id,
          total_runs,
          total_distance_meters,
          farthest_run,
          current_streak,
          longest_streak,
          total_xp,
          level,
          last_activity_date,
          updated_at
        )
        SELECT
          user_id,
          COUNT(*)::int,
          COALESCE(SUM(distance), 0)::float,
          COALESCE(MAX(distance), 0)::float,
          0,
          0,
          (COUNT(*)::int * 50),
          (FLOOR((COUNT(*)::int * 50) / 1000) + 1)::int,
          MAX(DATE(start_date)),
          NOW()
        FROM activities
        WHERE user_id IS NOT NULL
        GROUP BY user_id
        ON CONFLICT (user_id) DO NOTHING;
      `);
    },
    down: async (client) => {
      await client.query('DROP INDEX IF EXISTS idx_user_gamification_summary_rank;');
      await client.query('DROP TABLE IF EXISTS user_gamification_summary;');
      await client.query('DROP INDEX IF EXISTS idx_feature_usage_user_accessed;');
      await client.query('DROP INDEX IF EXISTS idx_chat_sessions_user_updated;');
      await client.query('DROP INDEX IF EXISTS idx_sync_jobs_user_updated;');
      await client.query('DROP INDEX IF EXISTS idx_social_feed_kudos_user_created;');
      await client.query('DROP INDEX IF EXISTS idx_social_feed_comments_user_created;');
      await client.query('DROP INDEX IF EXISTS idx_live_beacons_user_updated;');
      await client.query('DROP INDEX IF EXISTS idx_audit_logs_user_created;');
    },
  },
  {
    version: '2026-12-19_users_lower_email_index',
    description:
      'Add functional LOWER(email) index on users to eliminate sequential scans during OIDC login lookups',
    up: async (client) => {
      await client.query(`
        CREATE INDEX IF NOT EXISTS idx_users_lower_email
        ON users (LOWER(email));
      `);
    },
    down: async (client) => {
      await client.query('DROP INDEX IF EXISTS idx_users_lower_email;');
    },
  },
  {
    version: '2026-12-19_maintenance_and_audit_indexes',
    description:
      'Add indexes for scheduled cleanup sweeps, dev diagnostics, and stability audit aggregations',
    up: async (client) => {
      await client.query(`
        CREATE INDEX IF NOT EXISTS idx_live_beacons_expires_at
        ON public.live_beacons(expires_at);
      `);
      await client.query(`
        CREATE INDEX IF NOT EXISTS idx_system_alerts_created_at
        ON system_alerts(created_at);
      `);
      await client.query(`
        CREATE INDEX IF NOT EXISTS idx_user_metrics_updated_at
        ON user_metrics(updated_at);
      `);
      await client.query(`
        CREATE INDEX IF NOT EXISTS idx_user_gamification_summary_last_activity
        ON user_gamification_summary(last_activity_date);
      `);
      await client.query(`
        CREATE INDEX IF NOT EXISTS idx_feature_usage_feature_accessed
        ON feature_usage(feature_name, accessed_at DESC);
      `);
    },
    down: async (client) => {
      await client.query('DROP INDEX IF EXISTS idx_feature_usage_feature_accessed;');
      await client.query('DROP INDEX IF EXISTS idx_user_gamification_summary_last_activity;');
      await client.query('DROP INDEX IF EXISTS idx_user_metrics_updated_at;');
      await client.query('DROP INDEX IF EXISTS idx_system_alerts_created_at;');
      await client.query('DROP INDEX IF EXISTS idx_live_beacons_expires_at;');
    },
  },
  {
    version: '2026-12-30_scheduled_jobs_and_privacy_indexes',
    description:
      'Add missing partial and composite indexes for scheduled maintenance jobs and GDPR privacy exports',
    up: async (client) => {
      await client.query(`
        CREATE INDEX IF NOT EXISTS idx_live_beacons_inactive_partial
        ON public.live_beacons(token)
        WHERE is_active = false;
      `);
      await client.query(`
        CREATE INDEX IF NOT EXISTS idx_user_metrics_discipline_updated
        ON user_metrics(discipline, updated_at DESC);
      `);
      await client.query(`
        CREATE INDEX IF NOT EXISTS idx_training_plans_user_created
        ON training_plans(user_id, created_at DESC);
      `);
      await client.query(`
        CREATE INDEX IF NOT EXISTS idx_user_achievements_user_unlocked
        ON user_achievements(user_id, unlocked_at DESC);
      `);
      await client.query(`
        CREATE INDEX IF NOT EXISTS idx_social_feed_activities_user_created
        ON public.social_feed_activities(user_id, created_at DESC);
      `);
    },
    down: async (client) => {
      await client.query('DROP INDEX IF EXISTS idx_social_feed_activities_user_created;');
      await client.query('DROP INDEX IF EXISTS idx_user_achievements_user_unlocked;');
      await client.query('DROP INDEX IF EXISTS idx_training_plans_user_created;');
      await client.query('DROP INDEX IF EXISTS idx_user_metrics_discipline_updated;');
      await client.query('DROP INDEX IF EXISTS idx_live_beacons_inactive_partial;');
    },
  },
  {
    version: '2026-12-30_streams_flag_and_gamification_prs',
    description:
      'Add backfilled has_detailed_streams boolean flag on activities and PR columns on user_gamification_summary',
    up: async (client) => {
      await client.query(`
        ALTER TABLE activities
        ADD COLUMN IF NOT EXISTS has_detailed_streams BOOLEAN NOT NULL DEFAULT FALSE;
      `);
      await client.query(`
        UPDATE activities
        SET has_detailed_streams = TRUE
        WHERE has_detailed_streams = FALSE
          AND (
            (jsonb_typeof(heart_rate_by_second) = 'array' AND jsonb_array_length(heart_rate_by_second) > 0) OR
            (jsonb_typeof(pace_by_second) = 'array' AND jsonb_array_length(pace_by_second) > 0) OR
            (jsonb_typeof(speed_by_second) = 'array' AND jsonb_array_length(speed_by_second) > 0) OR
            (jsonb_typeof(power_by_second) = 'array' AND jsonb_array_length(power_by_second) > 0) OR
            (jsonb_typeof(elevation_by_second) = 'array' AND jsonb_array_length(elevation_by_second) > 0) OR
            (jsonb_typeof(distance_by_second) = 'array' AND jsonb_array_length(distance_by_second) > 0)
          );
      `);
      await client.query(`
        ALTER TABLE user_gamification_summary
        ADD COLUMN IF NOT EXISTS best_5k_seconds INTEGER;
      `);
      await client.query(`
        ALTER TABLE user_gamification_summary
        ADD COLUMN IF NOT EXISTS best_marathon_seconds INTEGER;
      `);
      await client.query(`
        UPDATE user_gamification_summary
        SET best_5k_seconds = agg.best_5k_seconds,
            best_marathon_seconds = agg.best_marathon_seconds
        FROM (
          SELECT
            user_id,
            MIN(moving_time) FILTER (WHERE distance >= 5000) AS best_5k_seconds,
            MIN(moving_time) FILTER (WHERE distance >= 42195) AS best_marathon_seconds
          FROM activities
          GROUP BY user_id
        ) agg
        WHERE user_gamification_summary.user_id = agg.user_id;
      `);
    },
    down: async (client) => {
      await client.query(
        'ALTER TABLE user_gamification_summary DROP COLUMN IF EXISTS best_marathon_seconds;'
      );
      await client.query(
        'ALTER TABLE user_gamification_summary DROP COLUMN IF EXISTS best_5k_seconds;'
      );
      await client.query('ALTER TABLE activities DROP COLUMN IF EXISTS has_detailed_streams;');
    },
  },
];

async function ensureMigrationsTable(client) {
  await client.query(`
    CREATE TABLE IF NOT EXISTS public.schema_migrations (
      version VARCHAR(64) PRIMARY KEY,
      applied_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
    );
  `);
}

const migrate = async (dbPool = pool) => {
  const ownsPool = dbPool === pool;
  const client = await dbPool.connect();

  try {
    console.log('Starting versioned database migration...');
    await client.query('BEGIN');
    // Serialize concurrent deployment migrations via transactional advisory lock.
    await client.query('SELECT pg_advisory_xact_lock($1);', [MIGRATION_LOCK_KEY]);
    await ensureMigrationsTable(client);

    const appliedRes = await client.query('SELECT version FROM public.schema_migrations;');
    const appliedVersions = new Set(
      (appliedRes && Array.isArray(appliedRes.rows) ? appliedRes.rows : []).map((r) => r.version)
    );

    const newlyApplied = [];
    for (const migration of MIGRATIONS) {
      if (appliedVersions.has(migration.version)) {
        continue;
      }
      await migration.up(client);
      await client.query(
        'INSERT INTO public.schema_migrations (version) VALUES ($1) ON CONFLICT (version) DO NOTHING;',
        [migration.version]
      );
      newlyApplied.push(migration.version);
    }

    await client.query('COMMIT');
    console.log(
      newlyApplied.length > 0
        ? `Applied migrations: ${newlyApplied.join(', ')}`
        : 'All database migrations are already up to date.'
    );
    return newlyApplied;
  } catch (error) {
    await client.query('ROLLBACK');
    console.error('Migration failed:', error);
    throw error;
  } finally {
    client.release();
    if (ownsPool) {
      await dbPool.end();
    }
  }
};

const rollbackLast = async (dbPool = pool) => {
  const ownsPool = dbPool === pool;
  const client = await dbPool.connect();

  try {
    console.log('Starting database migration rollback...');
    await client.query('BEGIN');
    await client.query('SELECT pg_advisory_xact_lock($1);', [MIGRATION_LOCK_KEY]);
    await ensureMigrationsTable(client);

    const latestRes = await client.query(
      'SELECT version FROM public.schema_migrations ORDER BY applied_at DESC, version DESC LIMIT 1;'
    );
    const latestRow = latestRes && Array.isArray(latestRes.rows) ? latestRes.rows[0] : null;
    if (!latestRow) {
      await client.query('COMMIT');
      console.log('No applied migrations to roll back.');
      return null;
    }

    const migration = MIGRATIONS.find((m) => m.version === latestRow.version);
    if (!migration || typeof migration.down !== 'function') {
      throw new Error(`No down-migration defined for version: ${latestRow.version}`);
    }

    await migration.down(client);
    await client.query('DELETE FROM public.schema_migrations WHERE version = $1;', [
      migration.version,
    ]);
    await client.query('COMMIT');
    console.log(`Rolled back migration: ${migration.version}`);
    return migration.version;
  } catch (error) {
    await client.query('ROLLBACK');
    console.error('Rollback failed:', error);
    throw error;
  } finally {
    client.release();
    if (ownsPool) {
      await dbPool.end();
    }
  }
};

if (require.main === module) {
  const isRollback = process.argv.includes('--rollback');
  const runner = isRollback ? rollbackLast() : migrate();
  runner.catch((err) => {
    console.error(err);
    process.exit(1);
  });
}

module.exports = { MIGRATIONS, migrate, rollbackLast };
