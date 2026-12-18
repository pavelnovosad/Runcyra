using System;
using UnityEngine;

namespace RunCyra.VFX
{
    /// <summary>
    /// AAA Stadium Architecture Rain Sheeting & Puddle Fluid Ripple Physics Director.
    /// Simulates rainwater streaming down polycarbonate roof slopes, dynamic concentric
    /// wave ripples (r(t) = v_wave * t, damping e^(-gamma*t)) upon spike footstrike, and water splash plumes.
    /// </summary>
    public class RainSheetingPuddleRipplePhysicsDirector : MonoBehaviour
    {
        [System.Serializable]
        public struct FluidRainSurfaceState
        {
            public float roofSheetingVelocityMps; // Water stream speed down glass roof
            public float puddleRippleRadiusMeters;// Expanding wave radius
            public float puddleRippleAmplitudeMm; // Wave height in mm
            public float spikeWaterSplashHeightM; // Water spray plume height
            public int activeRippleRingsCount;    // 3 to 8 concentric rings
            public string fluidDiagnosticSummary;
        }

        /// <summary>
        /// Pure static calculation of stadium rain sheeting and footstrike puddle ripples.
        /// </summary>
        public static FluidRainSurfaceState CalculateFluidRain(
            float rainIntensityMmPerHour,
            float timeSinceFootstrikeSec,
            float footstrikeVelocityMps = 11.2f,
            float roofSlopeAngleDeg = 24.0f)
        {
            // Roof water sheeting velocity: v = sqrt(2 * g * h * sin(theta))
            float sheetingSpeed = Mathf.Sqrt(2f * 9.81f * 1.5f * Mathf.Sin(roofSlopeAngleDeg * Mathf.Deg2Rad));
            sheetingSpeed *= Mathf.Clamp01(rainIntensityMmPerHour / 25f);

            // Puddle wave ripple speed in shallow water: ~ 1.8 m/s
            float waveSpeed = 1.85f;
            float rippleRadius = timeSinceFootstrikeSec * waveSpeed;

            // Amplitude decays exponentially: A(t) = A0 * e^(-4.5 * t)
            float initialAmp = Mathf.Clamp(footstrikeVelocityMps * 0.45f, 1.5f, 6.0f); // mm
            float currentAmp = initialAmp * Mathf.Exp(-4.5f * Mathf.Max(0f, timeSinceFootstrikeSec));

            // Splash height scales with runner velocity
            float splashHeight = Mathf.Clamp((footstrikeVelocityMps / 12f) * 0.38f, 0.08f, 0.45f);

            string diag = $"Fluid Dynamics: Roof Sheeting {sheetingSpeed:F1} m/s | Puddle Ripple r={rippleRadius:F2}m (Amp {currentAmp:F2}mm) | Splash {splashHeight * 100:F0}cm";

            return new FluidRainSurfaceState
            {
                roofSheetingVelocityMps = sheetingSpeed,
                puddleRippleRadiusMeters = rippleRadius,
                puddleRippleAmplitudeMm = currentAmp,
                spikeWaterSplashHeightM = splashHeight,
                activeRippleRingsCount = 5,
                fluidDiagnosticSummary = diag
            };
        }
    }
}
