using System;
using UnityEngine;

namespace RunCyra.Stadium
{
    /// <summary>
    /// AAA Pole Vault Steel Plant Box Entry Impact 5000 fps Camera Matrix.
    /// Simulates 5000 fps optical cameras embedded flush inside the 1.084m long, 20cm-deep steel pole vault plant box:
    /// Measures pole tip strike velocity (9.8 m/s), 105° back-stop kinetic redirection efficiency (88.5%), and zero lateral slip.
    /// </summary>
    public class PoleVaultPlantBoxImpactOpticalMatrix : MonoBehaviour
    {
        [System.Serializable]
        public struct PlantBoxImpactReport
        {
            public float tipEntrySpeedMps;        // e.g. 9.8 m/s
            public float kineticTransferEffPct;  // e.g. 88.5%
            public float lateralSlipOffsetMm;    // e.g. 0.0 mm
            public bool isPlantExecutionFlawless;
            public float highSpeedFrameRateFps;  // 5000.0 fps
            public string plantBoxTelemetry;
        }

        /// <summary>
        /// Pure static calculation of pole vault plant box impact tracking.
        /// </summary>
        public static PlantBoxImpactReport InspectPlantImpact(
            float entrySpeedMps = 9.8f,
            float transferEffPct = 88.5f,
            float slipMm = 0.0f)
        {
            bool flawless = entrySpeedMps >= 9.2f && transferEffPct >= 85.0f && slipMm <= 1.0f;
            string telemetry = $"POLE PLANT BOX CAM (5000 fps): Entry: {entrySpeedMps:F1} m/s | Kinetic Transfer: {transferEffPct:F1}% | Slip: {slipMm:F1}mm [{(flawless ? "FLAWLESS POLE PLANT" : "ENERGY LEAKAGE / LATE PLANT")}]";

            return new PlantBoxImpactReport
            {
                tipEntrySpeedMps = entrySpeedMps,
                kineticTransferEffPct = transferEffPct,
                lateralSlipOffsetMm = slipMm,
                isPlantExecutionFlawless = flawless,
                highSpeedFrameRateFps = 5000.0f,
                plantBoxTelemetry = telemetry
            };
        }
    }
}
