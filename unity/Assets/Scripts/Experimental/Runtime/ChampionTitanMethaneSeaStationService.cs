using System;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// AAA Champion Saturnian Titan Methane Sea Orbital Sanctuary Station Service.
    /// Manages the champion's deep outer-solar-system sanctuary on Saturn's largest moon Titan:
    /// 1.5 bar dense nitrogen atmosphere allowing winged human flight in 0.14g gravity, liquid methane sea panoramic domes, and +98% Cronian Sovereign Apex Prestige.
    /// </summary>
    public class ChampionTitanMethaneSeaStationService : MonoBehaviour
    {
        [System.Serializable]
        public struct TitanStationState
        {
            public string sanctuaryDesignation;  // "Kraken Mare Sovereign Titan Apex"
            public float surfaceGravityRatio;    // 0.140g
            public float atmosphericPressureBar; // 1.50 bar
            public float cronianPrestigeBonusPct;// +98.0%
            public bool isWingedHumanFlightOperational;
            public string titanSanctuaryManifest;
        }

        /// <summary>
        /// Pure static calculation of Titan sanctuary operations and prestige.
        /// </summary>
        public static TitanStationState EvaluateTitanSanctuary(
            int titanStaysMonths,
            int careerOlympicGolds)
        {
            int months = Mathf.Clamp(titanStaysMonths, 6, 36);
            float prestige = Mathf.Clamp(75.0f + (months * 0.70f) + (careerOlympicGolds * 4.0f), 75.0f, 98.0f);

            string manifest = $"TITAN SANCTUARY (Saturn Moon • Kraken Mare): {months} Months | 0.14g Winged Flight Active | Cronian Prestige: +{prestige:F0}%";

            return new TitanStationState
            {
                sanctuaryDesignation = "Kraken Mare Sovereign Titan Apex",
                surfaceGravityRatio = 0.140f,
                atmosphericPressureBar = 1.50f,
                cronianPrestigeBonusPct = prestige,
                isWingedHumanFlightOperational = true,
                titanSanctuaryManifest = manifest
            };
        }
    }
}
