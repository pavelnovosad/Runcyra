using System;
using UnityEngine;

namespace RunCyra.Stadium
{
    /// <summary>
    /// AAA Stride Cadence & Ground Contact Rhythm Solver.
    /// Simulates biomechanical step frequency, ground contact time (GCT), flight time ratio,
    /// and calculates Sweet Spot rhythm accuracy for tap timing and sprint performance.
    /// </summary>
    public class StrideCadenceRhythmSolver : MonoBehaviour
    {
        public enum RhythmRating
        {
            Perfect,
            Great,
            Good,
            Early,
            Late,
            Miss
        }

        [System.Serializable]
        public struct RhythmEvaluation
        {
            public RhythmRating rating;
            public float timingDeltaSec;        // Negative = early, positive = late
            public float speedBoostMultiplier;  // e.g. 1.05x for Perfect
            public float staminaDrainMultiplier;// e.g. 0.88x (saves stamina on perfect timing)
            public int currentPerfectStreak;    // Consecutive perfect taps
            public float groundContactTimeMs;   // Elite sprinters ~80-95ms, distance ~180-220ms
            public float cadenceStepsPerMin;    // 160-260 SPM
            public float strideLengthMeters;    // Stride length in meters
            public Color ratingColor;           // UI feedback color
        }

        // ── Biomechanical Timing Windows (Seconds) ───────────────────────────
        public const float PerfectWindowSec = 0.045f; // ±45ms for perfect timing
        public const float GreatWindowSec   = 0.090f; // ±90ms
        public const float GoodWindowSec    = 0.150f; // ±150ms

        [Header("Live Biomechanics")]
        [SerializeField] private RhythmEvaluation _lastEvaluation;
        private int _perfectStreak = 0;

        public RhythmEvaluation LastEvaluation => _lastEvaluation;
        public int PerfectStreak => _perfectStreak;

        /// <summary>
        /// Pure static evaluation of user step timing relative to optimal cadence strike moment.
        /// </summary>
        public static RhythmEvaluation EvaluateTap(
            float tapTimeSec,
            float idealStrikeTimeSec,
            float currentSpeedMps,
            float legLengthMeters,
            int existingStreak,
            bool isSprint = true)
        {
            float delta = tapTimeSec - idealStrikeTimeSec;
            float absDelta = Mathf.Abs(delta);

            RhythmRating rating;
            float speedMult = 1.0f;
            float staminaMult = 1.0f;
            int newStreak = 0;
            Color feedbackColor;

            if (absDelta <= PerfectWindowSec)
            {
                rating = RhythmRating.Perfect;
                newStreak = existingStreak + 1;
                // Streak bonus scaling up to 1.08x speed and 0.85x stamina drain
                float streakScale = Mathf.Min(newStreak, 10) / 10f;
                speedMult = 1.04f + 0.04f * streakScale;
                staminaMult = 0.90f - 0.05f * streakScale;
                feedbackColor = new Color(0.0f, 0.82f, 0.98f); // Broadcast Cyan #00D1FA
            }
            else if (absDelta <= GreatWindowSec)
            {
                rating = RhythmRating.Great;
                newStreak = Mathf.Max(0, existingStreak / 2);
                speedMult = 1.02f;
                staminaMult = 0.96f;
                feedbackColor = new Color(0.18f, 0.80f, 0.44f); // Emerald Green
            }
            else if (absDelta <= GoodWindowSec)
            {
                rating = RhythmRating.Good;
                newStreak = 0;
                speedMult = 1.00f;
                staminaMult = 1.00f;
                feedbackColor = new Color(0.95f, 0.77f, 0.06f); // Amber Yellow
            }
            else if (delta < 0)
            {
                rating = RhythmRating.Early;
                newStreak = 0;
                speedMult = 0.96f;
                staminaMult = 1.08f;
                feedbackColor = new Color(0.90f, 0.49f, 0.13f); // Orange
            }
            else
            {
                rating = RhythmRating.Late;
                newStreak = 0;
                speedMult = 0.94f;
                staminaMult = 1.12f;
                feedbackColor = new Color(0.91f, 0.30f, 0.24f); // Red
            }

            // Biomechanical models for GCT and Cadence
            float optimalCadence = CalculateOptimalCadence(currentSpeedMps, legLengthMeters, isSprint);
            float strideLen = currentSpeedMps > 0.1f && optimalCadence > 10f
                ? (currentSpeedMps * 60f) / optimalCadence
                : legLengthMeters * 1.2f;

            float gct = isSprint
                ? Mathf.Clamp(140f - currentSpeedMps * 5.5f, 82f, 160f) // Sprints: 82-140ms
                : Mathf.Clamp(230f - currentSpeedMps * 8.0f, 160f, 250f); // Distance: 160-230ms

            return new RhythmEvaluation
            {
                rating = rating,
                timingDeltaSec = delta,
                speedBoostMultiplier = speedMult,
                staminaDrainMultiplier = staminaMult,
                currentPerfectStreak = newStreak,
                groundContactTimeMs = gct,
                cadenceStepsPerMin = optimalCadence,
                strideLengthMeters = strideLen,
                ratingColor = feedbackColor
            };
        }

        /// <summary>
        /// Calculates optimal cadence (steps per minute) based on running speed and leg anthropometrics.
        /// </summary>
        public static float CalculateOptimalCadence(float speedMps, float legLengthMeters, bool isSprint)
        {
            float effectiveLeg = Mathf.Clamp(legLengthMeters, 0.75f, 1.25f);
            if (isSprint)
            {
                // Sprinters: 240-270 SPM at peak velocity (10-12 m/s)
                return Mathf.Clamp(180f + (speedMps / 12f) * 85f / (effectiveLeg / 0.95f), 150f, 280f);
            }
            else
            {
                // Middle/Long distance: 180-210 SPM
                return Mathf.Clamp(165f + (speedMps / 7f) * 45f / (effectiveLeg / 0.95f), 150f, 230f);
            }
        }

        /// <summary>
        /// Evaluates tap at runtime and updates state.
        /// </summary>
        public RhythmEvaluation RegisterTap(float tapTimeSec, float idealStrikeTimeSec, float speedMps, float legLengthMeters, bool isSprint)
        {
            _lastEvaluation = EvaluateTap(tapTimeSec, idealStrikeTimeSec, speedMps, legLengthMeters, _perfectStreak, isSprint);
            _perfectStreak = _lastEvaluation.currentPerfectStreak;
            return _lastEvaluation;
        }

        public void ResetStreak()
        {
            _perfectStreak = 0;
            _lastEvaluation = default;
        }
    }
}
