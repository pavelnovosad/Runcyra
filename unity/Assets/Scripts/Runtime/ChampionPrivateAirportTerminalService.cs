using System;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// AAA Champion Private Island Airstrip & VIP Executive Terminal Service.
    /// Manages the champion's personal private airport infrastructure (2,200m illuminated runway & private FBO terminal):
    /// 100% elimination of commercial airport delays, instant global Diamond League transit, and +60% Elite Logistics Prestige.
    /// </summary>
    public class ChampionPrivateAirportTerminalService : MonoBehaviour
    {
        [System.Serializable]
        public struct PrivateAirportState
        {
            public string airportIcaoCode;       // "CYRA • Cyra Private Executive Airstrip"
            public float runwayLengthMeters;     // 2,200m
            public int privateJetHangarCapacity; // 4 jets
            public float travelFatigueReductionPct;// -100%
            public float logisticsPrestigeBonusPct;// +60.0%
            public string airportOperationsReport;
        }

        /// <summary>
        /// Pure static calculation of private airport operations and travel efficiency.
        /// </summary>
        public static PrivateAirportState EvaluatePrivateAirport(
            int hangaredJetsCount,
            int careerOlympicGolds)
        {
            int jets = Mathf.Clamp(hangaredJetsCount, 1, 4);
            float prestige = Mathf.Clamp(40.0f + (jets * 5.0f) + (careerOlympicGolds * 2.5f), 40.0f, 60.0f);

            string report = $"PRIVATE EXECUTIVE AIRSTRIP (2,200m Runway): {jets} Charter Jets Ready | Zero Travel Fatigue (-100%) | Logistics Prestige: +{prestige:F0}%";

            return new PrivateAirportState
            {
                airportIcaoCode = "CYRA • Cyra Private Executive Airfield",
                runwayLengthMeters = 2200.0f,
                privateJetHangarCapacity = jets,
                travelFatigueReductionPct = 100.0f,
                logisticsPrestigeBonusPct = prestige,
                airportOperationsReport = report
            };
        }
    }
}
