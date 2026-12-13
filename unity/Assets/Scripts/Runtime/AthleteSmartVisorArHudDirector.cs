using System;
using UnityEngine;

namespace RunCyra.Stadium
{
    /// <summary>
    /// AAA Athlete Titanium Smart Sunglasses & Retinal AR Display HUD Director.
    /// Drives high-tech augmented reality visor overlays: Stride Cadence (SPM), live WR split deltas (+0.02s),
    /// wind vector compass indicators, and bio-telemetry heart rate zones directly in the athlete's field of view.
    /// </summary>
    public class AthleteSmartVisorArHudDirector : MonoBehaviour
    {
        [System.Serializable]
        public struct SmartVisorHudState
        {
            public float currentCadenceSpm;      // e.g. 264 SPM
            public float worldRecordDeltaSeconds;// -0.04s (green) or +0.06s (red)
            public Color deltaBadgeColor;
            public float windTailwindMps;        // +1.8 m/s
            public string heartRateZoneLabel;    // "Zone 5 • Max Anaerobic"
            public bool isVisorDisplayActive;
            public string hudOpticalDiagnostic;
        }

        /// <summary>
        /// Pure static calculation of smart visor AR HUD overlay parameters.
        /// </summary>
        public static SmartVisorHudState EvaluateVisorHud(
            float currentVelocityMps,
            float strideLengthMeters,
            float wrDeltaSec,
            float tailwindMps,
            float heartRateBpm)
        {
            // SPM = (Velocity / StrideLength) * 60
            float stride = Mathf.Max(1.2f, strideLengthMeters);
            float spm = (currentVelocityMps / stride) * 60f;

            Color deltaColor = wrDeltaSec <= 0f
                ? new Color(0.18f, 0.95f, 0.35f, 1.0f) // Green (ahead of WR)
                : new Color(0.95f, 0.22f, 0.15f, 1.0f); // Red (behind WR)

            string zone = heartRateBpm >= 180f ? "Zone 5 • Max Exertion" : (heartRateBpm >= 160f ? "Zone 4 • Threshold" : "Zone 3 • Aerobic");

            string diag = $"AR Visor HUD: {spm:F0} SPM | WR Δ {wrDeltaSec:+0.00;-0.00}s | Wind {tailwindMps:+0.0;-0.0}m/s | {zone}";

            return new SmartVisorHudState
            {
                currentCadenceSpm = spm,
                worldRecordDeltaSeconds = wrDeltaSec,
                deltaBadgeColor = deltaColor,
                windTailwindMps = tailwindMps,
                heartRateZoneLabel = zone,
                isVisorDisplayActive = true,
                hudOpticalDiagnostic = diag
            };
        }
    }
}
