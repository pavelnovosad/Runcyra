using System;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// AAA Champion Bespoke Hypercar Atelier & Olympic Carbon Garage Service.
    /// Manages the champion's private custom hypercar collection & carbon-fiber coachbuilding atelier:
    /// Bespoke 1600 HP hypercars (Bugatti Chiron / Pagani Utopia), 24K gold-leaf livery detailing, titanium exhaust acoustics, and +70% Velocity Sovereign Prestige.
    /// </summary>
    public class ChampionPrivateSupercarBespokeGarageService : MonoBehaviour
    {
        [System.Serializable]
        public struct HypercarBespokeState
        {
            public string hypercarModel;         // "Pagani Utopia Olympic Carbon Edition"
            public int horsepowerRating;         // 1600 HP
            public float topSpeedKmh;            // 420.0 km/h
            public float velocityPrestigeBonusPct;// +70.0%
            public bool isGoldLeafLiveryDetailed;
            public string bespokeGarageManifest;
        }

        /// <summary>
        /// Pure static calculation of bespoke hypercar garage operations and prestige.
        /// </summary>
        public static HypercarBespokeState EvaluateHypercarGarage(
            int customHypercarsCount,
            int careerOlympicGolds)
        {
            int cars = Mathf.Clamp(customHypercarsCount, 1, 6);
            float prestige = Mathf.Clamp(35.0f + (cars * 6.0f) + (careerOlympicGolds * 4.0f), 35.0f, 70.0f);

            string manifest = $"BESPOKE HYPERCAR ATELIER: {cars} Custom Olympic Hypercars (1600 HP • 420 km/h) | 24K Gold Livery | Velocity Prestige: +{prestige:F0}%";

            return new HypercarBespokeState
            {
                hypercarModel = "Pagani Utopia Olympic Carbon Atelier",
                horsepowerRating = 1600,
                topSpeedKmh = 420.0f,
                velocityPrestigeBonusPct = prestige,
                isGoldLeafLiveryDetailed = true,
                bespokeGarageManifest = manifest
            };
        }
    }
}
