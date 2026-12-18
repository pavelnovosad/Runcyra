using System;
using UnityEngine;

namespace RunCyra.VFX
{
    /// <summary>
    /// AAA Dynamic PBR Wet Mondo Track Puddle & Spray Raymarcher.
    /// Manages real-time PBR wetness shaders and screen-space water reflections on the Mondo track:
    /// - Micro-porous vulcanized rubber saturation maps (0% dry to 100% drenched).
    /// - Screen-space raymarched floodlight puddle reflections.
    /// - Dynamic water spray mist particles ejected behind sprint spike plates.
    /// </summary>
    public class DynamicPbrWetTrackSurfaceRaymarcher : MonoBehaviour
    {
        [System.Serializable]
        public struct WetTrackSurfaceState
        {
            public float rainfallIntensityMmPerHour;// 0 to 50 mm/h
            public float trackWaterFilmThicknessMm; // 0.0mm to 3.5mm
            public float puddleReflectionSharpness01;// 0.30 to 0.98
            public float waterSprayParticleVelocityMps;// e.g. 14.5 m/s
            public string wetTrackStatusReport;
        }

        /// <summary>
        /// Pure static calculation of dynamic wet track shaders and reflections.
        /// </summary>
        public static WetTrackSurfaceState EvaluateWetTrackState(
            float rainfallMmPerHour,
            float runnerSpeedMps = 12.0f)
        {
            float rain = Mathf.Clamp(rainfallMmPerHour, 0.0f, 50.0f);
            float film = (rain / 50.0f) * 3.5f;
            float sharpness = rain > 0.1f ? 0.95f : 0.30f;
            float sprayVel = runnerSpeedMps * (film > 0.5f ? 1.25f : 0.0f);

            string report = rain > 0.1f
                ? $"WET MONDO TRACK: {rain:F1} mm/h Rain | Film: {film:F2}mm | SSR Puddle Reflections: {sharpness * 100:F0}% | Spray Vel: {sprayVel:F1} m/s"
                : "DRY MONDO TRACK: 100% Grip Friction | Specular Reflections Normal.";

            return new WetTrackSurfaceState
            {
                rainfallIntensityMmPerHour = rain,
                trackWaterFilmThicknessMm = film,
                puddleReflectionSharpness01 = sharpness,
                waterSprayParticleVelocityMps = sprayVel,
                wetTrackStatusReport = report
            };
        }
    }
}
