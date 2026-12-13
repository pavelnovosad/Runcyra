# RUNCYRA Backend - API Documentation

## Overview
Complete backend API for the AI-powered endurance sports SaaS platform.

## Base URL
```
http://localhost:3000
```

## Quick Reference

### AI Endpoints (Core)
| Method | Endpoint | Description |
|--------|----------|-------------|
| GET | `/api/ai/daily` | Daily AI report (all-in-one) |
| GET | `/api/ai/weekly` | Weekly AI report |
| POST | `/api/ai/nutrition/analyze` | **CRITICAL** - Nutrition AI |
| POST | `/api/ai/coach/message` | AI Coach chat |

### Performance
| Method | Endpoint | Description |
|--------|----------|-------------|
| POST | `/api/ai/predict` | Race time predictions |
| POST | `/api/ai/pacing-strategy` | Race pacing plan |
| POST | `/api/ai/race-strategy` | Full race day strategy |

### Training
| Method | Endpoint | Description |
|--------|----------|-------------|
| POST | `/api/ai/training-plan` | Generate training plan |
| POST | `/api/ai/daily-recommendation` | Daily workout recommendation |
| POST | `/api/ai/injury-risk` | Injury risk assessment |

### Recovery
| Method | Endpoint | Description |
|--------|----------|-------------|
| POST | `/api/ai/recovery-recommendation` | Recovery advice |
| POST | `/api/ai/deload-week` | Deload week calculation |
| POST | `/api/ai/sleep-optimization` | Sleep optimization |

---

## DETAILED ENDPOINTS

### GET /api/ai/daily
Get comprehensive daily AI report including workout recommendation, nutrition advice, and injury risk.

**Query Parameters:**
- `userId` (required): User UUID
- `date` (optional): Date in YYYY-MM-DD format

**Response:**
```json
{
  "date": "2026-04-19",
  "recommendation": {
    "workout": {
      "type": "tempo",
      "title": "Tempo Run",
      "description": "Sustained effort at threshold pace",
      "duration": "40-60 min",
      "intensity": "Medium-High (Zone 3-4)",
      "target": "Build lactate threshold"
    },
    "intensity": "high",
    "focus": "Threshold",
    "fatigueWarning": false,
    "formOptimized": true,
    "message": "You're primed for a great workout today..."
  },
  "formScore": {
    "score": 78,
    "state": "Fresh",
    "breakdown": {...}
  },
  "fatigueScore": 42,
  "injuryRisk": {
    "riskScore": 25,
    "riskLevel": "LOW",
    "riskFactors": [...],
    "recommendations": [...]
  },
  "nutritionAdvice": {
    "calorieBalance": {...},
    "macroAnalysis": {...},
    "hydrationAnalysis": {...},
    "recommendations": [...]
  },
  "message": "You're primed for a great workout today..."
}
```

---

### GET /api/ai/weekly
Get weekly AI report with fitness trends and adaptation phase.

**Query Parameters:**
- `userId` (required): User UUID

**Response:**
```json
{
  "weekStart": "2026-04-12",
  "weekEnd": "2026-04-18",
  "summary": {
    "overallAssessment": "Excellent week - you're balancing training stress with recovery well.",
    "insights": [
      "Your fitness is improving nicely - the training is working.",
      "VO2max improvement detected - your speed work is paying off."
    ],
    "stats": {
      "totalLoad": 850,
      "trainingDays": 5,
      "restDays": 2,
      "fitnessDelta": 2.5,
      "fatigueDelta": 5
    }
  },
  "formScore": {...},
  "adaptationPhase": {
    "phase": "improvement",
    "description": "You are in an improvement phase...",
    "recommendation": "Continue current training load...",
    "confidence": 85
  },
  "performancePredictions": {
    "fiveK": {"timeSeconds": 1380, "timeFormatted": "23:00", ...},
    "tenK": {...},
    "halfMarathon": {...},
    "marathon": {...}
  },
  "stats": {
    "trainingDays": 5,
    "totalLoad": 850,
    "avgDailyLoad": 121
  }
}
```

---

### POST /api/ai/nutrition/analyze
**CRITICAL ENDPOINT** - Connects Nutrition UI to AI engine.

**Request Body:**
```json
{
  "userId": "uuid",
  "foodLogs": {
    "calories": 2200,
    "macros": {"carbs": 250, "protein": 120, "fat": 80},
    "hydration": 48,
    "mealTiming": {
      "preWorkout": true,
      "postWorkout": true,
      "mealCount": 4
    }
  },
  "trainingLoad": 150,
  "trainingIntensity": "high",
  "date": "2026-04-19"
}
```

