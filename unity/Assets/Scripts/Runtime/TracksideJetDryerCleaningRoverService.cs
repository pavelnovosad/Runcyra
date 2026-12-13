using System;
using UnityEngine;

namespace RunCyra.Stadium
{
    /// <summary>
    /// AAA Trackside Autonomous Jet Dryer & Cleaning Rover AI Service.
    /// Manages autonomous track preparation vehicles: High-velocity turbine jet blowers (220 km/h heated air),
    /// rapid puddle moisture evaporation (4.5 m^2/min), rubber granule leveling, and optical lane line inspection.
    /// </summary>
    public class TracksideJetDryerCleaningRoverService : MonoBehaviour
    {
        [System.Serializable]
        public struct RoverOperationState
        {
            public int activeRoverFleetCount;      // 2 to 4 rovers
            public float turbineAirJetVelocityKmh; // 180 to 240 km/h
            public float tartanMoistureEvaporatedPct;// 0% to 100%
            public float trackSurfaceTemperatureCelsius; // e.g. 28.5°C
            public bool isTrackCertifiedReadyForFinals;
            public string roverFleetSummary;
        }

        /// <summary>
        /// Pure static calculation of rover fleet drying and track surface restoration.
        /// </summary>
        public static RoverOperationState ExecuteTrackPreparation(
            int roverCount,
            float initialTrackWetnessPct,
            float operatingMinutes = 15.0f)
        {
            int rovers = Mathf.Clamp(roverCount, 1, 4);
            float dryingRatePerMin = rovers * 2.8f; // % moisture removed per minute
            float totalDrying = operatingMinutes * dryingRatePerMin;

            float remainingWetness = Mathf.Max(0f, initialTrackWetnessPct - totalDrying);
            float evaporatedPct = initialTrackWetnessPct - remainingWetness;

            bool certified = remainingWetness <= 5.0f;
            float surfaceTemp = 24.0f + (rovers * 1.5f); // Heated air warming the tartan

            string summary = certified
                ? $"ROVER SQUAD: {rovers} Jet Dryers Completed | Track Dry & WA Certified (Moisture: {remainingWetness:F1}%)"
                : $"DRYING IN PROGRESS: {rovers} Jet Dryers Active @ 220 km/h | Remaining Wetness: {remainingWetness:F1}%";

            return new RoverOperationState
            {
                activeRoverFleetCount = rovers,
                turbineAirJetVelocityKmh = 220.0f,
                tartanMoistureEvaporatedPct = evaporatedPct,
                trackSurfaceTemperatureCelsius = surfaceTemp,
                isTrackCertifiedReadyForFinals = certified,
                roverFleetSummary = summary
            };
        }
    }
}
