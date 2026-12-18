using System;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// AAA Champion Alpine Astrophysics Observatory & High-Altitude Retreat Service.
    /// Manages the champion's private 3,100m elevation Alpine estate equipped with a robotic optical telescope dome:
    /// High-altitude natural hypoxia (endogenous EPO & red blood cell boost), zero light pollution stargazing, and +65% Intellectual Prestige.
    /// </summary>
    public class ChampionAlpineAstrophysicsObservatoryService : MonoBehaviour
    {
        [System.Serializable]
        public struct AlpineObservatoryState
        {
            public string observatoryLocation;   // "Jungfraujoch Peak, Swiss Alps (3,100m)"
            public float retreatAltitudeMeters;  // 3,100m
            public float endogenousEpoBoostPct;  // +18.5% RBC increase
            public float intellectualPrestigeBonusPct;// +65.0%
            public bool isRoboticTelescopeActive;
            public string observatoryManifest;
        }

        /// <summary>
        /// Pure static calculation of alpine astrophysics retreat and altitude adaptation.
        /// </summary>
        public static AlpineObservatoryState EvaluateAlpineRetreat(
            int altitudeStayDays,
            int careerOlympicGolds)
        {
            int days = Mathf.Clamp(altitudeStayDays, 7, 28);
            float epo = Mathf.Clamp(8.0f + (days * 0.45f), 8.0f, 18.5f);
            float prestige = Mathf.Clamp(35.0f + (careerOlympicGolds * 6.0f), 35.0f, 65.0f);

            string manifest = $"ALPINE OBSERVATORY (3,100m): {days} Days Altitude Acclimation | Endogenous EPO: +{epo:F1}% | Intellectual Prestige: +{prestige:F0}%";

            return new AlpineObservatoryState
            {
                observatoryLocation = "Swiss Alpine Ridge (3,100m Elevation)",
                retreatAltitudeMeters = 3100.0f,
                endogenousEpoBoostPct = epo,
                intellectualPrestigeBonusPct = prestige,
                isRoboticTelescopeActive = true,
                observatoryManifest = manifest
            };
        }
    }
}
