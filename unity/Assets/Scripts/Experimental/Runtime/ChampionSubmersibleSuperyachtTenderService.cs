using System;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// AAA Champion Deep-Sea Submersible Tender & Coral Reef Exploration Service.
    /// Manages the champion's private 3-person deep-sea luxury submarine tender (300m depth capability):
    /// Panoramic acrylic sphere viewport, zero-gravity hydrostatic sensory rest, marine conservation missions, and +65% Oceanic Sovereign Prestige.
    /// </summary>
    public class ChampionSubmersibleSuperyachtTenderService : MonoBehaviour
    {
        [System.Serializable]
        public struct SubmersibleTenderState
        {
            public string submersibleClass;      // "C-Explorer 3 Luxury Deep-Sea Submersible"
            public float maximumOperatingDepthMeters;// 300.0m
            public float oceanicPrestigeBonusPct;// +65.0%
            public bool isAcrylicViewSphereOperational;
            public string submersibleManifest;
        }

        /// <summary>
        /// Pure static calculation of submarine tender exploration and oceanic prestige.
        /// </summary>
        public static SubmersibleTenderState EvaluateSubmersible(
            int diveHours,
            int careerOlympicGolds)
        {
            int hours = Mathf.Clamp(diveHours, 2, 8);
            float prestige = Mathf.Clamp(35.0f + (hours * 3.5f) + (careerOlympicGolds * 4.0f), 35.0f, 65.0f);

            string manifest = $"DEEP-SEA SUBMERSIBLE (300m Depth): {hours} Hours Deep Coral Dive | Sensory Deprivation Rest | Oceanic Prestige: +{prestige:F0}%";

            return new SubmersibleTenderState
            {
                submersibleClass = "Triton 3300/3 Luxury Submersible Tender",
                maximumOperatingDepthMeters = 300.0f,
                oceanicPrestigeBonusPct = prestige,
                isAcrylicViewSphereOperational = true,
                submersibleManifest = manifest
            };
        }
    }
}