**Response:**
```json
{
  "calorieBalance": {
    "intake": 2200,
    "needs": 2550,
    "deficit": 350,
    "deficitPercent": 14,
    "status": "moderate_deficit",
    "assessment": "Slight calorie deficit of 350 calories..."
  },
  "macroAnalysis": {
    "intake": {"carbs": 250, "protein": 120, "fat": 80},
    "percentages": {"carbs": 45, "protein": 22, "fat": 33},
    "targets": {
      "carbs": {"min": 55, "max": 65},
      "protein": {"min": 15, "max": 20},
      "fat": {"min": 20, "max": 25}
    },
    "overallStatus": "needs_adjustment",
    "assessment": "Adjust your macros: carbs too low..."
  },
  "hydrationAnalysis": {
    "intake": 48,
    "needs": 79,
    "deficit": 31,
    "percentMet": 61,
    "status": "dehydrated",
    "recommendation": "Prioritize hydration - drink 31 oz..."
  },
  "underFuelingIndicators": {
    "indicators": [
      {
        "type": "insufficient_carbs",
        "severity": "high",
        "description": "Carb intake (250g) below recommended 300g...",
        "impact": "May limit glycogen replenishment..."
      }
    ],
    "status": "under_fueled",
    "riskLevel": "high"
  },
  "feedback": {
    "summary": "Multiple nutrition areas need attention",
    "feedback": [
      {"area": "calories", "message": "Your calorie intake is too low...", "priority": "high"},
      {"area": "carbs", "message": "Your carb intake needs adjustment...", "priority": "medium"}
    ],
    "overallScore": 55
  },
  "warnings": [
    {
      "type": "under_fueling_risk",
      "message": "High risk of under-fueling detected...",
      "action": "Increase calorie intake by 300-500 calories..."
    }
  ],
  "recommendations": [
    {
      "type": "high_carb",
      "message": "High intensity training day. Aim for 6-10g carbs per kg...",
      "priority": "high"
    }
  ]
}
```

---

### POST /api/ai/coach/message
AI Coach chat endpoint for conversational coaching.

**Request Body:**
```json
{
  "userId": "uuid",
  "message": "I'm feeling really tired, should I take a rest day?",
  "context": {
    "fatigueLevel": 75,
    "formScore": 45,
    "recentWorkouts": ["Tempo run", "Intervals"]
  }
}
```

**Response:**
```json
{
  "response": "Your fatigue is elevated - prioritize recovery. Consider an extra rest day, massage, or contrast therapy. Sleep is your most powerful recovery tool right now.",
  "timestamp": "2026-04-19T10:30:00Z",
  "suggestions": [
    "Take an extra rest day",
    "Try active recovery tomorrow",
    "Prioritize sleep quality"
  ]
}
```

---

### POST /api/ai/predict
Performance predictions for 5K, 10K, Half Marathon, Marathon.

**Request Body:**
```json
{
  "vo2max": 52,
  "lactateThresholdPace": 4.5,
  "recentRaces": [
    {"distance": "10k", "actualSeconds": 2700, "predictedSeconds": 2800}
  ],
  "fatigue": 45,
  "formScore": 72,
  "trainingAge": 24
}
```

**Response:**
```json
{
  "predictions": {
    "fiveK": {"timeSeconds": 1320, "timeFormatted": "22:00", "paceMinPerKm": "4.40", "paceMinPerMile": "7:08"},
    "tenK": {"timeSeconds": 2760, "timeFormatted": "46:00", "paceMinPerKm": "4.40", "paceMinPerMile": "7:08"},
    "halfMarathon": {"timeSeconds": 5880, "timeFormatted": "1:38:00", "paceMinPerKm": "4.40", "paceMinPerMile": "7:08"},
    "marathon": {"timeSeconds": 12300, "timeFormatted": "3:25:00", "paceMinPerKm": "4.40", "paceMinPerMile": "7:08"}
  },
  "vo2maxEfficiency": 0.85,
  "predictedVO2max": 52,
  "confidence": 85
}
```

---

### POST /api/ai/injury-risk
Injury risk assessment based on training load and fatigue.

**Request Body:**
```json
{
  "recentLoads": [120, 150, 100, 180, 140, 90, 160],
  "fatigueTrend": 15,
  "acuteChronicRatio": 1.3,
  "sleepQuality": 6.5,
  "trainingAge": 24,
  "previousInjuries": [{"type": "muscle_strain", "monthsAgo": 8}]
}
```

**Response:**
```json
{
  "riskScore": 45,
  "riskLevel": "MODERATE",
  "riskFactors": [
    {
      "factor": "AccumulatingFatigue",
      "severity": "medium",
      "description": "Fatigue is building over time"
    }
  ],
  "recommendations": [
    "Reduce high-intensity training by 30%",
    "Add 1-2 additional recovery days",
    "Prioritize sleep quality (8+ hours)"
  ],
  "monitoring": ["daily", "symptom_check", "sleep_quality"]
}
```

---

### POST /api/ai/race-strategy
Generate complete race day strategy including pacing, nutrition, hydration, and mental strategy.

**Request Body:**
```json
{
  "raceDistance": "marathon",
  "targetTime": 10800,
  "weather": {"temperature": 18, "humidity": 65},
  "courseProfile": {"totalClimbing": 450},
  "athleteData": {
    "thresholdPace": 4.5,
    "vo2max": 52,
    "maxHR": 185,
    "strength": "finish_speed",
    "weakness": null
  }
}
```

