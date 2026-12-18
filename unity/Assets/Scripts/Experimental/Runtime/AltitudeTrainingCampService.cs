using System;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// AAA High-Altitude Training & Hypoxic Physiology Solver.
    /// Simulates camp deployments to world-famous athletic hubs (Iten/Kenya, St. Moritz/Switzerland, Font Romeu/France),
    /// hypoxic acclimatization stress, red blood cell count surges, VO2 Max increases (+12% to +18%),
    /// and overtraining burnout risk management.
    /// </summary>
    public class AltitudeTrainingCampService : MonoBehaviour
    {
        public enum AltitudeCampLocation
        {
            ItenKenya2400m,      // "Home of Champions" — highest aerobic boost
            StMoritzSwiss1850m,  // Alpine luxury & rapid muscular recovery
            FontRomeuFrance1800m // European altitude classic (balanced track & gym)
        }

        [System.Serializable]
        public struct AltitudeCampResult
        {
            public AltitudeCampLocation location;
            public int campDurationWeeks;         // 1 to 4 weeks
            public float vo2MaxIncreasePct;      // +8% to +18%
            public float redBloodCellSurgePct;   // +3% to +6% hematocrit boost
            public float staminaDrainDiscountPct;// In-game stamina lasts longer
            public bool isOvertrained;           // True if athlete pushed beyond recovery capacity
            public float recoveryCostEnergy;
            public string campSummary;
        }

        /// <summary>
        /// Pure static calculation of altitude training adaptation based on location and intensity.
        /// </summary>
        public static AltitudeCampResult ExecuteCamp(
            AltitudeCampLocation location,
            int durationWeeks,
            float trainingIntensity01,
            float baseAthleteStamina)
        {
            int weeks = Mathf.Clamp(durationWeeks, 1, 4);
            float intensity = Mathf.Clamp01(trainingIntensity01);

            float altitudeFactor = location switch
            {
                AltitudeCampLocation.ItenKenya2400m => 1.35f,
                AltitudeCampLocation.StMoritzSwiss1850m => 1.15f,
                AltitudeCampLocation.FontRomeuFrance1800m => 1.10f,
                _ => 1.0f
            };

            // VO2 Max gain: 3.5% per week scaled by altitude and intensity
            float vo2Gain = (weeks * 3.5f * altitudeFactor * (0.6f + 0.4f * intensity));
            vo2Gain = Mathf.Clamp(vo2Gain, 4.0f, 18.5f);

            // Red blood cell increase
            float rbcGain = (weeks * 1.2f * altitudeFactor);

            // Stamina discount in races
            float staminaDiscount = Mathf.Clamp(vo2Gain * 0.85f, 0f, 15f);

            // Overtraining occurs if intensity is high (>0.85) in long camps without adequate stamina base
            bool overtrained = (intensity > 0.85f && weeks >= 3 && baseAthleteStamina < 55f);
            if (overtrained)
            {
                vo2Gain *= 0.65f; // Diminished returns from exhaustion
            }

            string summary = overtrained
                ? $"Altitude Camp Completed: +{vo2Gain:F1}% VO2 Max (Warning: Mild Overtraining Detected)"
                : $"Altitude Camp Successful: +{vo2Gain:F1}% VO2 Max | +{rbcGain:F1}% RBC Oxygen Capacity";

            return new AltitudeCampResult
            {
                location = location,
                campDurationWeeks = weeks,
                vo2MaxIncreasePct = vo2Gain,
                redBloodCellSurgePct = rbcGain,
                staminaDrainDiscountPct = staminaDiscount,
                isOvertrained = overtrained,
                recoveryCostEnergy = weeks * 15f * intensity,
                campSummary = summary
            };
        }
    }
}
