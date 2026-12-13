using System;
using UnityEngine;

namespace RunCyra.Biomechanics
{
    [Serializable]
    public class DorsalElevationDynamics
    {
        public float edbPreTensionN = 260.0f; // Active dorsal toe elevation
        public float preTouchdownToeElevationDeg = 14.5f; // Optimal spike attack angle
        public float eccentricTouchdownBrakingTorqueNm = 22.5f; // Prevents toe jamming
        public float turfToeInjuryRiskMitigationPercent = 86.5f; // Joint protection
    }

    /// <summary>
    /// Master Extensor Digitorum Brevis (EDB) Pre-Touchdown Phalangeal Elevation & Strike Deceleration Engine.
    /// Simulates dorsal intrinsic foot muscle pre-activation elevating lesser toes prior to ground contact,
    /// establishing optimal spike angle of attack and eccentrically cushioning touchdown impacts under 4.8kN.
    /// </summary>
    public class ExtensorDigitorumBrevisElevationEngine : MonoBehaviour
    {
        public static ExtensorDigitorumBrevisElevationEngine Instance { get; private set; }

        [Header("Extensor Digitorum Brevis Telemetry")]
        public DorsalElevationDynamics activeElevation = new DorsalElevationDynamics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public DorsalElevationDynamics CalculatePreTouchdownElevation(float edbActivation01, float swingPhaseVelocityMs)
        {
            activeElevation.edbPreTensionN = Mathf.Lerp(80.0f, 310.0f, edbActivation01);
            activeElevation.preTouchdownToeElevationDeg = Mathf.Lerp(4.0f, 16.8f, edbActivation01);

            // Eccentric cushioning protects MTP capsular ligaments:
            activeElevation.eccentricTouchdownBrakingTorqueNm = Mathf.Lerp(8.0f, 26.5f, edbActivation01);
            activeElevation.turfToeInjuryRiskMitigationPercent = Mathf.Lerp(45.0f, 94.0f, edbActivation01);

            Debug.Log($"[EDB Dorsal Elevation] 🦶 KRÁTKÝ NATAHOVAČ PRSTŮ (EDB): Dorzální tah: {activeElevation.edbPreTensionN:F0} N | Úhel zvednutí prstců: {activeElevation.preTouchdownToeElevationDeg:F1}° | Excentrické brzdění: {activeElevation.eccentricTouchdownBrakingTorqueNm:F1} Nm (Ochrana kloubních pouzder: {activeElevation.turfToeInjuryRiskMitigationPercent:F1}%)!");
            return activeElevation;
        }
    }
}
