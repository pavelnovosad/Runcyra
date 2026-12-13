using System;
using UnityEngine;

namespace RunCyra.Economy
{
    [Serializable]
    public class PinApexProjectorDynamics
    {
        public float opticalComparatorMagnificationFactor = 50.0f; // 50x optical shadow projection
        public float digitalCadProfileToleranceMm = 0.002f; // Micron profile matching
        public float apexCurvatureMatchPercent = 99.98f; // CAD overlay score
        public float worldAthleticsTR5CompliancePercent = 100.0f; // WA Rule TR5 legality
        public bool isShadowgraphCadMatchPassed = true; // Inspection passed
    }

    /// <summary>
    /// Master Spike Pin Shadowgraph Apex Contour Engine.
    /// Simulates 50x telecentric optical shadowgraph comparator CAD profile overlay (0.002 mm tolerance),
    /// certifying 99.98% apex curvature match for World Athletics TR5 referee approval.
    /// </summary>
    public class CampusStorePinApexProjectorEngine : MonoBehaviour
    {
        public static CampusStorePinApexProjectorEngine Instance { get; private set; }

        [Header("Pin Apex Projector Telemetry")]
        public PinApexProjectorDynamics activeProjector = new PinApexProjectorDynamics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public PinApexProjectorDynamics ProjectPinApex(string pinMaterial, float pinLengthMm)
        {
            activeProjector.opticalComparatorMagnificationFactor = 50.0f;
            activeProjector.digitalCadProfileToleranceMm = 0.002f;
            activeProjector.apexCurvatureMatchPercent = 99.98f;
            activeProjector.worldAthleticsTR5CompliancePercent = 100.0f;
            activeProjector.isShadowgraphCadMatchPassed = true;

            Debug.Log($"[Campus Pro-Shop Shadowgraph Projector] 📽️ OPTICKÝ STÍNOVÝ KOMPARÁTOR HROTŮ (50x zvětšení): Materiál: {pinMaterial} ({pinLengthMm:F0} mm) | Tolerance vůči CAD šabloně: ±{activeProjector.digitalCadProfileToleranceMm:F3} mm | Shoda profilu hrotu: {activeProjector.apexCurvatureMatchPercent:F2}% (World Athletics TR5 přejímka: SCHVÁLENO 🟢)!");
            return activeProjector;
        }
    }
}
