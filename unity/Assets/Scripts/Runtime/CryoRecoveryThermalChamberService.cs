using System;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// AAA Athlete Cryotherapy Thermal Chamber & Ice Bath Recovery Hub.
    /// Simulates extreme sub-zero whole-body cryotherapy (-110°C) and ice bath thermal shock,
    /// boosting blood lactate clearance (+45% faster), reducing muscle inflammation, and restoring stamina between heats.
    /// </summary>
    public class CryoRecoveryThermalChamberService : MonoBehaviour
    {
        [System.Serializable]
        public struct CryoTreatmentResult
        {
            public float chamberTemperatureCelsius; // e.g. -110.0°C
            public float sessionDurationSeconds;     // 180s (3 minutes)
            public float postLactateClearanceBonusPct;// +45.0%
            public float inflammationReductionPct;   // -65.0%
            public float restoredStaminaCapacityPct; // +30.0%
            public string cryoMedicalReport;
        }

        /// <summary>
        /// Pure static calculation of cryotherapy treatment benefits.
        /// </summary>
        public static CryoTreatmentResult PerformCryoSession(
            float currentLactateMmol,
            int sessionDurationSeconds = 180,
            float chamberTempC = -110.0f)
        {
            float durationClamped = Mathf.Clamp(sessionDurationSeconds, 60, 240);
            float durationFactor = durationClamped / 180f;

            float lactateBonus = Mathf.Clamp(45.0f * durationFactor, 20f, 60f);
            float inflammationReduction = Mathf.Clamp(65.0f * durationFactor, 30f, 80f);
            float staminaRestored = Mathf.Clamp(30.0f * durationFactor, 15f, 40f);

            string report = $"CRYO CHAMBER ({chamberTempC:F0}°C for {durationClamped:F0}s): Lactate Clearance +{lactateBonus:F1}% | Inflammation -{inflammationReduction:F1}% | Ready for Next Heat!";

            return new CryoTreatmentResult
            {
                chamberTemperatureCelsius = chamberTempC,
                sessionDurationSeconds = durationClamped,
                postLactateClearanceBonusPct = lactateBonus,
                inflammationReductionPct = inflammationReduction,
                restoredStaminaCapacityPct = staminaRestored,
                cryoMedicalReport = report
            };
        }
    }
}
