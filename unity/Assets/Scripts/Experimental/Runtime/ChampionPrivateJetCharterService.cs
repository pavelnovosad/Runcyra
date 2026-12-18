using System;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// AAA Champion Private Jet Global Charter & VIP Inter-City Travel Service.
    /// Simulates private executive jet transport (Gulfstream G700 / Bombardier Global 7500) between Diamond League meets,
    /// eliminating commercial airport fatigue (0% travel strain) and ensuring 100% circadian sleep preservation.
    /// </summary>
    public class ChampionPrivateJetCharterService : MonoBehaviour
    {
        public enum PrivateJetTier
        {
            BombardierGlobal7500,
            GulfstreamG700_UltraLongRange
        }

        [System.Serializable]
        public struct PrivateJetFlightReport
        {
            public PrivateJetTier aircraftTier;
            public string departureAirportCity;   // e.g. "Oslo (OSL)"
            public string arrivalAirportCity;     // e.g. "Stockholm (ARN)"
            public float flightDurationHours;     // e.g. 0.85h
            public float travelFatigueAccumulated01;// 0.00 (Zero fatigue)
            public float sleepQualityPreservationPct;// 100.0%
            public long charterFlightCostEc;      // 15,000 EC
            public string flightManifestSummary;
        }

        /// <summary>
        /// Pure static calculation of VIP private jet flight parameters and recovery benefits.
        /// </summary>
        public static PrivateJetFlightReport BookPrivateCharter(
            PrivateJetTier tier,
            string fromCity,
            string toCity,
            float distanceKm)
        {
            float cruiseSpeedKmh = tier == PrivateJetTier.GulfstreamG700_UltraLongRange ? 950f : 920f;
            float flightHours = Mathf.Max(0.5f, distanceKm / cruiseSpeedKmh);
            long cost = (long)(flightHours * 12000);

            string tierName = tier == PrivateJetTier.GulfstreamG700_UltraLongRange
                ? "Gulfstream G700 (Mach 0.90 VIP Suite)"
                : "Bombardier Global 7500 (Master Bedroom)";

            string manifest = $"VIP FLIGHT: {fromCity} -> {toCity} ({flightHours:F1}h @ {cruiseSpeedKmh:F0} km/h via {tierName}) | Zero Travel Fatigue (Sleep 100%)";

            return new PrivateJetFlightReport
            {
                aircraftTier = tier,
                departureAirportCity = fromCity,
                arrivalAirportCity = toCity,
                flightDurationHours = flightHours,
                travelFatigueAccumulated01 = 0.0f,
                sleepQualityPreservationPct = 100.0f,
                charterFlightCostEc = cost,
                flightManifestSummary = manifest
            };
        }
    }
}
