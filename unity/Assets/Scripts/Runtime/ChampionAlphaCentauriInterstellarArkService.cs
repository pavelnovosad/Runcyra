using System;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// AAA Champion Alpha Centauri Interstellar Generational Ark Suite Service.
    /// Manages the champion's relativistic interstellar sanctuary ship orbiting the triple star system Alpha Centauri (4.37 light years from Sol):
    /// Antimatter/fusion propulsion biosphere, sub-light velocity relativistic longevity, and +100% Omnipotent Sovereign Apex Prestige.
    /// </summary>
    public class ChampionAlphaCentauriInterstellarArkService : MonoBehaviour
    {
        [System.Serializable]
        public struct InterstellarArkState
        {
            public string sanctuaryArkName;      // "Centaurus Omnipotent Sovereign Ark"
            public float distanceFromSolLightYears;// 4.37 Light Years
            public float omnipotentPrestigeBonusPct;// +100.0%
            public bool isRelativisticPropulsionActive;
            public string interstellarArkManifest;
        }

        /// <summary>
        /// Pure static calculation of Alpha Centauri interstellar ark operations and prestige.
        /// </summary>
        public static InterstellarArkState EvaluateInterstellarArk(
            int interstellarVoyageYears,
            int careerOlympicGolds)
        {
            int years = Mathf.Clamp(interstellarVoyageYears, 1, 10);
            float prestige = Mathf.Clamp(80.0f + (years * 2.0f) + (careerOlympicGolds * 4.0f), 80.0f, 100.0f);

            string manifest = $"ALPHA CENTAURI ARK (4.37 Light Years): {years} Years Relativistic Voyage | Fusion Biosphere | Omnipotent Prestige: +{prestige:F0}% [APEX PRESTIGE MAX]";

            return new InterstellarArkState
            {
                sanctuaryArkName = "Centaurus Omnipotent Sovereign Ark",
                distanceFromSolLightYears = 4.37f,
                omnipotentPrestigeBonusPct = prestige,
                isRelativisticPropulsionActive = true,
                interstellarArkManifest = manifest
            };
        }
    }
}
