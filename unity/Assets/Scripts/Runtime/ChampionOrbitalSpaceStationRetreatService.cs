using System;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// AAA Champion Low Earth Orbit (LEO) 400km Private Space Station Habitat Service.
    /// Manages the champion's private luxury orbital module in Low Earth Orbit (400 km altitude, 28,000 km/h velocity, 16 sunrises/day):
    /// Microgravity cardiovascular decompression, 360° panoramic Earth observation Cupola, and +75% Cosmic Sovereign Prestige.
    /// </summary>
    public class ChampionOrbitalSpaceStationRetreatService : MonoBehaviour
    {
        [System.Serializable]
        public struct OrbitalStationState
        {
            public string orbitalModuleName;     // "Aether Sovereign Orbital Habitat"
            public float orbitAltitudeKm;        // 400.0 km
            public float cosmicPrestigeBonusPct; // +75.0%
            public bool isCupolaObservationActive;
            public string orbitalStationManifest;
        }

        /// <summary>
        /// Pure static calculation of private orbital space station operations and prestige.
        /// </summary>
        public static OrbitalStationState EvaluateOrbitalStation(
            int daysInOrbit,
            int careerOlympicGolds)
        {
            int days = Mathf.Clamp(daysInOrbit, 3, 14);
            float prestige = Mathf.Clamp(40.0f + (days * 2.5f) + (careerOlympicGolds * 4.0f), 40.0f, 75.0f);

            string manifest = $"ORBITAL SPACE STATION (400km LEO • 28,000 km/h): {days} Days in Microgravity | Earth Cupola View | Cosmic Prestige: +{prestige:F0}%";

            return new OrbitalStationState
            {
                orbitalModuleName = "Aether Sovereign Orbital Habitat",
                orbitAltitudeKm = 400.0f,
                cosmicPrestigeBonusPct = prestige,
                isCupolaObservationActive = true,
                orbitalStationManifest = manifest
            };
        }
    }
}
