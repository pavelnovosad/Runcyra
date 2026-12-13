using System;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// AAA Athletic High-Intensity Focused Electromagnetic (HI-EMT 2.5 Tesla) Muscle Service.
    /// Manages clinical High-Intensity Focused Electromagnetic stimulation (2.5 Tesla magnetic flux):
    /// Induces 20,000 supramaximal muscle contractions in 30 minutes, increases core myofibril density (+30%), and strengthens sprint pelvic stability.
    /// </summary>
    public class AthleticHighIntensityElectromagneticMuscleService : MonoBehaviour
    {
        [System.Serializable]
        public struct HiemtMuscleState
        {
            public float magneticFluxDensityTesla;// 2.5 Tesla
            public int supramaximalContractionsCount;// 20,000 contractions
            public float coreMyofibrillarDensityBoostPct;// +30.0%
            public bool isHiemtProtocolCompleted;
            public string hiemtClinicalReport;
        }

        /// <summary>
        /// Pure static calculation of HI-EMT magnetic muscle therapy.
        /// </summary>
        public static HiemtMuscleState EvaluateHiemtSession(
            int sessionMinutes)
        {
            int mins = Mathf.Clamp(sessionMinutes, 15, 30);
            int contractions = (int)((mins / 30.0f) * 20000);
            float density = 15.0f + ((mins / 30.0f) * 15.0f); // Up to +30%

            string report = $"HI-EMT 2.5T CLINIC: {mins} Mins | {contractions:N0} Supramaximal Contractions | Core Myofibril Density: +{density:F0}%";

            return new HiemtMuscleState
            {
                magneticFluxDensityTesla = 2.5f,
                supramaximalContractionsCount = contractions,
                coreMyofibrillarDensityBoostPct = density,
                isHiemtProtocolCompleted = true,
                hiemtClinicalReport = report
            };
        }
    }
}
