using System;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// AAA Athletic Full-Body Photobiomodulation 660nm/850nm Red-Light Bed Service.
    /// Manages the team's clinical whole-body LED photobiomodulation beds (660nm visible red + 850nm near-infrared, 100 mW/cm2):
    /// Mitochondrial cytochrome c oxidase photo-activation, +45% cellular ATP synthesis acceleration, and -40% systemic inflammatory cytokine reduction.
    /// </summary>
    public class AthleticFullBodyRedLightBedService : MonoBehaviour
    {
        [System.Serializable]
        public struct RedLightBedState
        {
            public float opticalIrradianceMwCm2; // 100.0 mW/cm2
            public float cellularAtpBoostPct;    // +45.0%
            public float inflammationReductionPct;// -40.0%
            public bool isPhotobiomodulationActive;
            public string redLightBedClinicalReport;
        }

        /// <summary>
        /// Pure static calculation of full-body red-light bed phototherapy.
        /// </summary>
        public static RedLightBedState EvaluateRedLightSession(
            int sessionDurationMinutes)
        {
            int mins = Mathf.Clamp(sessionDurationMinutes, 10, 30);
            float atp = 20.0f + ((mins / 30.0f) * 25.0f);   // Up to +45%
            float infl = 15.0f + ((mins / 30.0f) * 25.0f);  // Up to -40%

            string report = $"RED-LIGHT BED (660nm/850nm • 100 mW/cm2): {mins} Mins Phototherapy | ATP Synthesis: +{atp:F0}% | Cytokine Inflammation: -{infl:F0}%";

            return new RedLightBedState
            {
                opticalIrradianceMwCm2 = 100.0f,
                cellularAtpBoostPct = atp,
                inflammationReductionPct = infl,
                isPhotobiomodulationActive = true,
                redLightBedClinicalReport = report
            };
        }
    }
}
