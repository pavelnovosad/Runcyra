using System;
using UnityEngine;

namespace RunCyra.Discipline
{
    /// <summary>
    /// AAA 800m / 1500m Middle Distance Break-Line, Pack Tactics & Lane Entrapment Engine.
    /// Simulates the 100m break-line cut-in to Lane 1, elbow jostling contact collisions,
    /// boxed-in entrapment on the inside rail, and final 200m kick surge acceleration.
    /// </summary>
    public class MiddleDistanceBreakLineTacticsService : MonoBehaviour
    {
        [System.Serializable]
        public struct PackTacticalPositionState
        {
            public int assignedLaneAtStart;      // 1 to 8
            public bool hasCrossedBreakLine;     // True after 100m mark
            public int targetPackPositionRank;   // 1st (leading), 2nd-4th (pocket), 5th+ (rear)
            public bool isBoxedInOnInsideRail;   // True if pinned against rail without passing lane
            public float jostlingStaminaDrainPct;// Extra stamina lost due to physical contact
            public float availableKickSurgeSpeedMps;// Velocity boost available for final 200m
            public string tacticalDiagnostic;
        }

        /// <summary>
        /// Pure static calculation of 800m break-line cut-in and pack pocket tactics.
        /// </summary>
        public static PackTacticalPositionState EvaluatePackTactics(
            int startingLane,
            float raceDistanceCoveredMeters,
            bool isAttemptingInsideRailHugging,
            int surroundingRunnersCount)
        {
            bool breakLine = raceDistanceCoveredMeters >= 100.0f;

            // Boxed-in occurs when hugging inside rail with >= 2 adjacent runners blocking the outside
            bool boxedIn = breakLine && isAttemptingInsideRailHugging && surroundingRunnersCount >= 2;

            // Physical contact jostling drain
            float jostleDrain = (surroundingRunnersCount * 3.5f);

            // Final 200m kick surge capacity (600m to 800m)
            float kickSpeed = boxedIn ? 7.8f : 8.65f; // Mps (faster if in clean air)

            string diag = boxedIn
                ? "BOXED-IN ON RAIL: Pinned against inside curb! Passing lane blocked (-0.85 m/s kick penalty)"
                : (breakLine ? "CLEAN AIR IN PACK: Positioned on shoulder of leader with clear kick line." : "IN-LANE FLIGHT: Approaching 100m Break-Line.");

            return new PackTacticalPositionState
            {
                assignedLaneAtStart = startingLane,
                hasCrossedBreakLine = breakLine,
                targetPackPositionRank = boxedIn ? 4 : 2,
                isBoxedInOnInsideRail = boxedIn,
                jostlingStaminaDrainPct = jostleDrain,
                availableKickSurgeSpeedMps = kickSpeed,
                tacticalDiagnostic = diag
            };
        }
    }
}
