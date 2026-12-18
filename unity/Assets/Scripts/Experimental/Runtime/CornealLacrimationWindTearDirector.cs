using System;
using UnityEngine;

namespace RunCyra.VFX
{
    /// <summary>
    /// AAA Corneal Lacrimation Wind Tear & Camera Lens Streaking Director.
    /// Simulates reflex tearing from high-velocity sprint wind (up to 44 km/h), tear droplet streaking across cheeks,
    /// and optical vision micro-blur when sprinting without aerodynamic smart visor glasses.
    /// </summary>
    public class CornealLacrimationWindTearDirector : MonoBehaviour
    {
        [System.Serializable]
        public struct WindLacrimationState
        {
            public float tearStreamVolume01;        // 0.0 to 0.85
            public float opticalBlurRadiusPixels;  // 0.0 to 3.2px micro-blur
            public float visionClarityPenaltyPct;  // 0.0% to 7.5%
            public bool isVisorProtected;          // True if wearing smart visor (0% tearing)
            public string lacrimationReport;
        }

        /// <summary>
        /// Pure static evaluation of wind-induced corneal lacrimation and cheek tear streaks.
        /// </summary>
        public static WindLacrimationState EvaluateLacrimation(
            float sprintVelocityMps,
            float headwindMps,
            bool isWearingSmartVisor)
        {
            if (isWearingSmartVisor)
            {
                return new WindLacrimationState
                {
                    tearStreamVolume01 = 0.0f,
                    opticalBlurRadiusPixels = 0.0f,
                    visionClarityPenaltyPct = 0.0f,
                    isVisorProtected = true,
                    lacrimationReport = "SMART VISOR ACTIVE: 100% Aerodynamic Eye Protection (Zero Lacrimation)"
                };
            }

            // Total apparent wind on cornea
            float totalWindMps = sprintVelocityMps + Mathf.Max(0f, headwindMps);
            float windKmh = totalWindMps * 3.6f;

            // Reflex tearing triggers strongly above 30 km/h
            float tearFactor = Mathf.Clamp01((windKmh - 25f) / 20f);
            float blur = tearFactor * 2.8f;
            float penalty = tearFactor * 6.5f;

            string report = $"CORNEAL LACRIMATION: Apparent Wind {windKmh:F1} km/h | Tear Stream: {tearFactor * 100:F0}% | Vision Clarity -{penalty:F1}%";

            return new WindLacrimationState
            {
                tearStreamVolume01 = tearFactor,
                opticalBlurRadiusPixels = blur,
                visionClarityPenaltyPct = penalty,
                isVisorProtected = false,
                lacrimationReport = report
            };
        }
    }
}
