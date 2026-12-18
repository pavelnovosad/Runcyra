using System;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// AAA Champion Arctic Glacier Research Geodesic Dome Retreat Service.
    /// Manages the champion's private High-Arctic Svalbard geodesic glass research biosphere:
    /// Extreme sub-zero cryo-mental conditioning, Aurora Borealis circadian reset, polar climate research sponsorship, and +65% Pioneer Prestige.
    /// </summary>
    public class ChampionArcticGlacierResearchDômeService : MonoBehaviour
    {
        [System.Serializable]
        public struct ArcticDomeState
        {
            public string domeLocation;          // "Longyearbyen, Svalbard (78° North)"
            public float ambientTemperatureCelsius;// -28.0°C
            public float polarMentalResilienceBoostPct;// +45.0%
            public float pioneerPrestigeBonusPct;// +65.0%
            public bool isAuroraGeodesicObservatoryActive;
            public string arcticDomeManifest;
        }

        /// <summary>
        /// Pure static calculation of arctic research dome operations and pioneer prestige.
        /// </summary>
        public static ArcticDomeState EvaluateArcticDome(
            int polarExpeditionDays,
            int careerOlympicGolds)
        {
            int days = Mathf.Clamp(polarExpeditionDays, 7, 30);
            float resilience = 20.0f + ((days / 30.0f) * 25.0f); // Up to +45%
            float prestige = Mathf.Clamp(35.0f + (days * 0.5f) + (careerOlympicGolds * 4.0f), 35.0f, 65.0f);

            string manifest = $"ARCTIC GLACIER BIOSPHERE (78°N): {days} Days Polar Expedition | Mental Resilience: +{resilience:F0}% | Pioneer Prestige: +{prestige:F0}%";

            return new ArcticDomeState
            {
                domeLocation = "Svalbard Glacier Geodesic Biosphere Dome",
                ambientTemperatureCelsius = -28.0f,
                polarMentalResilienceBoostPct = resilience,
                pioneerPrestigeBonusPct = prestige,
                isAuroraGeodesicObservatoryActive = true,
                arcticDomeManifest = manifest
            };
        }
    }
}
