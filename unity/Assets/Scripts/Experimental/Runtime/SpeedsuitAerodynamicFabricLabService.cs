using System;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// AAA Speedsuit Aerodynamic Fabric & Dimpled Vortex Generator Lab Service.
    /// Manages custom aerodynamic sprint suits: Dimpled vortex textures (golf-ball boundary layer effect on shoulders/thighs),
    /// graduated compression zones (24 mmHg), and aerodynamic CdA drag reductions (-3% to -7%).
    /// </summary>
    public class SpeedsuitAerodynamicFabricLabService : MonoBehaviour
    {
        public enum SpeedsuitFabricTextureType
        {
            SmoothSpandexStandard,
            RibbedTripStripTexture,
            DimpledVortexAirfoilPattern
        }

        [System.Serializable]
        public struct SpeedsuitAeroProfile
        {
            public SpeedsuitFabricTextureType fabricType;
            public float aerodynamicDragReductionPct;// -0.0% to -6.8%
            public float powerSavingsWattsAtTopSpeed;// 0W to 22W
            public float compressionPressureMmHg;    // 15 to 28 mmHg
            public float lactateBufferingSynergyPct; // +5% to +12%
            public string speedsuitDiagnostic;
        }

        /// <summary>
        /// Pure static evaluation of speedsuit aerodynamic performance and power savings.
        /// </summary>
        public static SpeedsuitAeroProfile EvaluateSpeedsuit(
            SpeedsuitFabricTextureType fabric,
            int compressionLevel = 24)
        {
            float dragReduction;
            float wattage;
            float synergy;
            string desc;

            switch (fabric)
            {
                case SpeedsuitFabricTextureType.DimpledVortexAirfoilPattern:
                    dragReduction = 6.5f; // -6.5% aerodynamic drag
                    wattage = 22.0f;      // 22 Watts saved at 43.5 km/h
                    synergy = 12.0f;
                    desc = "Dimpled Vortex Pattern: Boundary layer turbulence reduces trailing wake vortex.";
                    break;

                case SpeedsuitFabricTextureType.RibbedTripStripTexture:
                    dragReduction = 4.2f;
                    wattage = 14.0f;
                    synergy = 8.0f;
                    desc = "Ribbed Trip Strips: Deltoid tripping wires delay flow separation.";
                    break;

                case SpeedsuitFabricTextureType.SmoothSpandexStandard:
                default:
                    dragReduction = 1.0f;
                    wattage = 3.0f;
                    synergy = 3.0f;
                    desc = "Standard Smooth Spandex: Baseline fabric properties.";
                    break;
            }

            return new SpeedsuitAeroProfile
            {
                fabricType = fabric,
                aerodynamicDragReductionPct = dragReduction,
                powerSavingsWattsAtTopSpeed = wattage,
                compressionPressureMmHg = compressionLevel,
                lactateBufferingSynergyPct = synergy,
                speedsuitDiagnostic = desc
            };
        }
    }
}
