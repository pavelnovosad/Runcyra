using System;
using UnityEngine;

namespace RunCyra.VFX
{
    /// <summary>
    /// AAA Stadium Victory Fireworks Pyro & Aerial Laser Lightshow Director.
    /// Orchestrates high-altitude mortar fireworks bursts (Gold, Cyan, Ruby),
    /// 8-channel synchronized scanning RGB laser beams, and stadium roof smoke illumination.
    /// </summary>
    public class VictoryFireworksLaserLightshowDirector : MonoBehaviour
    {
        [System.Serializable]
        public struct LaserPyroShowState
        {
            public bool isLightshowActive;
            public int activeMortarShellsCount;  // 12 to 48 shells
            public int activeScanningLasersCount;// 8 lasers
            public Color primaryLaserBeamColor;
            public float stadiumHazeIlluminationLux;
            public float spectatorHypeMultiplier; // 1.2x to 2.5x
            public string showChoreographySummary;
        }

        /// <summary>
        /// Pure static calculation of victory fireworks and laser lightshow parameters.
        /// </summary>
        public static LaserPyroShowState EvaluateLightshow(
            bool isWorldRecordNight,
            float celebrationIntensity01)
        {
            int shells = isWorldRecordNight ? 48 : (int)Mathf.Lerp(12f, 32f, celebrationIntensity01);
            int lasers = 8;

            Color laserColor = isWorldRecordNight
                ? new Color(1.0f, 0.84f, 0.0f, 1.0f) // Pure Gold
                : new Color(0.0f, 0.85f, 1.0f, 1.0f); // Electric Cyan

            float lux = isWorldRecordNight ? 850f : 450f;
            float hype = isWorldRecordNight ? 2.5f : Mathf.Lerp(1.2f, 1.8f, celebrationIntensity01);

            string desc = isWorldRecordNight
                ? $"GRAND FINALE: 48-Shell Gold Pyro Volley & 8-Beam RGB Laser Cones Active!"
                : $"VICTORY SHOW: {shells} Mortars Launching | Stadium Illuminated @ {lux:F0} Lux";

            return new LaserPyroShowState
            {
                isLightshowActive = true,
                activeMortarShellsCount = shells,
                activeScanningLasersCount = lasers,
                primaryLaserBeamColor = laserColor,
                stadiumHazeIlluminationLux = lux,
                spectatorHypeMultiplier = hype,
                showChoreographySummary = desc
            };
        }
    }
}
