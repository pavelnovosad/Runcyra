using System;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// AAA Athletic Focused Extracorporeal Shockwave (ESWT) Fascia Repair Service.
    /// Manages the team's medical focused extracorporeal shockwave therapy (0.25 mJ/mm2 energy flux density, 4000 acoustic pulses):
    /// Micro-vascular neo-angiogenesis in the plantar fascia & Achilles tendon insertion, +45% collagen type I synthesis, and rapid chronic pain relief.
    /// </summary>
    public class AthleticExtracorporealShockwaveFasciaService : MonoBehaviour
    {
        [System.Serializable]
        public struct ShockwaveTherapyState
        {
            public float energyFluxDensityMjMm2; // 0.25 mJ/mm2
            public int acousticPulseCount;       // 4000 pulses
            public float collagenSynthesisBoostPct;// +45.0%
            public float tendonMicroHealingPct;  // +60.0%
            public bool isShockwaveSessionCompleted;
            public string shockwaveClinicalReport;
        }

        /// <summary>
        /// Pure static calculation of focused shockwave therapy efficacy.
        /// </summary>
        public static ShockwaveTherapyState EvaluateShockwaveSession(
            int pulseCount = 4000)
        {
            int pulses = Mathf.Clamp(pulseCount, 1000, 4000);
            float collagen = 20.0f + ((pulses / 4000.0f) * 25.0f); // Up to +45%
            float healing = 25.0f + ((pulses / 4000.0f) * 35.0f);  // Up to +60%

            string report = $"FOCUSED SHOCKWAVE (0.25 mJ/mm2): {pulses} Acoustic Pulses | Collagen Synthesis: +{collagen:F0}% | Tendon Healing: +{healing:F0}%";

            return new ShockwaveTherapyState
            {
                energyFluxDensityMjMm2 = 0.25f,
                acousticPulseCount = pulses,
                collagenSynthesisBoostPct = collagen,
                tendonMicroHealingPct = healing,
                isShockwaveSessionCompleted = true,
                shockwaveClinicalReport = report
            };
        }
    }
}
