using System;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// AAA Athletic Deep Fascial Electrostatic Oscillation (8-250 Hz) Resonance Service.
    /// Manages clinical deep tissue electrostatic oscillation therapy penetrating 8cm into myofascial planes:
    /// Mobilizes interstitial fluid stagnation, accelerates lymphatic micro-clearance (-60% tissue edema), and dissolves intense DOMS soreness.
    /// </summary>
    public class AthleticDeepFascialOscillationResonanceService : MonoBehaviour
    {
        [System.Serializable]
        public struct FascialOscillationState
        {
            public float oscillationFrequencyHz;  // 8.0 Hz - 250.0 Hz
            public float interstitialEdemaDrainageBoostPct;// +60.0%
            public float domsSorenessReliefPct;   // +65.0%
            public bool isOscillationActive;
            public string fascialClinicalReport;
        }

        /// <summary>
        /// Pure static calculation of deep fascial electrostatic oscillation.
        /// </summary>
        public static FascialOscillationState EvaluateFascialOscillation(
            int sessionDurationMinutes,
            float frequencyHz = 120.0f)
        {
            int mins = Mathf.Clamp(sessionDurationMinutes, 10, 30);
            float edema = 30.0f + ((mins / 30.0f) * 30.0f);   // Up to +60%
            float doms = 35.0f + ((mins / 30.0f) * 30.0f);    // Up to +65%

            string report = $"DEEP OSCILLATION CLINIC ({frequencyHz:F0} Hz Electrostatic): {mins} Mins | Lymphatic Drainage: +{edema:F0}% | DOMS Relief: +{doms:F0}%";

            return new FascialOscillationState
            {
                oscillationFrequencyHz = frequencyHz,
                interstitialEdemaDrainageBoostPct = edema,
                domsSorenessReliefPct = doms,
                isOscillationActive = true,
                fascialClinicalReport = report
            };
        }
    }
}
