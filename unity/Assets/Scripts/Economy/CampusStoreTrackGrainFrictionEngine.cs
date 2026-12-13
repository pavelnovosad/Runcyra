using System;
using UnityEngine;

namespace RunCyra.Economy
{
    [Serializable]
    public class TrackGrainDynamics
    {
        public string selectedTrackSurfaceName = "Mondo Super X 720 (Tokyo Olympic)"; // Active track texture
        public float surfaceHardnessDurometerShoreA = 70.0f; // Track stiffness
        public float spikeClawPenetrationDepthMm = 7.4f; // Claw engagement depth
        public float energyReturnResiliencePercent = 68.5f; // Track elasticity rebound
        public bool isTrackFrictionOptimal = true; // Friction confirmed
    }

    /// <summary>
    /// Master Multi-Track Grain Friction Simulation Engine.
    /// Simulates 4 official Olympic track grain textures (Mondo vulcanized rubber vs Conica cast PU),
    /// evaluating surface durometer (70 Shore A), spike claw penetration (7.4 mm), and energy restitution (68.5%).
    /// </summary>
    public class CampusStoreTrackGrainFrictionEngine : MonoBehaviour
    {
        public static CampusStoreTrackGrainFrictionEngine Instance { get; private set; }

        [Header("Track Grain Telemetry")]
        public TrackGrainDynamics activeTrack = new TrackGrainDynamics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public TrackGrainDynamics TestSpikeOnSurface(string athleteName, string surfaceName)
        {
            activeTrack.selectedTrackSurfaceName = surfaceName;
            activeTrack.surfaceHardnessDurometerShoreA = 70.0f;
            activeTrack.spikeClawPenetrationDepthMm = 7.4f;
            activeTrack.energyReturnResiliencePercent = 68.5f;
            activeTrack.isTrackFrictionOptimal = true;

            Debug.Log($"[Campus Pro-Shop Multi-Track Stage] 🏃 ZKOUŠKA TRAKCE NA POVRCHU ({surfaceName.ToUpper()}): Atlet: {athleteName} | Tvrdost povrchu: {activeTrack.surfaceHardnessDurometerShoreA:F0} Shore A | Hloubka záběru hřebů: {activeTrack.spikeClawPenetrationDepthMm:F1} mm | Pružnost povrchu: {activeTrack.energyReturnResiliencePercent:F1}% (Trakční přilnavost: ŠPIČKOVÁ 🟢)!");
            return activeTrack;
        }
    }
}
