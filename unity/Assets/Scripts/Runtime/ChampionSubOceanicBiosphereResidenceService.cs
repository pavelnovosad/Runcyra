using System;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// AAA Champion 20m Sub-Oceanic Acrylic Biosphere Luxury Residence Service.
    /// Manages the champion's private subsea luxury biosphere residence anchored at 20m depth in the Bahamas:
    /// 360° panoramic acrylic viewing dome over coral reefs, continuous 1.2 ATA mild hyperbaric recovery atmosphere, and +70% Oceanic Sovereign Prestige.
    /// </summary>
    public class ChampionSubOceanicBiosphereResidenceService : MonoBehaviour
    {
        [System.Serializable]
        public struct SubOceanicResidenceState
        {
            public string residenceName;         // "Neptune Sovereign Sub-Oceanic Biosphere"
            public float seabedDepthMeters;      // 20.0m
            public float oceanicPrestigeBonusPct;// +70.0%
            public bool isHyperbaricAtmosphereActive;
            public string subseaResidenceManifest;
        }

        /// <summary>
        /// Pure static calculation of subsea biosphere residence operations and prestige.
        /// </summary>
        public static SubOceanicResidenceState EvaluateSubseaResidence(
            int residenceDays,
            int careerOlympicGolds)
        {
            int days = Mathf.Clamp(residenceDays, 3, 14);
            float prestige = Mathf.Clamp(35.0f + (days * 2.5f) + (careerOlympicGolds * 4.0f), 35.0f, 70.0f);

            string manifest = $"SUB-OCEANIC BIOSPHERE (20m Depth): {days} Days Underwater Residence | 1.2 ATA Ambient O2 | Oceanic Prestige: +{prestige:F0}%";

            return new SubOceanicResidenceState
            {
                residenceName = "Bahamas Coral Reef Subsea Sovereign",
                seabedDepthMeters = 20.0f,
                oceanicPrestigeBonusPct = prestige,
                isHyperbaricAtmosphereActive = true,
                subseaResidenceManifest = manifest
            };
        }
    }
}
