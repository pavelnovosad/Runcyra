using System;
using UnityEngine;

namespace RunCyra.Economy
{
    [Serializable]
    public class AeroSuitFittingDynamics
    {
        public float testAirVelocityKmH = 50.0f; // Laminar flow wind velocity
        public float baselineDragAreaCdAM2 = 0.58f; // Baseline athlete drag area
        public float fittedRaceSuitDragAreaCdAM2 = 0.54f; // Aero textured suit reduction
        public float aerodynamicDragReductionPercent = 6.9f; // Wind resistance savings
        public float estimated100mTimeSavingsSec = 0.042f; // 100m sprint time reduction
        public bool isAeroSuitFittedOptimally = true; // Perfect aero fit
    }

    /// <summary>
    /// Master In-Store Aerodynamic Suit Fitting Wind Simulation Engine.
    /// Simulates in-store cylindrical aero wind booth testing (50 km/h laminar flow),
    /// evaluating textured trip-strip boundary layer reduction (CdA 0.58 to 0.54 m2) saving +0.042s over 100m.
    /// </summary>
    public class CampusStoreAeroSuitFittingEngine : MonoBehaviour
    {
        public static CampusStoreAeroSuitFittingEngine Instance { get; private set; }

        [Header("Aero Suit Telemetry")]
        public AeroSuitFittingDynamics activeAero = new AeroSuitFittingDynamics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public AeroSuitFittingDynamics TestSpeedsuitInWindBooth(string athleteName, string suitModelName)
        {
            activeAero.testAirVelocityKmH = 50.0f;
            activeAero.baselineDragAreaCdAM2 = 0.58f;
            activeAero.fittedRaceSuitDragAreaCdAM2 = 0.54f;
            activeAero.aerodynamicDragReductionPercent = 6.9f;
            activeAero.estimated100mTimeSavingsSec = 0.042f;
            activeAero.isAeroSuitFittedOptimally = true;

            Debug.Log($"[Campus Pro-Shop Aero Wind Booth] 🌪️ AERODYNAMICKÝ SIMULÁTOR DRESŮ (50 km/h): Atlet: {athleteName} | Kombinéza: {suitModelName} | Efektivní čelní odpor (Cd·A): {activeAero.baselineDragAreaCdAM2:F2} ➔ {activeAero.fittedRaceSuitDragAreaCdAM2:F2} m² (-{activeAero.aerodynamicDragReductionPercent:F1}%) | Odhadovaná časová úspora na 100m: -{activeAero.estimated100mTimeSavingsSec:F3} s (Aerodynamický fitting: DOKONALÝ 🟢)!");
            return activeAero;
        }
    }
}
