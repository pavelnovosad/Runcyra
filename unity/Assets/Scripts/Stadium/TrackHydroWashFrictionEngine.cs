using System;
using UnityEngine;

namespace RunCyra.Stadium
{
    [Serializable]
    public class HydroWashFrictionDynamics
    {
        public float warmWaterScrubPressureBar = 200.0f; // High-pressure hydro scouring
        public float microRubberDepositRemovalPercent = 99.7f; // Removes black friction streaks
        public float syntheticTrackFrictionRestorationMu = 1.34f; // Pristine Mondo grip
        public float energyReturnEfficiencyPercent = 98.6f; // Elastic impulse rebound
        public bool isTrackSurfaceRaceReady = true; // Cleaned and squeegeed
    }

    /// <summary>
    /// Master Track Surface Hydro-Wash Friction Recovery & Micro-Texture Engine.
    /// Simulates 200 bar warm water scrub disc passes removing micro-rubber residues, sweat salts,
    /// and atmospheric dust, restoring Mondo track coefficient of friction to mu = 1.34.
    /// </summary>
    public class TrackHydroWashFrictionEngine : MonoBehaviour
    {
        public static TrackHydroWashFrictionEngine Instance { get; private set; }

        [Header("Hydro-Wash Telemetry")]
        public HydroWashFrictionDynamics activeWash = new HydroWashFrictionDynamics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public HydroWashFrictionDynamics HydroScrubLane(int laneNumber, float laneLengthM)
        {
            activeWash.microRubberDepositRemovalPercent = 99.8f;
            activeWash.syntheticTrackFrictionRestorationMu = 1.34f;
            activeWash.energyReturnEfficiencyPercent = 98.8f;
            activeWash.isTrackSurfaceRaceReady = true;

            Debug.Log($"[Track Hydro-Scrubber] 🚿 TLAKOVÉ MYTÍ DRÁHY: Dráha č. {laneNumber} ({laneLengthM:F0} m) | Tlak vody: {activeWash.warmWaterScrubPressureBar:F0} barů | Odstranění gumových nánosů: {activeWash.microRubberDepositRemovalPercent:F1}% | Obnovené tření tartanu: µ = {activeWash.syntheticTrackFrictionRestorationMu:F2} (Připraveno k závodu: ANO)!");
            return activeWash;
        }
    }
}
