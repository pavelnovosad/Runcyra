using System;
using UnityEngine;

namespace RunCyra.VFX
{
    /// <summary>
    /// AAA Post-Race Polynesian Noni Fruit & Hawaiian Kukui Nut Dermal Director.
    /// Simulates Pacific botanical anti-fatigue restorative soothing using Hawaiian Noni fruit extract (proxeronine) and cold-pressed Kukui nut lipid oil:
    /// Stimulates transdermal nitric oxide cellular perfusion (+85%), extinguishes joint/tendon inflammation (-65%), and provides a radiant bronze Hawaiian satin luster.
    /// </summary>
    public class PostRacePolynesianNoniKukuiDirector : MonoBehaviour
    {
        [System.Serializable]
        public struct PolynesianNoniState
        {
            public float cellularPerfusionRecoveryBoostPct;// +85.0%
            public float jointTendonInflammationDropPct;  // +65.0%
            public float pacificBronzeSatinLuster01;      // 0.98
            public bool isNoniTreatmentActive;
            public string noniClinicalSummary;
        }

        /// <summary>
        /// Pure static calculation of Polynesian Noni and Kukui therapy.
        /// </summary>
        public static PolynesianNoniState EvaluateNoniTreatment(
            int treatmentMinutes)
        {
            int mins = Mathf.Clamp(treatmentMinutes, 10, 30);
            float perf = 50.0f + ((mins / 30.0f) * 35.0f);   // Up to +85%
            float infl = 35.0f + ((mins / 30.0f) * 30.0f);   // Up to +65%
            float luster = 0.75f + ((mins / 30.0f) * 0.23f); // Up to 0.98

            string summary = $"POLYNESIAN NONI & KUKUI WRAP: {mins} Mins | Perfusion Boost: +{perf:F0}% | Joint Relief: +{infl:F0}% | Bronze Sheen: {luster * 100:F0}%";

            return new PolynesianNoniState
            {
                cellularPerfusionRecoveryBoostPct = perf,
                jointTendonInflammationDropPct = infl,
                pacificBronzeSatinLuster01 = luster,
                isNoniTreatmentActive = true,
                noniClinicalSummary = summary
            };
        }
    }
}
