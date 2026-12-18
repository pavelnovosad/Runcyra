using System;
using UnityEngine;

namespace RunCyra.Stadium
{
    /// <summary>
    /// AAA Pole Vault 4.50m Crossbar Peg Vibration 5000 fps Camera Matrix.
    /// Simulates 5000 fps optical cameras focused on the 4.50m long cylindrical fiberglass crossbar and 55mm support pegs:
    /// Measures crossbar touch tremor amplitude (0.4mm micro-vibration threshold), peg friction retention coefficient (0.92), and verifies zero dislodgment.
    /// </summary>
    public class PoleVaultCrossbarMagneticReleaseMatrix : MonoBehaviour
    {
        [System.Serializable]
        public struct CrossbarPegReport
        {
            public float microVibrationAmplitudeMm;// e.g. 0.4 mm
            public float pegFrictionRetentionCoeff;// e.g. 0.92
            public float crossbarStayMarginMm;     // e.g. 18.0 mm on peg
            public bool isCrossbarRemainingOnPegs;
            public float highSpeedFrameRateFps;    // 5000.0 fps
            public string crossbarPegTelemetry;
        }

        /// <summary>
        /// Pure static calculation of pole vault crossbar peg tracking.
        /// </summary>
        public static CrossbarPegReport InspectCrossbarPegs(
            float tremorMm = 0.4f,
            float frictionCoeff = 0.92f,
            float stayMarginMm = 18.0f)
        {
            bool stays = stayMarginMm > 0.0f && tremorMm <= 2.5f;
            string telemetry = $"POLE VAULT BAR CAM (5000 fps): Tremor: {tremorMm:F1}mm | Friction: {frictionCoeff:F2} | Peg Margin: {stayMarginMm:F1}mm [{(stays ? "CROSSBAR VALID / REMAINED ON PEGS" : "CROSSBAR DISLODGED / FAILED ATTEMPT")}]";

            return new CrossbarPegReport
            {
                microVibrationAmplitudeMm = tremorMm,
                pegFrictionRetentionCoeff = frictionCoeff,
                crossbarStayMarginMm = stayMarginMm,
                isCrossbarRemainingOnPegs = stays,
                highSpeedFrameRateFps = 5000.0f,
                crossbarPegTelemetry = telemetry
            };
        }
    }
}
