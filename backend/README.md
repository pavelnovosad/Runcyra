# RUNCYRA Backend

Full-stack endurance sports SaaS platform with AI coaching engine, performance predictions, and gamification.

## Features

### AI Sports Science Engine
- **VO2max Calculation** - Base and adjusted models with terrain, fatigue, consistency factors
- **Lactate Threshold Estimation** - From VO2max and max heart rate
- **Training Load (TRIMP+)** - Heart rate and pace-based calculations
- **Fatigue Score** - EWMA-based 7-day vs 28-day comparison
- **Form Score** - Comprehensive fitness and recovery metric

### Performance Prediction
- Race time predictions for 5K, 10K, Half Marathon, Marathon
- Pacing strategy generation with split analysis
- Performance ceiling estimation
- VO2max efficiency calculation

### AI Coaching
- Daily training recommendations
- Workout explanations
- Weekly summary generation
- Conversational coaching responses

### Injury & Recovery
- Injury risk detection (load spikes, chronic fatigue)
- Training imbalance detection
- Recovery recommendations
- Sleep optimization
- Deload week planning

### Training Plans
- Auto-generated plans for 5K, 10K, Half Marathon, Marathon
- Progressive overload structure
- Daily adaptation based on fatigue/form
- Race-specific sharpening

### Gamification
- Achievement system (50+ achievements)
- Streak tracking
- XP and leveling
- Challenges and competitions
- Head-to-head comparisons

### Monetization
- Three-tier subscription system (Free/Pro/Elite)
- Feature access control
- Usage tracking
- Stripe-ready checkout

## Quick Start

```bash
# Install dependencies
npm install

# Copy environment file
cp .env.example .env

# Edit .env with your credentials
# DATABASE_URL=postgres://user:pass@localhost:5432/athletics
# STRAVA_CLIENT_ID=your_strava_client_id
# STRAVA_CLIENT_SECRET=your_strava_client_secret
# JWT_SECRET=your_jwt_secret

# Run development server
npm run dev

# Run production server
npm start
```

## API Endpoints

### Core Routes
- `GET /health` - Health check
- `POST /auth/strava` - Strava OAuth
- `POST /webhook/strava` - Strava webhooks
- `GET /activities` - List activities
- `GET /stats/overview` - User stats

### AI Routes (prefix: /api/ai)
- `POST /api/ai/analyze` - Full athlete analysis
- `POST /api/ai/predict` - Performance predictions
- `POST /api/ai/coach` - AI coach responses
- `POST /api/ai/daily-recommendation` - Today's workout
- `POST /api/ai/injury-risk` - Injury risk assessment
- `POST /api/ai/recovery-recommendation` - Recovery plan
- `POST /api/ai/training-plan` - Generate training plan
- `POST /api/ai/development-projection` - 3-12 month forecast
- `POST /api/ai/benchmark` - Global percentile ranking

### Gamification Routes (prefix: /api/gamification)
- `GET /api/gamification/profile/:userId` - User profile with XP/level
- `POST /api/gamification/challenge` - Create challenge
- `POST /api/gamification/head-to-head` - Compare athletes
- `GET /api/gamification/subscription/tiers` - View pricing

## Environment Variables

| Variable | Description | Required |
|----------|-------------|----------|
| DATABASE_URL | PostgreSQL connection string | Yes |
| PORT | Server port (default: 3000) | No |
| FRONTEND_URL | App/web redirect target after Strava OAuth (HTTPS App/Universal Link: `https://runcyra.com/auth/strava/callback`) | No |
| JWT_SECRET | JWT signing secret | Yes |
| STRAVA_CLIENT_ID | Strava API client ID | Yes |
| STRAVA_CLIENT_SECRET | Strava API client secret | Yes |
| STRAVA_CALLBACK_URL | Public backend callback registered in Strava settings | Yes |
| STRIPE_SECRET_KEY | Stripe API key | No |

## Architecture

```
backend/
├── src/
│   ├── app.js              # Main application entry
│   ├── config/
│   │   ├── database.js     # DB connection
│   │   ├── strava.js       # Strava config
│   │   └── migrate.js      # Migration script
│   ├── controllers/
│   │   ├── aiController.js          # AI endpoints
│   │   ├── gamificationController.js
│   │   ├── activityController.js   # Existing
│   │   └── ...
│   ├── services/
│   │   ├── ai/
│   │   │   ├── sportsScienceModels.js
│   │   │   ├── performancePrediction.js
│   │   │   ├── aiCoachService.js
│   │   │   ├── injuryRiskEngine.js
│   │   │   ├── recoveryOptimization.js
│   │   │   ├── trainingPlanGenerator.js
│   │   │   ├── athleteDevelopmentModel.js
│   │   │   └── globalBenchmarking.js
│   │   ├── gamification/
│   │   │   └── gamificationService.js
│   │   ├── competition/
│   │   │   └── competitionEngine.js
│   │   └── monetization/
│   │       └── monetizationService.js
│   ├── routes/
│   │   ├── ai.js
│   │   ├── gamification.js
│   │   └── ...
│   ├── jobs/
│   │   └── scheduledJobs.js
│   └── models/
│       ├── User.js
│       ├── Activity.js
│       └── ...
├── package.json
└── .env.example
```

## Webhook Integration

Strava webhooks are handled at `POST /webhook/strava`:

```javascript
{
  "aspect_type": "create",
  "event_time": "2024-01-15T12:00:00Z",
  "object_id": "1234567890",
  "object_type": "activity",
  "owner_id": 12345,
  "subscription_id": 123456
}
```

## AI Models Reference

### VO2max Formula
```
VO2max = (speed × 3.5) + 3.5
Adjusted = VO2max × terrain × fatigue × consistency × adaptation × altitude
```

### Training Load (TRIMP)
```
With HR: TRIMP = duration(hours) × HR_intensity% × zone_multiplier
Without HR: TRIMP = distance × pace_efficiency × duration(hours)
```

### Fatigue Score
```
fatigueScore = EWMA(7d loads) / EWMA(28d loads) × 50
```

### Form Score
```
formScore = fitnessTrend×2 + recoveryScore/5 + vo2maxTrend×3 + (consistency-0.5)×20 - fatiguePenalty
```

## License

MIT
