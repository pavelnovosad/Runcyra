using System;
using UnityEngine;

namespace RunCyra.Discipline
{
    /// <summary>
    /// AAA Unified Dual-Factor Performance Master Solver (Athlete Stats + Equipment × Real-Time Player Skill).
    /// Core game equation:
    /// Final Performance = F(Athlete Base Stats + Equipment Tier + Bio-hacks) × Q(Player Reaction + Rhythm + Angle + Energy Management).
    /// Guarantees that upgraded athletes have higher potential ceiling, but player in-game execution determines if they achieve 100% of that potential or foul/slow down.
    /// </summary>
    public class UnifiedDualFactorPerformanceMasterSolver : MonoBehaviour
    {
        public enum DisciplineCategory
        {
            Sprint100m,
            Hurdles110m,
            LongJump,
            JavelinThrow,
            Distance1500m
        }

        [System.Serializable]
        public struct DualPerformanceResult
        {
            public DisciplineCategory category;
            public float finalMetricResult;       // Seconds (for track) or Meters (for field)
            public float athletePotentialCeiling; // Max possible with stats & shoes
            public float playerExecutionEfficiencyPct; // 0.0% to 100.0%
            public bool isPersonalBest;
            public bool isFoulOrDisqualified;
            public string performanceBreakdown;
        }

        /// <summary>
        /// Pure static calculation of dual-factor performance across all discipline categories.
        /// </summary>
        public static DualPerformanceResult CalculateDualPerformance(
            DisciplineCategory category,
            float athleteStat0To100,
            int equipmentTier1To6,
            float playerExecutionScore01,
            bool isFoul = false)
        {
            if (isFoul)
            {
                return new DualPerformanceResult
                {
                    category = category,
                    finalMetricResult = 0.0f,
                    athletePotentialCeiling = 0.0f,
                    playerExecutionEfficiencyPct = 0.0f,
                    isPersonalBest = false,
                    isFoulOrDisqualified = true,
                    performanceBreakdown = $"FOUL / DQ in {category}: Foot faulted line or false started."
                };
            }

            float stat = Mathf.Clamp(athleteStat0To100, 10.0f, 100.0f);
            int equip = Mathf.Clamp(equipmentTier1To6, 1, 6);
            float skill = Mathf.Clamp(playerExecutionScore01, 0.40f, 1.0f);

            float result = 0.0f;
            float ceiling = 0.0f;
            string breakdown = "";

            switch (category)
            {
                case DisciplineCategory.Sprint100m:
                    // Ceiling: 11.50s (Stat 10) down to 9.58s (Stat 100 + Tier 6)
                    ceiling = 11.50f - ((stat / 100.0f) * 1.60f) - (equip * 0.053f);
                    ceiling = Mathf.Clamp(ceiling, 9.58f, 12.0f);
                    // Actual: If skill is 1.0 -> ceiling. If skill is 0.70 -> slower by up to +0.8s
                    result = ceiling + ((1.0f - skill) * 1.20f);
                    breakdown = $"100m SPRINT: {result:F2}s (Potential: {ceiling:F2}s | Skill Exec: {skill * 100:F0}%)";
                    break;

                case DisciplineCategory.Hurdles110m:
                    ceiling = 14.50f - ((stat / 100.0f) * 1.45f) - (equip * 0.045f);
                    ceiling = Mathf.Clamp(ceiling, 12.80f, 15.0f);
                    result = ceiling + ((1.0f - skill) * 1.50f);
                    breakdown = $"110m HURDLES: {result:F2}s (Potential: {ceiling:F2}s | Hurdle Clearance: {skill * 100:F0}%)";
                    break;

                case DisciplineCategory.LongJump:
                    // Ceiling: 6.50m (Stat 10) up to 8.95m (Stat 100 + Tier 6)
                    ceiling = 6.20f + ((stat / 100.0f) * 2.30f) + (equip * 0.075f);
                    ceiling = Mathf.Clamp(ceiling, 6.20f, 8.95f);
                    result = ceiling * skill;
                    breakdown = $"LONG JUMP: {result:F2}m (Potential: {ceiling:F2}m | Takeoff Vector: {skill * 100:F0}%)";
                    break;

                case DisciplineCategory.JavelinThrow:
                    // Ceiling: 65m up to 98.48m (Zelezny WR)
                    ceiling = 60.0f + ((stat / 100.0f) * 32.0f) + (equip * 1.08f);
                    ceiling = Mathf.Clamp(ceiling, 60.0f, 98.48f);
                    result = ceiling * skill;
                    breakdown = $"JAVELIN THROW: {result:F2}m (Potential: {ceiling:F2}m | Release Angle: {skill * 100:F0}%)";
                    break;

                case DisciplineCategory.Distance1500m:
                    ceiling = 240.0f - ((stat / 100.0f) * 28.0f) - (equip * 1.0f);
                    ceiling = Mathf.Clamp(ceiling, 206.00f, 250.0f);
                    result = ceiling + ((1.0f - skill) * 8.0f);
                    breakdown = $"1500m RUN: {result / 60f:F0}:{result % 60f:00.00} (Potential: {ceiling / 60f:F0}:{ceiling % 60f:00.00} | Energy Pace: {skill * 100:F0}%)";
                    break;
            }

            return new DualPerformanceResult
            {
                category = category,
                finalMetricResult = result,
                athletePotentialCeiling = ceiling,
                playerExecutionEfficiencyPct = skill * 100.0f,
                isPersonalBest = skill >= 0.98f && stat >= 95.0f,
                isFoulOrDisqualified = false,
                performanceBreakdown = breakdown
            };
        }
    }
}
