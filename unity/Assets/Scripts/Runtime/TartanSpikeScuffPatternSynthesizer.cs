using System;
using UnityEngine;

namespace RunCyra.VFX
{
    /// <summary>
    /// AAA Dynamic Tartan Spike Scuff & Track Wear Synthesizer.
    /// Simulates accumulation of spike pin scratches, high-traffic rubber degradation in Lane 1 curve,
    /// and white boundary chalk line scuff abrasions.
    /// </summary>
    public class TartanSpikeScuffPatternSynthesizer : MonoBehaviour
    {
        [System.Serializable]
        public struct TrackWearState
        {
            public int laneNumber;
            public float spikeScratchDensity01;  // 0.0 (freshly laid) to 1.0 (heavily scuffed)
            public float rubberPittingDepthMm;   // 0.0mm to 1.8mm
            public float chalkLineWearPct;       // White line fade
            public float surfaceRoughnessShift;  // PBR roughness perturbation
            public string wearDiagnostic;
        }

        /// <summary>
        /// Pure static calculation of track wear and spike scuffing.
        /// </summary>
        public static TrackWearState CalculateTrackWear(
            int lane,
            int completedRacesCount,
            bool isCurveSection)
        {
            // Lane 1 curves experience ~3x higher wear due to centripetal spike tearing
            float laneMultiplier = lane == 1 ? 1.8f : (lane <= 4 ? 1.2f : 0.8f);
            float curveMultiplier = isCurveSection ? 1.5f : 1.0f;

            float wearFactor = Mathf.Clamp01((completedRacesCount * 0.015f) * laneMultiplier * curveMultiplier);

            float scratches = Mathf.Clamp01(wearFactor * 1.3f);
            float pitting = wearFactor * 1.6f; // up to 1.6mm depth
            float chalkFade = Mathf.Clamp01(wearFactor * 0.85f) * 100f;
            float roughShift = -wearFactor * 0.15f; // Scuffed rubber becomes slightly shinier in high spots

            string diag = wearFactor > 0.6f
                ? $"Heavy Championship Wear: Lane {lane} {(isCurveSection ? "Curve" : "Straight")} | Scratches {scratches * 100:F0}% | Chalk Fade {chalkFade:F0}%"
                : wearFactor > 0.2f
                    ? $"Moderate Track Wear: Lane {lane} | Pitting {pitting:F1}mm"
                    : $"Freshly Prepped Tartan: Lane {lane}";

            return new TrackWearState
            {
                laneNumber = lane,
                spikeScratchDensity01 = scratches,
                rubberPittingDepthMm = pitting,
                chalkLineWearPct = chalkFade,
                surfaceRoughnessShift = roughShift,
                wearDiagnostic = diag
            };
        }
    }
}
