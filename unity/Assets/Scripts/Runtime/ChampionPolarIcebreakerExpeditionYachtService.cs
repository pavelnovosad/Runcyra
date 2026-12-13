using System;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// AAA Champion 75m Polar Class Icebreaker Expedition Superyacht Service.
    /// Manages the champion's 75m Polar Class (PC6) luxury icebreaker expedition superyacht:
    /// High-latitude Antarctic/Arctic navigation, sub-zero cryo-biohacking scientific labs, heated thermal skydeck pool, and +70% Polar Sovereign Prestige.
    /// </summary>
    public class ChampionPolarIcebreakerExpeditionYachtService : MonoBehaviour
    {
        [System.Serializable]
        public struct PolarIcebreakerState
        {
            public string yachtModelName;        // "SeaXplorer 75 Polar Sovereign"
            public float vesselLengthMeters;     // 75.0m
            public float polarPrestigeBonusPct;  // +70.0%
            public bool isPolarIceHullCertified;
            public string polarExpeditionManifest;
        }

        /// <summary>
        /// Pure static calculation of polar icebreaker expedition operations and prestige.
        /// </summary>
        public static PolarIcebreakerState EvaluatePolarExpedition(
            int expeditionDays,
            int careerOlympicGolds)
        {
            int days = Mathf.Clamp(expeditionDays, 5, 21);
            float prestige = Mathf.Clamp(35.0f + (days * 1.75f) + (careerOlympicGolds * 4.0f), 35.0f, 70.0f);

            string manifest = $"POLAR ICEBREAKER EXPEDITION (75m PC6): {days} Days Antarctic Navigation | Cryo-Science Lab | Polar Prestige: +{prestige:F0}%";

            return new PolarIcebreakerState
            {
                yachtModelName = "Damen SeaXplorer 75 Polar Sovereign",
                vesselLengthMeters = 75.0f,
                polarPrestigeBonusPct = prestige,
                isPolarIceHullCertified = true,
                polarExpeditionManifest = manifest
            };
        }
    }
}
