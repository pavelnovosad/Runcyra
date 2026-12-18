using System;
using UnityEngine;

namespace RunCyra.VFX
{
    /// <summary>
    /// AAA Post-Race Madagascar Bourbon Vanilla Vanillin Dermal Director.
    /// Simulates luxurious post-competition neuro-calming and dermal lipid replenishment using wild Madagascar Bourbon Vanilla vanillin and glucovanillin:
    /// Calms cutaneous sensory nerves (+85%), relieves exercise-induced dermal oxidative stress (-65%), and imparts a warm bourbon amber-gold radiance.
    /// </summary>
    public class PostRaceMadagascarVanillaDirector : MonoBehaviour
    {
        [System.Serializable]
        public struct MadagascarVanillaState
        {
            public float sensoryNeuroCalmingBoostPct;  // +85.0%
            public float dermalOxidativeReliefPct;     // +65.0%
            public float bourbonAmberGoldLuster01;     // 0.98
            public bool isVanillaTreatmentActive;
            public string vanillaClinicalSummary;
        }

        /// <summary>
        /// Pure static calculation of Madagascar Vanilla dermal therapy.
        /// </summary>
        public static MadagascarVanillaState EvaluateVanillaTreatment(
            int treatmentMinutes)
        {
            int mins = Mathf.Clamp(treatmentMinutes, 10, 30);
            float neuro = 50.0f + ((mins / 30.0f) * 35.0f);  // Up to +85%
            float oxid = 35.0f + ((mins / 30.0f) * 30.0f);   // Up to +65%
            float luster = 0.75f + ((mins / 30.0f) * 0.23f); // Up to 0.98

            string summary = $"MADAGASCAR BOURBON VANILLA WRAP: {mins} Mins | Neuro-Calming: +{neuro:F0}% | Oxidative Relief: +{oxid:F0}% | Bourbon Sheen: {luster * 100:F0}%";

            return new MadagascarVanillaState
            {
                sensoryNeuroCalmingBoostPct = neuro,
                dermalOxidativeReliefPct = oxid,
                bourbonAmberGoldLuster01 = luster,
                isVanillaTreatmentActive = true,
                vanillaClinicalSummary = summary
            };
        }
    }
}
