using System;
using UnityEngine;

namespace RunCyra.VFX
{
    /// <summary>
    /// AAA URP Photorealistic Profile Calibrator & SSAO Contact Shadow Engine.
    /// Eliminates the "floating character" artifact by computing deep Screen-Space Ambient Occlusion (SSAO)
    /// contact shadow values beneath footwear, starting blocks, and hurdle frames,
    /// and calibrating Temporal Anti-Aliasing (TAA) to remove jagged pixel edges.
    /// </summary>
    public class UrpPhotorealisticProfileCalibrator : MonoBehaviour
    {
        [System.Serializable]
        public struct SsaoCalibrationSettings
        {
            public float contactShadowIntensity; // 1.2 to 2.8 (deep occlusion in crevices)
            public float contactShadowRadiusM;   // 0.15m to 0.50m
            public float directLightingStrength; // 0.35 to 0.65
            public bool isTemporalAccumulationOn;// Smooth jitter reduction
            public float taaSharpnessFilter;     // 0.25 to 0.45
            public float shadowColorLiftOffset;  // Prevents pure black crushed shadows
            public string calibrationLabel;
        }

        /// <summary>
        /// Pure static calculation of SSAO and anti-aliasing profile parameters.
        /// </summary>
        public static SsaoCalibrationSettings CalibrateProfile(
            bool isCloseUpView,
            bool isBrightSunlight,
            bool isHighDynamicRange)
        {
            // Close-up shots require tighter contact shadow radius and higher intensity
            float intensity = isCloseUpView ? 2.4f : 1.8f;
            float radius = isCloseUpView ? 0.18f : 0.42f;

            // Direct light reduces ambient shadow visibility slightly
            float directLight = isBrightSunlight ? 0.45f : 0.60f;

            // Shadow lift ensures deep shadows show realistic diffuse bounce light rather than flat black
            float lift = isHighDynamicRange ? 0.045f : 0.025f;

            return new SsaoCalibrationSettings
            {
                contactShadowIntensity = intensity,
                contactShadowRadiusM = radius,
                directLightingStrength = directLight,
                isTemporalAccumulationOn = true,
                taaSharpnessFilter = 0.35f,
                shadowColorLiftOffset = lift,
                calibrationLabel = $"SSAO Calibrated: Intensity={intensity:F1} | Radius={radius:F2}m | Lift={lift:F3}"
            };
        }
    }
}
