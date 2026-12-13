using System;
using UnityEngine;

namespace RunCyra.Biomechanics
{
    [Serializable]
    public class LateralGastroStabilizationDynamics
    {
        public float lateralGastroTensionN = 2150.0f; // Lateral triceps surae tension
        public float subtalarStabilizationTorqueNm = 38.5f; // Anti-eversion/inversion torque
        public float medialLateralTensionRatio = 0.65f; // Ideal triceps surae balance
        public float curveRunningEfficiencyGainPercent = 12.8f; // Centripetal force transmission
    }

    /// <summary>
    /// Master Gastrocnemius Lateral Head Centripetal Torque & Asymmetric Ankle Stabilization Engine.
    /// Simulates lateral gastrocnemius muscle force balancing the larger medial head, generating subtalar
    /// torque to stabilize the ankle during extreme curve running and asymmetric track loading.
    /// </summary>
    public class GastrocnemiusLateralStabilizationEngine : MonoBehaviour
    {
        public static GastrocnemiusLateralStabilizationEngine Instance { get; private set; }

        [Header("Gastrocnemius Lateralis Telemetry")]
        public LateralGastroStabilizationDynamics activeStabilization = new LateralGastroStabilizationDynamics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public LateralGastroStabilizationDynamics CalculateLateralGastroStabilization(float lateralActivation01, float centripetalLoadN)
        {
            activeStabilization.lateralGastroTensionN = Mathf.Lerp(800.0f, 2450.0f, lateralActivation01);
            activeStabilization.subtalarStabilizationTorqueNm = Mathf.Lerp(12.0f, 44.0f, lateralActivation01);

            // Bilateral balance ratio prevents medial malleolar tipping:
            activeStabilization.medialLateralTensionRatio = Mathf.Lerp(0.45f, 0.68f, lateralActivation01);
            activeStabilization.curveRunningEfficiencyGainPercent = Mathf.Lerp(3.5f, 14.5f, lateralActivation01);

            Debug.Log($"[Gastro Lateralis Stabilizer] 🦵 VNĚJŠÍ HLAVA LÝTKOVÉHO SVALU (GASTROCNEMIUS LATERALIS): Tah svalu: {activeStabilization.lateralGastroTensionN:F0} N | Stabilizační moment hlezna: {activeStabilization.subtalarStabilizationTorqueNm:F1} Nm | Poměr tahů (Lat/Med): {activeStabilization.medialLateralTensionRatio:F2} (Účinnost v zatáčce: +{activeStabilization.curveRunningEfficiencyGainPercent:F1}%)!");
            return activeStabilization;
        }
    }
}
