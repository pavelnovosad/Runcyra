using System;
using UnityEngine;

namespace RunCyra.VFX
{
    /// <summary>
    /// AAA Wet Rain Rivulet Beading & Dermal Surface Tension Director.
    /// Simulates torrential wet-weather athletic dermal physics:
    /// Rain droplet micro-beading, gravity-driven water rivulets streaming down shoulders and quadriceps,
    /// dynamic aerodynamic shear tear-off at high sprinting velocities, and micro-fiber towel drying.
    /// </summary>
    public class WetRainRivuletBeadingDirector : MonoBehaviour
    {
        [System.Serializable]
        public struct RainRivuletState
        {
            public float skinWaterFilmThicknessMicrons;// 10 to 120 microns
            public float rivuletStreamVelocity01;    // 0.0 to 0.95
            public float aerodynamicDropletShearTearOff01;// 0.0 to 0.85
            public bool isTowelDried;
            public string wetWeatherDermalSummary;
        }

        /// <summary>
        /// Pure static calculation of wet rain skin rivulets and aerodynamic droplet shear.
        /// </summary>
        public static RainRivuletState EvaluateRainRivulets(
            float rainPrecipitationMmPerHour,
            float runnerSpeedMps = 10.5f,
            bool isTowelDried = false)
        {
            if (isTowelDried)
            {
                return new RainRivuletState
                {
                    skinWaterFilmThicknessMicrons = 5.0f,
                    rivuletStreamVelocity01 = 0.0f,
                    aerodynamicDropletShearTearOff01 = 0.0f,
                    isTowelDried = true,
                    wetWeatherDermalSummary = "TOWEL DRY COMPLETED: Dermis dried & thermal cape wrapped."
                };
            }

            float film = Mathf.Clamp(rainPrecipitationMmPerHour * 3.5f, 15.0f, 120.0f);
            float stream = Mathf.Clamp01(film / 100.0f);
            float shear = Mathf.Clamp01((runnerSpeedMps - 6.0f) / 6.0f) * 0.85f;

            string summary = $"RAIN RIVULETS: {film:F0}um Water Film | Gravity Streams: {stream * 100:F0}% | Aero Tear-Off: {shear * 100:F0}% @ {runnerSpeedMps:F1} m/s";

            return new RainRivuletState
            {
                skinWaterFilmThicknessMicrons = film,
                rivuletStreamVelocity01 = stream,
                aerodynamicDropletShearTearOff01 = shear,
                isTowelDried = false,
                wetWeatherDermalSummary = summary
            };
        }
    }
}
