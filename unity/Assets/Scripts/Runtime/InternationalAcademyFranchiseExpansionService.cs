using System;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// AAA International Academy Franchise Expansion & Talent Feeder Service.
    /// Manages team franchise expansion into global athletics hotbeds (Iten Kenya, Kingston Jamaica, Eugene Oregon):
    /// Direct access to rare 5-star genetic talent recruits (ACTN3 RR gene sprint pipelines) and +30% Club Prestige.
    /// </summary>
    public class InternationalAcademyFranchiseExpansionService : MonoBehaviour
    {
        public enum AcademyBranchLocation
        {
            Iten_Kenya_EnduranceHub,
            Kingston_Jamaica_SprintPowerhouse,
            Eugene_Oregon_TechnicalFieldAcademy
        }

        [System.Serializable]
        public struct AcademyBranchReport
        {
            public AcademyBranchLocation location;
            public int enrolledProspectsCount;    // e.g. 45 athletes
            public float fastTwitchGeneticsBonusPct;// +40% ACTN3 RR frequency
            public float clubPrestigeMultiplier;  // 1.30x (+30%)
            public long annualBranchBudgetEc;     // 75,000 EC
            public string branchOperationalStatus;
        }

        /// <summary>
        /// Pure static evaluation of international academy branch operations and scouting pipelines.
        /// </summary>
        public static AcademyBranchReport EstablishBranch(
            AcademyBranchLocation loc,
            int initialProspects = 30)
        {
            float genetics = loc == AcademyBranchLocation.Kingston_Jamaica_SprintPowerhouse ? 42.0f : 20.0f;
            long budget = initialProspects * 2500;

            string status = $"ACADEMY BRANCH ACTIVE [{loc}]: {initialProspects} Elite Prospects Enrolled | Genetics Pipeline: +{genetics:F0}% | Prestige x1.30";

            return new AcademyBranchReport
            {
                location = loc,
                enrolledProspectsCount = initialProspects,
                fastTwitchGeneticsBonusPct = genetics,
                clubPrestigeMultiplier = 1.30f,
                annualBranchBudgetEc = budget,
                branchOperationalStatus = status
            };
        }
    }
}
