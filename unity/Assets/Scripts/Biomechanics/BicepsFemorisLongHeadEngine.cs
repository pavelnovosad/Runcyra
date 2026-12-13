using System;
using UnityEngine;

namespace RunCyra.Biomechanics
{
    [Serializable]
    public class BFLHDynamics
    {
        public float bflhTensileForceN = 4450.0f; // Bi-articular hamstring thrust
        public float fibularExternalRotationTorqueNm = 82.5f; // Lateral knee stabilization
        public float lateSwingKneeDecelerationControlPercent = 94.2f; // Strain prevention
        public float heelRecoveryVelocityMs = 12.85f; // Explosive heel flick speed
    }

    /// <summary>
    /// Master Biceps Femoris Long Head Bi-Articular Catapult & Knee Flexion Acceleration Engine.
    /// Simulates powerful eccentric deceleration of knee extension at terminal swing and explosive
    /// concentric knee flexion and hip extension by m. biceps femoris caput longum.
    /// </summary>
    public class BicepsFemorisLongHeadEngine : MonoBehaviour
    {
        public static BicepsFemorisLongHeadEngine Instance { get; private set; }

        [Header("Biceps Femoris Long Head Telemetry")]
        public BFLHDynamics activeBFLH = new BFLHDynamics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public BFLHDynamics CalculateHamstringDynamics(float bflhActivation01, float kneeExtensionSpeedDegS)
        {
            activeBFLH.bflhTensileForceN = Mathf.Lerp(1500.0f, 5100.0f, bflhActivation01);
            activeBFLH.fibularExternalRotationTorqueNm = Mathf.Lerp(28.0f, 96.0f, bflhActivation01);

            // Eccentric deceleration & rapid heel recovery:
            activeBFLH.lateSwingKneeDecelerationControlPercent = Mathf.Lerp(60.0f, 98.5f, bflhActivation01);
            activeBFLH.heelRecoveryVelocityMs = Mathf.Lerp(7.8f, 13.8f, bflhActivation01);

            Debug.Log($"[BFLH Hamstring Catapult] 🦵 DVOJHLAVÝ SVAL STEHENNÍ (M. BICEPS FEMORIS CAPUT LONGUM): Tah šlachy: {activeBFLH.bflhTensileForceN:F0} N | Zevní rotační moment: {activeBFLH.fibularExternalRotationTorqueNm:F1} Nm | Kontrola brzdění extenze: {activeBFLH.lateSwingKneeDecelerationControlPercent:F1}% (Rychlost přítahu paty: {activeBFLH.heelRecoveryVelocityMs:F2} m/s)!");
            return activeBFLH;
        }
    }
}
