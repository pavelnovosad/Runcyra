using System;
using UnityEngine;

namespace RunCyra.Athlete
{
    /// <summary>
    /// AAA Genetic Muscle Biotype & DNA Splicing Solver.
    /// Simulates fast-twitch (ACTN3 R/R sprint gene) vs slow-twitch (ACTN3 X/X endurance gene) fiber distributions,
    /// myostatin (MSTN) muscular hypertrophy scaling, vascularity strain, and tendon elastic energy return.
    /// </summary>
    public class GeneticMuscleBiotypeService : MonoBehaviour
    {
        [System.Serializable]
        public struct GeneticBiotypeProfile
        {
            public int actn3Level;             // 1 (Endurance dominant) to 5 (Pure Sprint Power)
            public int mstnLevel;              // 1 (Lean) to 5 (Heavy Hypertrophy)
            public float fastTwitchRatio01;    // 0.35 (distance) to 0.85 (elite sprinter)
            public float explosivePowerBonus;  // Out-of-blocks burst (1.02x to 1.14x)
            public float topSpeedCeilingBonus; // Maximum velocity multiplier
            public float aerobicEfficiency;    // Stamina conservation on distance events
            public float thighCrossSectionScale;// 3D mesh bulge modifier (1.0 to 1.30)
            public float calfVascularityStrain;// Skin normal map vein bump strength
            public string biotypeArchetypeLabel;// "Fast-Twitch Sprint Monster", "Hybrid Middle-Distance", "Endurance Engine"
        }

        /// <summary>
        /// Pure static calculation of genetic athletic profile from DNA levels.
        /// </summary>
        public static GeneticBiotypeProfile CalculateBiotype(int actn3, int mstn)
        {
            int a = Mathf.Clamp(actn3, 1, 5);
            int m = Mathf.Clamp(mstn, 1, 5);

            // Fast-twitch ratio from 45% up to 85%
            float fastTwitch = 0.45f + ((a - 1) * 0.10f);

            // Explosive power scales with both ACTN3 and MSTN
            float explosive = 1.02f + ((a - 1) * 0.025f) + ((m - 1) * 0.015f);

            // Top speed ceiling
            float topSpeed = 1.00f + ((a - 1) * 0.020f);

            // Aerobic efficiency is higher when ACTN3 is lower (more endurance fibers)
            float aerobic = 1.20f - ((a - 1) * 0.06f);

            // 3D mesh scales
            float thighScale = 1.0f + ((m - 1) * 0.065f);
            float veins = 0.2f + ((m - 1) * 0.20f) + ((a - 1) * 0.10f);

            string label;
            if (a >= 4 && m >= 4) label = "Explosive Sprint Titan";
            else if (a >= 4)      label = "Pure Fast-Twitch Sprinter";
            else if (a <= 2)      label = "High-Aerobic Distance Engine";
            else                  label = "Versatile Combined-Event Hybrid";

            return new GeneticBiotypeProfile
            {
                actn3Level = a,
                mstnLevel = m,
                fastTwitchRatio01 = fastTwitch,
                explosivePowerBonus = explosive,
                topSpeedCeilingBonus = topSpeed,
                aerobicEfficiency = aerobic,
                thighCrossSectionScale = thighScale,
                calfVascularityStrain = Mathf.Clamp01(veins),
                biotypeArchetypeLabel = label
            };
        }
    }
}
