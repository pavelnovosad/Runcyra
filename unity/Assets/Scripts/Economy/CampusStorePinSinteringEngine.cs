using System;
using UnityEngine;

namespace RunCyra.Economy
{
    [Serializable]
    public class PinSinteringDynamics
    {
        public float thermalVacuumSinteringTempC = 320.0f; // TiCN sintering temperature
        public float nanoCoatingHardnessHv = 3200.0f; // Vickers micro-hardness (Diamond-like)
        public float abrasiveWearLifeExtensionPercent = 500.0f; // 500% lifespan increase
        public float trackGripConsistencyPercent = 100.0f; // Zero edge degradation
        public bool isTiCNSinteringCompleted = true; // Sintering complete
    }

    /// <summary>
    /// Master Spike Pin TiCN Sintering & Wear Engine.
    /// Simulates 320°C thermal vacuum sintering of Titanium Carbonitride (TiCN) nano-coatings,
    /// achieving 3,200 HV Vickers hardness and extending spike lifespan by +500% on abrasive Mondo tracks.
    /// </summary>
    public class CampusStorePinSinteringEngine : MonoBehaviour
    {
        public static CampusStorePinSinteringEngine Instance { get; private set; }

        [Header("Pin Sintering Telemetry")]
        public PinSinteringDynamics activeSintering = new PinSinteringDynamics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public PinSinteringDynamics SinterTiCNCoating(string pinMaterial, int pinCount)
        {
            activeSintering.thermalVacuumSinteringTempC = 320.0f;
            activeSintering.nanoCoatingHardnessHv = 3200.0f;
            activeSintering.abrasiveWearLifeExtensionPercent = 500.0f;
            activeSintering.trackGripConsistencyPercent = 100.0f;
            activeSintering.isTiCNSinteringCompleted = true;

            Debug.Log($"[Campus Pro-Shop TiCN Sintering Oven] 🔥 VAKUOVÉ SLINUTÍ NANO-POVLAKU TiCN (320°C): Materiál: {pinMaterial} ({pinCount} ks) | Mikrotvrdost: {activeSintering.nanoCoatingHardnessHv:F0} HV | Prodloužení životnosti na Mondo tartanu: +{activeSintering.abrasiveWearLifeExtensionPercent:F0}% (Odolnost proti otěru: MAXIMÁLNÍ 🟢)!");
            return activeSintering;
        }
    }
}
