using System;
using UnityEngine;

namespace RunCyra.Stadium
{
    [Serializable]
    public class TurfDivotDynamics
    {
        public float javelinSpearHoleDepthMm = 120.0f; // Deep spear puncture
        public float hydraulicTampPressureMpa = 1.4f; // Root compaction pressure
        public float turfSurfaceLevelingAccuracyMm = 0.85f; // Seamless planar finish
        public float sandSoilInfillDensityKgM3 = 1450.0f; // Bio-root composite
        public bool isTurfRepairedAndSeamless = true; // Complete safe restoration
    }

    /// <summary>
    /// Master Infield Turf Divot Repair & Hydraulic Compaction Engine.
    /// Simulates pneumatic plugging and hydraulic tamping of deep javelin spear punctures (120mm)
    /// and hammer landing impact craters, restoring seamless hybrid grass root stability.
    /// </summary>
    public class InfieldTurfDivotRepairEngine : MonoBehaviour
    {
        public static InfieldTurfDivotRepairEngine Instance { get; private set; }

        [Header("Turf Divot Telemetry")]
        public TurfDivotDynamics activeDivot = new TurfDivotDynamics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public TurfDivotDynamics RepairImpactCavity(string implementType, float cavityDepthMm)
        {
            activeDivot.javelinSpearHoleDepthMm = cavityDepthMm;
            activeDivot.hydraulicTampPressureMpa = 1.45f;
            activeDivot.turfSurfaceLevelingAccuracyMm = 0.75f;
            activeDivot.isTurfRepairedAndSeamless = true;

            Debug.Log($"[Turf Divot Repair] 🌱 OPRAVA TRÁVNÍKU PO DOPADU ({implementType.ToUpper()}): Hloubka kráteru: {activeDivot.javelinSpearHoleDepthMm:F0} mm | Tlak hydraulického pěchu: {activeDivot.hydraulicTampPressureMpa:F2} MPa | Rovinnost povrchu: ±{activeDivot.turfSurfaceLevelingAccuracyMm:F2} mm (Zacelení trávníku: DOKONČENO)!");
            return activeDivot;
        }
    }
}
