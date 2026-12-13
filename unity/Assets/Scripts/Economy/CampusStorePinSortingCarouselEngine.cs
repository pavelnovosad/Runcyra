using System;
using UnityEngine;

namespace RunCyra.Economy
{
    [Serializable]
    public class PinSortingDynamics
    {
        public float opticalPitchInspectionPrecisionMm = 0.01f; // 1/4" BSF thread tolerance
        public float roboticSortingCycleTimeSec = 2.4f; // Rapid magnetic pin sorting
        public float crossThreadingRiskEliminationPercent = 100.0f; // Zero thread stripping
        public int sortedPinsInInventoryCount = 240; // Total pins in carousel
        public bool isSpikeThreadStandardVerified = true; // Certified pitch
    }

    /// <summary>
    /// Master Spike Pin Thread Sorter & Auto-Re-threading Engine.
    /// Simulates optical thread pitch verification (0.01 mm precision for 1/4" BSF standard),
    /// robotic magnetic tier sorting in 2.4 seconds, and 100% elimination of cross-threading risks.
    /// </summary>
    public class CampusStorePinSortingCarouselEngine : MonoBehaviour
    {
        public static CampusStorePinSortingCarouselEngine Instance { get; private set; }

        [Header("Pin Sorting Telemetry")]
        public PinSortingDynamics activeSorting = new PinSortingDynamics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public PinSortingDynamics SortAndInspectPins(string pinMaterial, int pinCount)
        {
            activeSorting.opticalPitchInspectionPrecisionMm = 0.01f;
            activeSorting.roboticSortingCycleTimeSec = 2.4f;
            activeSorting.crossThreadingRiskEliminationPercent = 100.0f;
            activeSorting.sortedPinsInInventoryCount += pinCount;
            activeSorting.isSpikeThreadStandardVerified = true;

            Debug.Log($"[Campus Pro-Shop Magnetic Pin Sorter] 🧲 OPTICKÁ KONTROLA A MAGNETICKÉ TŘÍDĚNÍ HŘEBŮ: Materiál: {pinMaterial} ({pinCount} ks) | Přesnost stoupání závitu (1/4\" BSF): ±{activeSorting.opticalPitchInspectionPrecisionMm:F2} mm | Doba třídění: {activeSorting.roboticSortingCycleTimeSec:F1} s | Ochrana proti stržení závitu: {activeSorting.crossThreadingRiskEliminationPercent:F0}% (Závitový profil: DOKONALÝ 🟢)!");
            return activeSorting;
        }
    }
}
