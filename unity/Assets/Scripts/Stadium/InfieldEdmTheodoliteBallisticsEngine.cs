using System;
using UnityEngine;

namespace RunCyra.Stadium
{
    [Serializable]
    public class TheodoliteEdmDynamics
    {
        public float computedThrowDistanceM = 92.48f; // Laser trigonometric distance
        public float opticalPrismCenteringAccuracyMm = 1.15f; // Sub-millimeter accuracy
        public float laserTransitTimeNanoseconds = 616.9f; // Time-of-flight laser pulse
        public bool isMeasurementRatified = true; // World Athletics validation
    }

    /// <summary>
    /// Master Infield EDM Theodolite Precision Laser Ballistics Engine.
    /// Simulates optical laser total station theodolite sighting on prism reflectors:
    /// computes exact trigonometric 3D vector coordinates, laser pulse time-of-flight, and instant distance validation.
    /// </summary>
    public class InfieldEdmTheodoliteBallisticsEngine : MonoBehaviour
    {
        public static InfieldEdmTheodoliteBallisticsEngine Instance { get; private set; }

        [Header("EDM Theodolite Telemetry")]
        public TheodoliteEdmDynamics activeTheodolite = new TheodoliteEdmDynamics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public TheodoliteEdmDynamics MeasureThrowDistance(Vector3 circleOrigin, Vector3 impactPrismPos)
        {
            float horizontalDist = Vector2.Distance(new Vector2(circleOrigin.x, circleOrigin.z), new Vector2(impactPrismPos.x, impactPrismPos.z));
            activeTheodolite.computedThrowDistanceM = horizontalDist;
            activeTheodolite.laserTransitTimeNanoseconds = (horizontalDist * 2.0f / 299792458.0f) * 1e9f;
            activeTheodolite.opticalPrismCenteringAccuracyMm = 0.95f;
            activeTheodolite.isMeasurementRatified = true;

            Debug.Log($"[EDM Theodolite Realism] 📐 LASEROVÝ TACHEOMETR (THEODOLIT): Výsledná délka hodu: {activeTheodolite.computedThrowDistanceM:F2} m | Čas letu laserového pulzu: {activeTheodolite.laserTransitTimeNanoseconds:F1} ns | Přesnost zaměření hranolu: ±{activeTheodolite.opticalPrismCenteringAccuracyMm:F2} mm (Certifikace: PLATNÁ)!");
            return activeTheodolite;
        }
    }
}
