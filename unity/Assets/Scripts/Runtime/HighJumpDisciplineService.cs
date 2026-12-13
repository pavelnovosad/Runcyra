using System;
using System.Collections.Generic;
using UnityEngine;

namespace RunCyra.Stadium
{
    /// <summary>
    /// AAA High Jump Discipline & Fosbury Flop Physics Engine.
    /// Simulates the curved J-approach run, takeoff plant conversion (horizontal to vertical velocity),
    /// back arching clearance, calf kick timing, crossbar contact collision, and official 3-attempt competition progression.
    /// </summary>
    public class HighJumpDisciplineService : MonoBehaviour
    {
        [System.Serializable]
        public struct HighJumpAttemptResult
        {
            public float targetHeightMeters;   // e.g. 2.15m, 2.20m, 2.45m (WR)
            public int attemptNumber;          // 1, 2, or 3
            public bool isCleared;             // True if crossbar stayed on
            public bool isCrossbarTouched;     // True if grazed bar (vibration)
            public float clearanceMarginCm;    // Distance between athlete body and bar (+ is clean, - is knock)
            public float peakHeightAchieved;   // Maximum height reached by athlete center of mass
            public float takeoffSpeedMps;      // Speed at takeoff plant (7.0 - 8.5 m/s)
            public float takeoffAngleDeg;      // 45-55 deg
            public float archQuality01;        // Back arch timing (0.0 to 1.0)
            public float calfKickQuality01;    // Leg clearance timing (0.0 to 1.0)
            public string attemptSummary;      // "O", "X", or "XXO"
        }

        [System.Serializable]
        public struct CompetitionHeightState
        {
            public float currentHeight;
            public int failedAttemptsAtCurrentHeight;
            public bool isEliminated;
            public float bestClearedHeight;
            public List<string> scorecard;     // e.g. ["2.10: O", "2.15: XO", "2.20: XXO"]
        }

        // ── Constants ────────────────────────────────────────────────────────
        public const float MenWRHeightMeters   = 2.45f; // Javier Sotomayor (1993)
        public const float WomenWRHeightMeters = 2.10f; // Yaroslava Mahuchikh (2024)
        public const float StandardHeightIncrementMeters = 0.04f; // 4cm per round
        public const int MaxAttemptsPerHeight = 3;

        [Header("Live High Jump Competition")]
        [SerializeField] private CompetitionHeightState _competitionState;

        public CompetitionHeightState CompetitionState => _competitionState;

        /// <summary>
        /// Pure static physics calculation of Fosbury Flop jump attempt.
        /// </summary>
        public static HighJumpAttemptResult CalculateJumpAttempt(
            float targetHeightMeters,
            int attemptNumber,
            float approachSpeedMps,
            float plantTimingDeltaSec,
            float archTimingDeltaSec,
            float legKickDeltaSec,
            float athleteVerticalLeapBonus = 0f)
        {
            // Approach efficiency (ideal 7.5 - 8.2 m/s)
            float speedQuality = 1.0f - Mathf.Clamp01(Mathf.Abs(approachSpeedMps - 7.8f) / 3.0f);
            
            // Takeoff plant precision (timing relative to takeoff mark)
            float plantQuality = 1.0f - Mathf.Clamp01(Mathf.Abs(plantTimingDeltaSec) / 0.12f);

            // Back arching timing (sweet spot ±60ms)
            float archQuality = 1.0f - Mathf.Clamp01(Mathf.Abs(archTimingDeltaSec) / 0.08f);

            // Calf kick timing (prevent heels knocking bar)
            float kickQuality = 1.0f - Mathf.Clamp01(Mathf.Abs(legKickDeltaSec) / 0.08f);

            // Physical vertical height model: h = h_com_takeoff + (v_y^2 / 2g) + arch_bonus
            float vertVelocity = (approachSpeedMps * 0.72f * (0.6f + 0.4f * plantQuality)) + athleteVerticalLeapBonus;
            float flightPeakCom = 1.15f + ((vertVelocity * vertVelocity) / (2f * 9.81f));

            // Fosbury flop arch bonus: Center of Mass can actually pass UNDER the bar while body arches over it!
            float flopBonusMeters = 0.18f * archQuality + 0.12f * kickQuality;
            float maxEffectiveHeight = flightPeakCom + flopBonusMeters;

            float marginMeters = maxEffectiveHeight - targetHeightMeters;
            float marginCm = marginMeters * 100f;

            bool isCleared = marginCm >= 0f;
            bool isTouched = marginCm >= -3.0f && marginCm < 5.0f; // Bar wobble zone

            string summary = isCleared ? "O" : "X";

            return new HighJumpAttemptResult
            {
                targetHeightMeters = targetHeightMeters,
                attemptNumber = attemptNumber,
                isCleared = isCleared,
                isCrossbarTouched = isTouched,
                clearanceMarginCm = marginCm,
                peakHeightAchieved = maxEffectiveHeight,
                takeoffSpeedMps = approachSpeedMps,
                takeoffAngleDeg = 48f + (plantQuality * 6f),
                archQuality01 = archQuality,
                calfKickQuality01 = kickQuality,
                attemptSummary = summary
            };
        }

        /// <summary>
        /// Starts a new competition starting from an entry height.
        /// </summary>
        public void StartCompetition(float entryHeightMeters = 1.95f)
        {
            _competitionState = new CompetitionHeightState
            {
                currentHeight = entryHeightMeters,
                failedAttemptsAtCurrentHeight = 0,
                isEliminated = false,
                bestClearedHeight = 0f,
                scorecard = new List<string>()
            };
        }

        /// <summary>
        /// Records an attempt and updates competition state (advances height on clear, or tracks 3 fouls).
        /// </summary>
        public void RecordAttempt(HighJumpAttemptResult attempt)
        {
            if (attempt.isCleared)
            {
                _competitionState.bestClearedHeight = _competitionState.currentHeight;
                _competitionState.scorecard.Add($"{_competitionState.currentHeight:F2}m: Cleared (Attempt {attempt.attemptNumber})");
                _competitionState.currentHeight += StandardHeightIncrementMeters;
                _competitionState.failedAttemptsAtCurrentHeight = 0;
            }
            else
            {
                _competitionState.failedAttemptsAtCurrentHeight++;
                if (_competitionState.failedAttemptsAtCurrentHeight >= MaxAttemptsPerHeight)
                {
                    _competitionState.isEliminated = true;
                    _competitionState.scorecard.Add($"{_competitionState.currentHeight:F2}m: XXX (Eliminated)");
                }
            }
        }
    }
}
