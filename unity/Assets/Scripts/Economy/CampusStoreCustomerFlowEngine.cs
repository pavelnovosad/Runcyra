using System;
using UnityEngine;

namespace RunCyra.Economy
{
    [Serializable]
    public class CampusStoreRetailDynamics
    {
        public int dailyStoreVisitorsCount = 1450; // High-traffic campus athletics boutique
        public float conversionRatePercent = 38.5f; // Store purchase conversion
        public float inStoreCustomFittingSatisfactionPercent = 98.2f; // Custom spike fitting
        public int activeCustomSpikesTunedToday = 84; // Custom carbon plate adjustments
        public bool isFlagshipShowroomPeakState = true; // Premium retail state
    }

    /// <summary>
    /// Master Campus Flagship Pro Shop Customer Flow & Retail Experience Engine.
    /// Simulates flagship athletic retail dynamics: custom spike stiffness profiling,
    /// seamless aerodynamic race suit fittings, smartwatch telemetry pairing, and daily visitor footfall.
    /// </summary>
    public class CampusStoreCustomerFlowEngine : MonoBehaviour
    {
        public static CampusStoreCustomerFlowEngine Instance { get; private set; }

        [Header("Campus Retail Telemetry")]
        public CampusStoreRetailDynamics activeRetail = new CampusStoreRetailDynamics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public CampusStoreRetailDynamics RecordSpikeTuningSession(string athleteName, string spikeModelName)
        {
            activeRetail.activeCustomSpikesTunedToday++;
            activeRetail.dailyStoreVisitorsCount += 5;
            activeRetail.conversionRatePercent = 38.5f;
            activeRetail.isFlagshipShowroomPeakState = true;

            Debug.Log($"[Campus Flagship Pro Shop] 🛍️ RUN CYRA PRO ATHLETICS STORE: Atlet: {athleteName} | Tretry na míru: {spikeModelName} | Denní návštěvnost: {activeRetail.dailyStoreVisitorsCount} zákazníků | Spokojenost s fittingem: {activeRetail.inStoreCustomFittingSatisfactionPercent:F1}% (Stav vlajkového obchodu: ŠPIČKOVÝ 🟢)!");
            return activeRetail;
        }
    }
}
