using System;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// AAA Champion Cryo-Biomechanics High-Performance Research Center Service.
    /// Manages the athlete's Olympic sports science institute: -140°C whole-body liquid nitrogen cryo chambers,
    /// 3D instrumented force-plate treadmills, +35% recovery acceleration, and -40% soft tissue injury risk reduction.
    /// </summary>
    public class ChampionCryoBiomechanicsResearchCenterService : MonoBehaviour
    {
        [System.Serializable]
        public struct ResearchCenterState
        {
            public string facilityName;          // "Cyra Human Biomechanics & Cryo Lab"
            public float cryoChamberTemperatureC;// -140.0°C
            public float recoveryAccelerationBonusPct;// +35.0%
            public float injuryRiskReductionPct; // -40.0%
            public bool isForceTreadmillActive;
            public string facilityOperationalLog;
        }

        /// <summary>
        /// Pure static evaluation of research center operations and athletic recovery boosts.
        /// </summary>
        public static ResearchCenterState EvaluateResearchFacility(
            int facilityUpgradeLevel)
        {
            int level = Mathf.Clamp(facilityUpgradeLevel, 1, 5);
            float recovery = 15.0f + (level * 4.0f); // Up to +35%
            float injuryReduction = 20.0f + (level * 4.0f); // Up to -40%

            string log = $"RESEARCH CENTER [Tier {level}]: -140°C Liquid Nitrogen Cryo | Recovery: +{recovery:F0}% | Injury Risk: -{injuryReduction:F0}%";

            return new ResearchCenterState
            {
                facilityName = "Cyra Human Biomechanics & Cryogenic Research Institute",
                cryoChamberTemperatureC = -140.0f,
                recoveryAccelerationBonusPct = recovery,
                injuryRiskReductionPct = injuryReduction,
                isForceTreadmillActive = true,
                facilityOperationalLog = log
            };
        }
    }
}