**Response:**
```json
{
  "race": {
    "distance": 42.195,
    "targetTime": 10800,
    "targetPace": {"secPerKm": 256, "minPerKm": "4.27", "minPerMile": "6:51", "formatted": "4:16/km"}
  },
  "pacingPlan": {
    "splits": [
      {
        "segment": 1,
        "distanceKm": 5,
        "cumulativeDistance": 5,
        "targetPaceSecPerKm": 264,
        "splitTime": 1320,
        "splitTimeFormatted": "22:00",
        "paceModifier": 1.03,
        "effortLevel": "easy_start",
        "instruction": "Settle in, stay relaxed, find your rhythm"
      }
    ],
    "projectedFinish": "3:30:00",
    "strategy": "Start very conservative (-3 to -5 sec/km)..."
  },
  "effortDistribution": {
    "effortPattern": {"start": 15, "middle": 50, "finish": 35},
    "zones": [...]
  },
  "nutritionStrategy": {
    "recommendations": [
      {
        "timing": "pre_race",
        "time": "2-3 hours before",
        "recommendation": "1.5-2g carbs per kg body weight..."
      }
    ],
    "warning": "Test all nutrition products during training...",
    "keyPrinciple": "Practice your race nutrition during long training runs"
  },
  "hydrationPlan": {...},
  "mentalStrategy": {...},
  "timeline": {
    "wake": {"time": "05:00", "activity": "Wake up, light stretching..."},
    "start": {"time": "07:00", "activity": "RACE START - Trust your training"}
  },
  "contingencies": [...],
  "confidence": 85
}
```

---

### POST /api/ai/recovery-recommendation
Get personalized recovery recommendations.

**Request Body:**
```json
{
  "fatigueScore": 72,
  "formScore": 35,
  "daysSinceLastRest": 8,
  "trainingLoad7Days": 650,
  "trainingLoad28Days": 2400,
  "sleepQuality": 6,
  "sleepHours": 6.5,
  "stressLevel": 5,
  "upcomingRaces": [{"daysUntil": 14, "name": "Spring 10K"}]
}
```

**Response:**
```json
{
  "type": "active_recovery",
  "priority": "medium",
  "recommendedActions": [
    {"action": "easy_activity", "description": "30-45 min easy walk or swim", "intensity": "Zone 1"},
    {"action": "mobility", "description": "15-20 min dynamic stretching", "duration": "today"}
  ],
  "duration": 2,
  "rationale": "Accumulated fatigue (72) requires a recovery day..."
}
```

---

### POST /api/ai/deload-week
Calculate optimal deload week schedule.

**Request Body:**
```json
{
  "trainingHistory": {
    "recentLoads": [120, 150, 140, 160, 145, 155, 150],
    "currentFormScore": 65,
    "weeksUntilGoal": 8
  }
}
```

**Response:**
```json
{
  "targetLoad": 60,
  "reductionPercent": 55,
  "focus": "quality_over_quantity",
  "suggestions": [
    "Monday: Complete rest or very easy movement",
    "Tuesday: Short intervals at threshold pace (40% usual volume)",
    "Friday: 4-5 x 1 min at 5K pace with full recovery"
  ],
  "rationale": "Deload weeks allow supercompensation..."
}
```

---

## FLUTTER INTEGRATION MAPPING

### Nutrition Screen → AI Nutrition Engine
```
NutritionScreen → POST /api/ai/nutrition/analyze → returns macro adjustments →
Flutter updates UI cards dynamically with:
  - Calorie balance card (deficit/surplus)
  - Macro breakdown card (carbs/protein/fat percentages)
  - Hydration card (oz consumed vs needed)
  - Warning cards (under-fueling alerts)
```

### Training Screen → AI Training Analysis
```
TrainingScreen → GET /api/ai/daily → returns recommended workout →
Flutter updates training cards with:
  - Today's workout recommendation
  - Intensity zone
  - Focus area
  - Coaching message
```

### Rankings → Backend Leaderboard
```
RankingsScreen → GET /api/gamification/leaderboard →
Live leaderboard updates with discipline filtering
```

### Activity Detail → Performance AI Insights
```
ActivityDetailScreen → POST /api/ai/analyze →
Returns performance AI insights including:
  - VO2max estimation
  - Training load calculation
  - Form score
  - Adaptation phase
```

### Profile → AI Athlete Classification
```
ProfileScreen → POST /api/ai/benchmark →
Returns global benchmark with:
  - Percentile ranking
  - Category classification
  - VO2max percentile
  - Race performance percentiles
```

---

## ERROR HANDLING

All error responses follow this format:
```json
{
  "error": "Error message description",
  "statusCode": 400
}
```

Common status codes:
- `200` - Success
- `400` - Bad Request (invalid parameters)
- `401` - Unauthorized (missing/invalid token)
- `404` - Not Found
- `500` - Internal Server Error
