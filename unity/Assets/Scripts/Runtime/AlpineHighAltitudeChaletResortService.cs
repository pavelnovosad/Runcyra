using System;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// AAA Alpine High-Altitude Chalet & Hypoxic Luxury Recovery Resort Service.
    /// Simulates private alpine estates in St. Moritz (1,822m) and Font-Romeu (1,850m):
    /// Hypoxic sleep chambers (simulates 2,800m), private Finnish sauna/cold plunges, and +15% VO2 max endurance priming.
    /// </summary>
    public class AlpineHighAltitudeChaletResortService : MonoBehaviour
    {
        public enum AlpineResortLocation
        {
            StMoritz_Switzerland_1822m,
            FontRomeu_Pyrenees_1850m,
            Flagstaff_Arizona_2130m
        }

        [System.Serializable]
        public struct AlpineChaletStayReport
        {
            public AlpineResortLocation location;
            public int stayDurationDays;
            public float vo2MaxEnduranceBoostPct; // +8% to +18%
            public float naturalHematocritGainPct;// +5% to +12%
            public float muscularFatigueReset01;  // 0.00 (Fully restored)
            public long totalChaletRentalCostEc;
            public string resortRecoveryManifest;
        }

        /// <summary>
        /// Pure static calculation of alpine chalet high-altitude training camp benefits.
        /// </summary>
        public static AlpineChaletStayReport BookAlpineChaletStay(
            AlpineResortLocation loc,
            int days = 14)
        {
            float vo2Boost = Mathf.Clamp(days * 1.15f, 6.0f, 18.0f);
            float hematocrit = Mathf.Clamp(days * 0.75f, 4.0f, 12.0f);
            long cost = days * 3500;

            string manifest = $"ALPINE RESORT [{loc}]: {days} Days Altitude Priming | VO2 Max: +{vo2Boost:F1}% | Hematocrit: +{hematocrit:F1}% | Full Physical Reset";

            return new AlpineChaletStayReport
            {
                location = loc,
                stayDurationDays = days,
                vo2MaxEnduranceBoostPct = vo2Boost,
                naturalHematocritGainPct = hematocrit,
                muscularFatigueReset01 = 0.0f,
                totalChaletRentalCostEc = cost,
                resortRecoveryManifest = manifest
            };
        }
    }
}
