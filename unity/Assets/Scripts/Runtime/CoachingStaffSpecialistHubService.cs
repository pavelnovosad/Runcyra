using System;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// AAA Coaching & Sports Medicine Specialist Staff Management Hub.
    /// Manages elite support staff (Master Sprint Coach, Biomechanical Video Analyst,
    /// Cryo-Physiotherapist, and Sports Nutritionist) providing direct athletic performance bonuses
    /// and team synergy chemistry multipliers.
    /// </summary>
    public class CoachingStaffSpecialistHubService : MonoBehaviour
    {
        public enum SpecialistStaffRole
        {
            MasterSprintCoach,
            BiomechanicalVideoAnalyst,
            CryoPhysiotherapist,
            SportsNutritionist
        }

        [System.Serializable]
        public struct StaffTeamBonusRoster
        {
            public int activeSpecialistsCount;
            public float maxVelocityBonusPct;       // +1.0% to +4.5%
            public float strideEfficiencyBonusPct;  // +1.0% to +5.0%
            public float fatigueRecoveryReductionPct;// -10% to -45%
            public float glycogenStorageBonusPct;   // +2% to +8%
            public float teamSynergyMultiplier;     // 1.00x to 1.35x
            public long totalWeeklySalaryEc;        // in Energy Credits
            public string rosterOverview;
        }

        /// <summary>
        /// Pure static evaluation of coaching staff roster bonuses and synergy.
        /// </summary>
        public static StaffTeamBonusRoster EvaluateStaffRoster(
            bool hasSprintCoach,
            bool hasBiomechanic,
            bool hasPhysiotherapist,
            bool hasNutritionist)
        {
            int count = 0;
            if (hasSprintCoach) count++;
            if (hasBiomechanic) count++;
            if (hasPhysiotherapist) count++;
            if (hasNutritionist) count++;

            // Synergy increases by +8% per additional specialist working together
            float synergy = 1.0f + Mathf.Max(0, (count - 1) * 0.08f);

            float speedBonus = (hasSprintCoach ? 3.2f : 0f) * synergy;
            float strideBonus = (hasBiomechanic ? 4.0f : 0f) * synergy;
            float fatigueRecovery = (hasPhysiotherapist ? 38.0f : 0f) * synergy;
            float glycogenBonus = (hasNutritionist ? 6.0f : 0f) * synergy;

            long salary = (hasSprintCoach ? 4500 : 0) +
                          (hasBiomechanic ? 3800 : 0) +
                          (hasPhysiotherapist ? 3200 : 0) +
                          (hasNutritionist ? 2500 : 0);

            string overview = $"Staff Roster: {count}/4 Specialists | Synergy {synergy:F2}x | Weekly Salary: {salary:N0} EC";

            return new StaffTeamBonusRoster
            {
                activeSpecialistsCount = count,
                maxVelocityBonusPct = speedBonus,
                strideEfficiencyBonusPct = strideBonus,
                fatigueRecoveryReductionPct = fatigueRecovery,
                glycogenStorageBonusPct = glycogenBonus,
                teamSynergyMultiplier = synergy,
                totalWeeklySalaryEc = salary,
                rosterOverview = overview
            };
        }
    }
}
