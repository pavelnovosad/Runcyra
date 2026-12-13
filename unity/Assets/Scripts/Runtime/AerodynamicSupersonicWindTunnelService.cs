using System;
using UnityEngine;

namespace RunCyra.Career
{
    /// <summary>
    /// AAA Aerodynamic Laminar Wind Tunnel Research Facility Service.
    /// Manages the team's full-scale specialized athletic wind tunnel: Particle Image Velocimetry (PIV) laser smoke analysis,
    /// speedsuit aerodynamic texture optimization, -5.5% drag coefficient (Cd) reduction, and +18W mechanical energy savings.
    /// </summary>
    public class AerodynamicSupersonicWindTunnelService : MonoBehaviour
    {
        [System.Serializable]
        public struct WindTunnelTestReport
        {
            public string testSubjectName;       // e.g. "Sprint Speedsuit Prototype Mk.VI"
            public float windVelocityTestedMps;  // 12.0 m/s (43.2 km/h)
            public float aerodynamicDragReductionPct;// -5.5%
            public float mechanicalPowerSavingsWatts;// +18.5 W
            public bool isLaminarBoundaryLayerOptimized;
            public string windTunnelAeroSummary;
        }

        /// <summary>
        /// Pure static calculation of wind tunnel aerodynamic optimization.
        /// </summary>
        public static WindTunnelTestReport RunWindTunnelAnalysis(
            string prototypeName,
            float sprintTestSpeedMps = 12.0f)
        {
            float dragReduction = 5.5f;
            float wattsSaved = 18.5f;

            string summary = $"WIND TUNNEL PIV TEST [{prototypeName}]: -{dragReduction:F1}% Aerodynamic Drag @ {sprintTestSpeedMps * 3.6f:F1} km/h (+{wattsSaved:F1}W Power Savings)";

            return new WindTunnelTestReport
            {
                testSubjectName = prototypeName,
                windVelocityTestedMps = sprintTestSpeedMps,
                aerodynamicDragReductionPct = dragReduction,
                mechanicalPowerSavingsWatts = wattsSaved,
                isLaminarBoundaryLayerOptimized = true,
                windTunnelAeroSummary = summary
            };
        }
    }
}
