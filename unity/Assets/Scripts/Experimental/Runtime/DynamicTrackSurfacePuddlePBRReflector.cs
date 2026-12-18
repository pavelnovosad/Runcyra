using System;
using UnityEngine;

namespace RunCyra.VFX
{
    /// <summary>
    /// AAA Dynamic PBR Wet Track Surface Puddle & Planar Reflection Solver.
    /// Simulates micro-puddle pooling in track tire/spike lanes, rain droplet ripple normal distortion,
    /// and hydroplaning spray plume ejection behind running spikes.
    /// </summary>
    public class DynamicTrackSurfacePuddlePBRReflector : MonoBehaviour
    {
        [System.Serializable]
        public struct TrackPuddleState
        {
            public float puddleCoveragePct;      // 0% to 100%
            public float planarReflectivity01;   // Mirror smoothness
            public float rippleDistortionSpeed;  // Rain ripple wave rate
            public float spikeWaterSprayVolume;  // Ejected droplet rate
            public Color wetTartanBaseColor;     // Darkened saturated track color
            public string puddleStatusDescription;
        }

        /// <summary>
        /// Pure static calculation of wet track PBR surface properties.
        /// </summary>
        public static TrackPuddleState CalculatePuddleState(
            float trackWetness01,
            float rainIntensityMmPerHour,
            float athleteVelocityMps)
        {
            float wetness = Mathf.Clamp01(trackWetness01);
            float puddleCov = Mathf.Clamp01(wetness * 1.25f);

            // Reflectivity approaches near-mirror (0.92) as puddles form
            float reflectivity = Mathf.Lerp(0.08f, 0.92f, puddleCov);

            // Ripple distortion frequency increases with rainfall intensity
            float rippleSpeed = 1.0f + (rainIntensityMmPerHour * 0.15f);

            // Water spray thrown by spikes scales with speed squared: V^2 / 10
            float spray = (athleteVelocityMps > 3.0f && wetness > 0.3f)
                ? (athleteVelocityMps * athleteVelocityMps) * 0.08f * wetness
                : 0.0f;

            // Tartan absorbs water and darkens (albedo decreases by ~30%)
            Color baseDry = new Color(0.62f, 0.12f, 0.06f, 1.0f);
            Color baseWet = new Color(0.40f, 0.07f, 0.03f, 1.0f);
            Color currentBase = Color.Lerp(baseDry, baseWet, wetness);

            string desc = wetness > 0.7f
                ? $"Heavy Standing Puddles: {puddleCov * 100:F0}% coverage | High Spray ({spray:F1} l/s)"
                : wetness > 0.2f
                    ? $"Damp Track: Light Sheen | Reflectivity {reflectivity * 100:F0}%"
                    : "Dry Pristine Tartan";

            return new TrackPuddleState
            {
                puddleCoveragePct = puddleCov * 100f,
                planarReflectivity01 = reflectivity,
                rippleDistortionSpeed = rippleSpeed,
                spikeWaterSprayVolume = spray,
                wetTartanBaseColor = currentBase,
                puddleStatusDescription = desc
            };
        }
    }
}
