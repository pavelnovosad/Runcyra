using System;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// AAA Athletic Hyperbaric 2.0 ATA Oxygen Therapy (HBOT) Chamber Service.
    /// Manages the team's medical hyperbaric facility: 2.0 ATA atmospheric pressure, 100% medical-grade O2,
    /// +300% plasma dissolved oxygen saturation, +40% accelerated micro-vascular tissue healing, and same-day recovery between heats and finals.
    /// </summary>
    public class AthleticHyperbaricOxygenChamberService : MonoBehaviour
    {
        [System.Serializable]
        public struct HyperbaricSessionState
        {
            public float chamberPressureAta;     // 2.0 ATA
            public float plasmaOxygenSaturationPct;// +300.0%
            public float microvascularHealingBoostPct;// +40.0%
            public bool isHbotSessionCompleted;
            public string hbotClinicalLog;
        }

        /// <summary>
        /// Pure static calculation of hyperbaric oxygen recovery and cellular repair.
        /// </summary>
        public static HyperbaricSessionState EvaluateHbotSession(
            int sessionDurationMinutes)
        {
            int mins = Mathf.Clamp(sessionDurationMinutes, 30, 90);
            float plasmaO2 = (mins / 90.0f) * 300.0f;
            float healing = 20.0f + ((mins / 90.0f) * 20.0f); // Up to +40%

            string log = $"HYPERBARIC CHAMBER (2.0 ATA Pure O2): {mins} Mins Session | Plasma O2: +{plasmaO2:F0}% | Tissue Healing: +{healing:F0}%";

            return new HyperbaricSessionState
            {
                chamberPressureAta = 2.0f,
                plasmaOxygenSaturationPct = plasmaO2,
                microvascularHealingBoostPct = healing,
                isHbotSessionCompleted = true,
                hbotClinicalLog = log
            };
        }
    }
}
