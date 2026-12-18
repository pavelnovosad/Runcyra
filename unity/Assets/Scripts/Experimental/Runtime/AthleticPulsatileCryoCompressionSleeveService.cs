using System;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// AAA Athletic Pulsatile 6-Chamber Pneumatic Cryo-Compression Sleeve Service.
    /// Manages the team's clinical sequential cryo-compression recovery boots (6-chamber peristaltic 0-100 mmHg gradient + 4°C circulating water):
    /// -50% accelerated blood lactate clearance time, +40% lower-extremity venous return velocity, and profound myofascial tension relief.
    /// </summary>
    public class AthleticPulsatileCryoCompressionSleeveService : MonoBehaviour
    {
        [System.Serializable]
        public struct CryoCompressionState
        {
            public float compressionPressureMmHg;// 80.0 mmHg
            public float lactateClearanceAccelerationPct;// +50.0%
            public float venousReturnBoostPct;   // +40.0%
            public bool isCryoCompressionActive;
            public string cryoCompressionClinicalReport;
        }

        /// <summary>
        /// Pure static calculation of 6-chamber cryo-compression efficacy.
        /// </summary>
        public static CryoCompressionState EvaluateCryoCompression(
            int sessionDurationMinutes)
        {
            int mins = Mathf.Clamp(sessionDurationMinutes, 15, 45);
            float lactate = 25.0f + ((mins / 45.0f) * 25.0f); // Up to +50%
            float venous = 20.0f + ((mins / 45.0f) * 20.0f);  // Up to +40%

            string report = $"CRYO-COMPRESSION BOOTS (80 mmHg • 4°C): {mins} Mins Peristaltic Pump | Lactate Clearance: +{lactate:F0}% | Venous Return: +{venous:F0}%";

            return new CryoCompressionState
            {
                compressionPressureMmHg = 80.0f,
                lactateClearanceAccelerationPct = lactate,
                venousReturnBoostPct = venous,
                isCryoCompressionActive = true,
                cryoCompressionClinicalReport = report
            };
        }
    }
}
