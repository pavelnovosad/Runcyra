using System;
using UnityEngine;

namespace RunCyra.VFX
{
    /// <summary>
    /// AAA Photorealistic Post-Processing, ACES Tonemapping & Dynamic DoF Director.
    /// Controls camera focal depth of field tracking on athlete eyes/torso,
    /// ACES filmic color grade calibration, subtle organic film grain, and sprint speed chromatic aberration.
    /// </summary>
    public class PhotorealisticPostProcessDirector : MonoBehaviour
    {
        [System.Serializable]
        public struct PostProcessProfile
        {
            public float focalDistanceMeters;    // Camera to athlete focal plane
            public float apertureFStop;          // f/1.8 (close-up bokeh) to f/8.0 (wide track)
            public float focalLengthMm;          // 35mm (wide), 85mm (portrait), 200mm (broadcast telephoto)
            public float filmGrainIntensity;     // 0.03 to 0.06
            public float chromaticAberrationPct; // Color fringe at edges during max velocity
            public float bloomIntensity;         // LED and floodlight glow
            public float acesExposureCompensation;// EV adjustment
            public string shotTypeDescription;
        }

        /// <summary>
        /// Pure static calculation of broadcast camera post-processing settings.
        /// </summary>
        public static PostProcessProfile CalculateCameraProfile(
            float distanceToAthleteMeters,
            float athleteSpeedMps,
            bool isCloseUpPortrait,
            bool isNightTime)
        {
            float dist = Mathf.Max(0.5f, distanceToAthleteMeters);

            float fStop;
            float focalLength;
            string shot;

            if (isCloseUpPortrait || dist < 3.0f)
            {
                fStop = 2.0f; // Creamy background bokeh
                focalLength = 85.0f;
                shot = "Close-Up Hero Portrait (Shallow DoF)";
            }
            else if (dist < 15.0f)
            {
                fStop = 3.5f;
                focalLength = 135.0f;
                shot = "Medium Broadcast Track Tracking";
            }
            else
            {
                fStop = 5.6f;
                focalLength = 200.0f;
                shot = "Telephoto Finish-Line Angle";
            }

            // High-speed chromatic aberration (bursts when running over 10 m/s)
            float aberration = athleteSpeedMps > 9.5f
                ? Mathf.Clamp01((athleteSpeedMps - 9.5f) / 2.5f) * 0.45f
                : 0.05f;

            float bloom = isNightTime ? 1.45f : 0.85f;
            float exposure = isNightTime ? +0.35f : 0.0f;

            return new PostProcessProfile
            {
                focalDistanceMeters = dist,
                apertureFStop = fStop,
                focalLengthMm = focalLength,
                filmGrainIntensity = 0.04f,
                chromaticAberrationPct = aberration,
                bloomIntensity = bloom,
                acesExposureCompensation = exposure,
                shotTypeDescription = shot
            };
        }
    }
}
