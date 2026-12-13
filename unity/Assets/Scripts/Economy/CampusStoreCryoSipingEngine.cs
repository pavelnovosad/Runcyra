using System;
using UnityEngine;

namespace RunCyra.Economy
{
    [Serializable]
    public class CryoSipingDynamics
    {
        public float laserSipeGrooveWidthMm = 0.30f; // Precision directional micro-grooves
        public float wetTrackFrictionCoefficientMu = 0.89f; // Wet friction surge (normal 0.62)
        public float waterFilmEvacuationEfficiencyPercent = 45.0f; // Aquaplaning prevention
        public float rainyCurveSlipRiskReductionPercent = 78.0f; // Slip safety in rain
        public bool isWetTrackTractionOptimized = true; // Siping completed
    }

    /// <summary>
    /// Master Outsole Micro-Siping Wet Grip Friction Engine.
    /// Simulates cryogenic -40°C rubber freezing and directional laser micro-siping (0.3 mm channels),
    /// boosting wet track friction coefficient (mu 0.89) and preventing block slippage during rainy finals.
    /// </summary>
    public class CampusStoreCryoSipingEngine : MonoBehaviour
    {
        public static CampusStoreCryoSipingEngine Instance { get; private set; }

        [Header("Cryo-Siping Telemetry")]
        public CryoSipingDynamics activeSiping = new CryoSipingDynamics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public CryoSipingDynamics SipeOutsoleForRain(string spikeName)
        {
            activeSiping.laserSipeGrooveWidthMm = 0.30f;
            activeSiping.wetTrackFrictionCoefficientMu = 0.89f;
            activeSiping.waterFilmEvacuationEfficiencyPercent = 45.0f;
            activeSiping.rainyCurveSlipRiskReductionPercent = 78.0f;
            activeSiping.isWetTrackTractionOptimized = true;

            Debug.Log($"[Campus Pro-Shop Cryo-Siping] ❄️ KRYOGENNÍ VYŽLABENÍ PODRÁŽKY PRO DÉŠŤ: Tretry: {spikeName} | Koeficient tření na mokrém tartanu (μ): {activeSiping.wetTrackFrictionCoefficientMu:F2} (nárůst z 0.62) | Odvod vodního filmu: +{activeSiping.waterFilmEvacuationEfficiencyPercent:F0}% | Redukce rizika podklouznutí: -{activeSiping.rainyCurveSlipRiskReductionPercent:F0}% (Trakce v dešti: DOKONALÁ 🟢)!");
            return activeSiping;
        }
    }
}
