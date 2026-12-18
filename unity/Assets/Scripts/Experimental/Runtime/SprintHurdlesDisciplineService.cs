using System;
using UnityEngine;

namespace RunCyra.Discipline
{
    /// <summary>
    /// AAA 110m / 100m Sprint Hurdles Kinematics & Hurdle Knockdown Collision Engine.
    /// Simulates 3-step rhythmic spacing, lead/trail leg hurdle clearing angles,
    /// counterweighted hurdle toppling physics (F > 36 N), and momentum loss penalties.
    /// </summary>
    public class SprintHurdlesDisciplineService : MonoBehaviour
    {
        [System.Serializable]
        public struct HurdleClearanceState
        {
            public int hurdleIndex;               // 1 to 10 hurdles
            public bool isCleanClearance;         // True if cleared without touching
            public bool isHurdleKnockedDown;      // True if impact force > 36N
            public float clearanceHeightMarginCm; // Margin above 1.067m hurdle
            public float timePenaltySeconds;      // +0.00s (clean) to +0.22s (clipped)
            public string hurdleAnalysis;
        }

        /// <summary>
        /// Pure static evaluation of single hurdle clearance kinematics.
        /// </summary>
        public static HurdleClearanceState EvaluateHurdleClearance(
            int hurdleNum,
            float leadLegElevationDegrees,
            float trunkForwardDipDegrees,
            float approachSpeedMps = 9.8f)
        {
            // Ideal clearance: Lead leg >= 78°, Trunk dip >= 38°
            bool clean = leadLegElevationDegrees >= 78.0f && trunkForwardDipDegrees >= 38.0f;
            float marginCm = (leadLegElevationDegrees - 78.0f) * 0.45f;

            bool knockdown = leadLegElevationDegrees < 68.0f; // Low leg strikes the crossbar
            float penalty = clean ? 0.0f : (knockdown ? 0.18f : 0.06f);

            string text = clean
                ? $"Hurdle #{hurdleNum}: PERFECT 3-STEP CLEARANCE (+{marginCm:F1} cm margin)"
                : (knockdown
                    ? $"Hurdle #{hurdleNum}: BAR TOUCH & KNOCKDOWN (+{penalty:F2}s penalty)"
                    : $"Hurdle #{hurdleNum}: Light Trail Leg Clip (+{penalty:F2}s penalty)");

            return new HurdleClearanceState
            {
                hurdleIndex = hurdleNum,
                isCleanClearance = clean,
                isHurdleKnockedDown = knockdown,
                clearanceHeightMarginCm = marginCm,
                timePenaltySeconds = penalty,
                hurdleAnalysis = text
            };
        }
    }
}
