using System;
using UnityEngine;

namespace RunCyra.Discipline
{
    /// <summary>
    /// AAA Olympic Race Walking Straight-Knee & Continuous Contact WA TR54 Solver.
    /// Simulates Olympic race walking (20km/35km) biomechanics per World Athletics Technical Rule TR54:
    /// 1. Continuous ground contact (no visible loss of contact to human eye <0.04s flight).
    /// 2. Straight supporting leg locked at knee (180.0° extension) from heel strike to vertical upright stance.
    /// 3. Transverse pelvic rotation drop cadence (~220 steps/min) and red card warning management.
    /// </summary>
    public class RaceWalkingStraightKneeContactSolver : MonoBehaviour
    {
        [System.Serializable]
        public struct RaceWalkingGaitState
        {
            public float kneeExtensionAngleDeg; // 180.0° (straight)
            public float flightPhaseDurationMs; // e.g. 28.0 ms (<40ms legal)
            public float walkingSpeedKmh;       // e.g. 15.20 km/h (sub-1:18:00 20km pace)
            public int redCardWarningsCount;    // 0 to 3 (3 = DQ)
            public bool isGaitFullyLegal;
            public string raceWalkingJudgeReport;
        }

        /// <summary>
        /// Pure static calculation of race walking gait legality per WA TR54.
        /// </summary>
        public static RaceWalkingGaitState EvaluateRaceWalkingGait(
            float kneeAngleDeg = 180.0f,
            float flightDurationMs = 28.0f,
            float cadenceStepsPerMin = 220.0f)
        {
            bool kneeStraight = kneeAngleDeg >= 178.5f;
            bool contactContinuous = flightDurationMs < 40.0f;
            bool legal = kneeStraight && contactContinuous;

            float speed = (cadenceStepsPerMin / 220.0f) * 15.20f;
            int redCards = legal ? 0 : (!kneeStraight && !contactContinuous ? 2 : 1);

            string report = legal
                ? $"RACE WALKING (WA TR54 LEGAL): Straight Knee ({kneeAngleDeg:F1}°) | Flight: {flightDurationMs:F0}ms (<40ms) @ {speed:F2} km/h [ZERO RED CARDS]"
                : $"RACE WALKING INFRACTION: {(kneeStraight ? "" : "[BENT KNEE] ")}{(contactContinuous ? "" : "[LOSS OF CONTACT]")} - Red Card Issued!";

            return new RaceWalkingGaitState
            {
                kneeExtensionAngleDeg = kneeAngleDeg,
                flightPhaseDurationMs = flightDurationMs,
                walkingSpeedKmh = speed,
                redCardWarningsCount = redCards,
                isGaitFullyLegal = legal,
                raceWalkingJudgeReport = report
            };
        }
    }
}
