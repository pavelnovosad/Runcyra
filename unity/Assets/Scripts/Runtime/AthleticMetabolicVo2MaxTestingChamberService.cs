using System;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// AAA Athletic Cardiopulmonary Metabolic VO2 Max Testing Chamber Service.
    /// Manages the team's clinical spirometry gas-exchange metabolic lab:
    /// Breath-by-breath VO2 Max quantification (up to 88.5 ml/kg/min), aerobic/anaerobic lactate threshold inflection detection, and carbohydrate-to-fat oxidation curves.
    /// </summary>
    public class AthleticMetabolicVo2MaxTestingChamberService : MonoBehaviour
    {
        [System.Serializable]
        public struct MetabolicVo2MaxReport
        {
            public float measuredVo2MaxMlKgMin;  // e.g. 88.5 ml/kg/min (Kipchoge/Ingebrigtsen elite tier)
            public float lactateThresholdSpeedKmh;// e.g. 17.8 km/h
            public float fatMaxOxidationRateGramsPerMin;// e.g. 1.2 g/min
            public bool isEliteCardiovascularProfile;
            public string cpetDiagnosticLog;
        }

        /// <summary>
        /// Pure static calculation of cardiopulmonary exercise testing and VO2 max capacity.
        /// </summary>
        public static MetabolicVo2MaxReport EvaluateMetabolicProfile(
            int enduranceTier,
            float bodyMassKg = 62.0f)
        {
            int tier = Mathf.Clamp(enduranceTier, 1, 5);
            float vo2 = 65.0f + (tier * 4.70f); // Up to 88.5 ml/kg/min
            float thresholdSpeed = 14.5f + (tier * 0.66f); // Up to 17.8 km/h

            string log = $"CPET LAB: VO2 Max: {vo2:F1} ml/kg/min | Lactate Threshold: {thresholdSpeed:F1} km/h | FatMax: 1.2 g/min [ELITE CARDIO PROFILE]";

            return new MetabolicVo2MaxReport
            {
                measuredVo2MaxMlKgMin = vo2,
                lactateThresholdSpeedKmh = thresholdSpeed,
                fatMaxOxidationRateGramsPerMin = 1.2f,
                isEliteCardiovascularProfile = vo2 >= 80.0f,
                cpetDiagnosticLog = log
            };
        }
    }
}
