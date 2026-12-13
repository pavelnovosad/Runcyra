using System;
using UnityEngine;

namespace RunCyra
{
    /// <summary>
    /// Olympic Mixed 4x400m Relay Tactical Order & Handover Collision Solver.
    /// Simulates World Athletics Rule TR24.20 & TR24.3 for mixed gender relays:
    /// - 4x400m Mixed consists of 2 men and 2 women (Standard order: M - W - M - W or tactical alternative).
    /// - Leg 1 runs entirely in lanes with staggered start.
    /// - Leg 2 runs in lanes until the 100m breakline mark on the back straight, then cuts into Lane 1.
    /// - Leg 3 & 4 waiting positions: determined at the 200m mark of the incoming lap (inside to outside).
    /// - Computes baton exchange latency, passing traffic congestion index, and cross-lane collision hazard.
    /// </summary>
    public static class MixedRelayTacticalMatrixEngine
    {
        public enum RunnerGender
        {
            Male,
            Female
        }

        [Serializable]
        public struct MixedLegPlan
        {
            public int legNumber;             // 1, 2, 3, or 4
            public RunnerGender gender;
            public float base400mSec;         // Individual flat 400m ability
            public float splitTimeSec;        // Realized rolling split (flying start for legs 2-4)
            public bool isFlyingStart;
        }

        [Serializable]
        public struct MixedRelayRaceResult
        {
            public float totalRelayDurationSec;
            public float[] legSplitsSec;
            public RunnerGender[] legGenders;
            public bool isBreaklineCleanRuleTR24;
            public float breaklinePositionErrorM; // Positive if cut inside too early (< 100m breakline)
            public float handoverCongestionFactor; // 0.0 to 1.0 (traffic clutter in exchange zone)
            public float collisionRiskPercent;
            public bool isDisqualifiedForEarlyBreak;
            public string tacticalDebrief;
        }

        public const float BreaklineDistanceBackStraightM = 100.0f; // Official 400m track breakline
        public const float FlyingStartAdvantageSec = 0.75f;        // Rolling start discount for legs 2, 3, 4

        /// <summary>
        /// Solves a 4-leg Mixed 4x400m Relay race with gender splits, breakline mechanics, and exchange congestion.
        /// </summary>
        public static MixedRelayRaceResult SolveMixedRelay(
            RunnerGender[] runnerOrder,
            float[] individual400mTimes,
            float breaklineCutDistanceM = 100.2f,
            int incomingRankAt200m = 1,
            float batonExchangePrecision = 0.95f)
        {
            if (runnerOrder == null || runnerOrder.Length != 4)
            {
                runnerOrder = new[] { RunnerGender.Male, RunnerGender.Female, RunnerGender.Male, RunnerGender.Female };
            }

            if (individual400mTimes == null || individual400mTimes.Length != 4)
            {
                individual400mTimes = new[] { 44.80f, 49.60f, 44.40f, 49.20f };
            }

            float[] realizedSplits = new float[4];
            float totalDuration = 0f;

            // Leg 1: Block start from lanes
            realizedSplits[0] = Mathf.Max(40.0f, individual400mTimes[0]);
            totalDuration += realizedSplits[0];

            // Legs 2, 3, 4: Flying start minus baton exchange delay
            for (int i = 1; i < 4; i++)
            {
                float baseSplit = individual400mTimes[i] - FlyingStartAdvantageSec;
                float batonLoss = (1.0f - Mathf.Clamp01(batonExchangePrecision)) * 0.65f;
                realizedSplits[i] = Mathf.Max(38.0f, baseSplit + batonLoss);
                totalDuration += realizedSplits[i];
            }

            // Rule TR24.20 Breakline validation (Leg 2 must not cut inside before 100m line)
            float breakDiff = breaklineCutDistanceM - BreaklineDistanceBackStraightM;
            bool breaklineClean = breakDiff >= -0.05f;
            bool dqEarlyBreak = !breaklineClean;

            // Handover congestion: Teams further back in traffic have higher crowding risk
            int trafficRank = Mathf.Clamp(incomingRankAt200m, 1, 8);
            float congestion = Mathf.Clamp01((trafficRank - 1) * 0.12f + (1.0f - batonExchangePrecision) * 0.35f);
            float collisionRisk = congestion * 45.0f; // Max ~45% hazard in heavy pack

            string debrief = $"[MIXED 4x400m TACTICAL BREAKDOWN]\n" +
                             $"Final Time: {FormatRelayTime(totalDuration)} | " +
                             $"Order: {runnerOrder[0]}-{runnerOrder[1]}-{runnerOrder[2]}-{runnerOrder[3]}\n" +
                             $"Splits: L1 ({runnerOrder[0]})={realizedSplits[0]:F2}s | L2 ({runnerOrder[1]})={realizedSplits[1]:F2}s | " +
                             $"L3 ({runnerOrder[2]})={realizedSplits[2]:F2}s | L4 ({runnerOrder[3]})={realizedSplits[3]:F2}s\n" +
                             $"Rule TR24.20 Breakline: {(breaklineClean ? "LEGAL" : "VIOLATION - EARLY BREAK DQ")} (Cut at {breaklineCutDistanceM:F1}m)\n" +
                             $"200m Exchange Traffic Position: Box #{trafficRank} (Congestion: {congestion * 100f:F1}%, Collision Hazard: {collisionRisk:F1}%)";

            return new MixedRelayRaceResult
            {
                totalRelayDurationSec = totalDuration,
                legSplitsSec = realizedSplits,
                legGenders = runnerOrder,
                isBreaklineCleanRuleTR24 = breaklineClean,
                breaklinePositionErrorM = breakDiff < 0 ? -breakDiff : 0f,
                handoverCongestionFactor = congestion,
                collisionRiskPercent = collisionRisk,
                isDisqualifiedForEarlyBreak = dqEarlyBreak,
                tacticalDebrief = debrief
            };
        }

        private static string FormatRelayTime(float seconds)
        {
            int mins = (int)(seconds / 60f);
            float rem = seconds - (mins * 60f);
            return $"{mins}:{rem:00.00}";
        }
    }
}
