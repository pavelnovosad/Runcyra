using System;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// AAA Champion 50m Carbon Racing Superyacht & Monaco Regatta Service.
    /// Manages the champion's bespoke 50m carbon-composite racing sailing superyacht (S/Y Cyra Wing):
    /// Competing in the prestigious Monaco Maxi Yacht Cup & St. Tropez Regatta, billionaire syndicates, and +60% Nautical Prestige.
    /// </summary>
    public class ChampionSuperyachtRegattaService : MonoBehaviour
    {
        [System.Serializable]
        public struct SuperyachtRegattaProfile
        {
            public string superyachtName;        // "S/Y Cyra Wing • 50m Carbon Maxi"
            public float superyachtLengthMeters; // 50.0m
            public int regattaVictoriesCount;    // e.g. 3 trophies
            public float nauticalPrestigeBonusPct;// +60.0%
            public bool isMonacoYachtClubRegistered;
            public string regattaSailingManifest;
        }

        /// <summary>
        /// Pure static calculation of superyacht regatta status and elite nautical prestige.
        /// </summary>
        public static SuperyachtRegattaProfile EvaluateSuperyacht(
            int regattaVictories,
            int careerOlympicGolds)
        {
            bool isMonaco = careerOlympicGolds >= 3;
            float prestige = Mathf.Clamp(35.0f + (regattaVictories * 8.0f), 35.0f, 60.0f);

            string manifest = $"SUPERYACHT S/Y CYRA WING (50m Carbon Maxi): {regattaVictories} Regatta Trophies | Monaco Maxi Yacht Cup Champion (+{prestige:F0}% Nautical Prestige)";

            return new SuperyachtRegattaProfile
            {
                superyachtName = "S/Y Cyra Wing • 50m Carbon Composite Maxi",
                superyachtLengthMeters = 50.0f,
                regattaVictoriesCount = regattaVictories,
                nauticalPrestigeBonusPct = prestige,
                isMonacoYachtClubRegistered = isMonaco,
                regattaSailingManifest = manifest
            };
        }
    }
}
