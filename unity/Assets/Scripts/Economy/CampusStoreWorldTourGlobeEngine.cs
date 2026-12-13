using System;
using UnityEngine;

namespace RunCyra.Economy
{
    [Serializable]
    public class WorldTourGlobeDynamics
    {
        public string activeTourCity = "Zürich (Weltklasse)"; // Diamond League destination
        public float stadiumElevationMeters = 408.0f; // Altitude atmospheric modifier
        public float liveTourPrestigeMultiplierPercent = 50.0f; // Diamond League prestige
        public int globalActiveSpectatorsCount = 48500; // Live broadcast audience
        public bool isDiamondLeagueLiveStreamActive = true; // Streaming status
    }

    /// <summary>
    /// Master Diamond League Holographic World Tour Map Engine.
    /// Manages floating 3D holographic Earth projections, Diamond League world tour flight schedules,
    /// and dynamic atmospheric altitude adjustments for sprint speedups (+50% prestige).
    /// </summary>
    public class CampusStoreWorldTourGlobeEngine : MonoBehaviour
    {
        public static CampusStoreWorldTourGlobeEngine Instance { get; private set; }

        [Header("World Tour Globe Telemetry")]
        public WorldTourGlobeDynamics activeGlobe = new WorldTourGlobeDynamics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public WorldTourGlobeDynamics SelectTourDestination(string cityName, float elevationMeters)
        {
            activeGlobe.activeTourCity = cityName;
            activeGlobe.stadiumElevationMeters = elevationMeters;
            activeGlobe.liveTourPrestigeMultiplierPercent = 50.0f;
            activeGlobe.isDiamondLeagueLiveStreamActive = true;

            Debug.Log($"[Campus Pro-Shop Holographic Globe] 🌐 HOLOGRAFICKÝ GLOBUS DIAMANTOVÉ LIGY: Zastávka: {cityName.ToUpper()} | Nadmořská výška: {activeGlobe.stadiumElevationMeters:F0} m n.m. | Bonus prestiže světové túry: +{activeGlobe.liveTourPrestigeMultiplierPercent:F0}% (Živý 3D přenos: AKTIVNÍ 🟢)!");
            return activeGlobe;
        }
    }
}
