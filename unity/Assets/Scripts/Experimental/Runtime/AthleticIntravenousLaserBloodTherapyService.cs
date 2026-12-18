using System;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// AAA Athletic Low-Level Laser Blood Irradiation (LLLI) Micro-Circulation Service.
    /// Manages clinical intravenous and transcutaneous low-level laser therapy (632nm red / 532nm green coherent laser):
    /// Improves red blood cell deformability, enhances micro-capillary tissue perfusion (+25%), and accelerates metabolic byproduct clearance (-40% recovery time).
    /// </summary>
    public class AthleticIntravenousLaserBloodTherapyService : MonoBehaviour
    {
        [System.Serializable]
        public struct LaserBloodTherapyState
        {
            public float laserWavelengthNm;      // 632.0 nm (Red)
            public float microCapillaryPerfusionBoostPct;// +25.0%
            public float systemicRecoveryTimeReductionPct;// -40.0%
            public bool isLaserTherapyActive;
            public string laserTherapyReport;
        }

        /// <summary>
        /// Pure static calculation of low-level laser blood therapy.
        /// </summary>
        public static LaserBloodTherapyState EvaluateLaserSession(
            int sessionDurationMinutes)
        {
            int mins = Mathf.Clamp(sessionDurationMinutes, 15, 45);
            float perfusion = 10.0f + ((mins / 45.0f) * 15.0f); // Up to +25%
            float recovery = 20.0f + ((mins / 45.0f) * 20.0f);  // Up to -40%

            string report = $"LLLI LASER BLOOD CLINIC (632nm Coherent): {mins} Mins | Capillary Perfusion: +{perfusion:F0}% | Recovery Acceleration: -{recovery:F0}% Time";

            return new LaserBloodTherapyState
            {
                laserWavelengthNm = 632.0f,
                microCapillaryPerfusionBoostPct = perfusion,
                systemicRecoveryTimeReductionPct = recovery,
                isLaserTherapyActive = true,
                laserTherapyReport = report
            };
        }
    }
}
