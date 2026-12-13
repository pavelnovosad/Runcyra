using System;
using UnityEngine;

namespace RunCyra.VFX
{
    /// <summary>
    /// AAA Post-Race Red Ginseng Ginsenosides & Pitaya Betalains Dermal Director.
    /// Simulates Eastern botanical microcirculatory and antioxidant skin recovery using fermented Red Ginseng (Rg3/Rb1) and Red Pitaya (dragon fruit betalains):
    /// Stimulates transdermal microvascular capillary reperfusion (+85%), reverses lactic acidosis tissue stress (-65%), and provides an imperial ruby satin glow.
    /// </summary>
    public class PostRaceHimalayanRedGinsengPitayaDirector : MonoBehaviour
    {
        [System.Serializable]
        public struct RedGinsengPitayaState
        {
            public float microvascularReperfusionBoostPct;// +85.0%
            public float lacticAcidosisDefensePct;        // +65.0%
            public float imperialRubySatinLuster01;       // 0.98
            public bool isGinsengTreatmentActive;
            public string ginsengClinicalSummary;
        }

        /// <summary>
        /// Pure static calculation of Red Ginseng and Pitaya dermal therapy.
        /// </summary>
        public static RedGinsengPitayaState EvaluateGinsengTreatment(
            int treatmentMinutes)
        {
            int mins = Mathf.Clamp(treatmentMinutes, 10, 30);
            float rep = 50.0f + ((mins / 30.0f) * 35.0f);   // Up to +85%
            float acid = 35.0f + ((mins / 30.0f) * 30.0f);  // Up to +65%
            float luster = 0.75f + ((mins / 30.0f) * 0.23f);// Up to 0.98

            string summary = $"RED GINSENG & PITAYA WRAP: {mins} Mins | Capillary Reperfusion: +{rep:F0}% | Acidosis Defense: +{acid:F0}% | Ruby Sheen: {luster * 100:F0}%";

            return new RedGinsengPitayaState
            {
                microvascularReperfusionBoostPct = rep,
                lacticAcidosisDefensePct = acid,
                imperialRubySatinLuster01 = luster,
                isGinsengTreatmentActive = true,
                ginsengClinicalSummary = summary
            };
        }
    }
}
