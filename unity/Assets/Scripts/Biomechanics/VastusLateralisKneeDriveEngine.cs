using System;
using UnityEngine;

namespace RunCyra.Biomechanics
{
    [Serializable]
    public class VLDynamics
    {
        public float vlTensionN = 3450.0f; // Explosive lateral quadriceps thrust
        public float lateralRetinacularTorqueNm = 78.0f; // Lateral balance torque
        public float vastiCoActivationRatio = 1.21f; // Balanced lateral-to-medial force ratio
        public float explosiveKneeDriveGainPercent = 14.8f; // Forward sprint propulsion boost
    }

    /// <summary>
    /// Master Vastus Lateralis Explosive Knee Drive & Lateral Retinacular Balance Engine.
    /// Simulates primary knee extension propulsion by m. vastus lateralis, co-activating
    /// with VMO in a 1.21:1 balanced ratio to produce massive extension torques (Text > 450 Nm).
    /// </summary>
    public class VastusLateralisKneeDriveEngine : MonoBehaviour
    {
        public static VastusLateralisKneeDriveEngine Instance { get; private set; }

        [Header("Vastus Lateralis Telemetry")]
        public VLDynamics activeVL = new VLDynamics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public VLDynamics CalculateKneeDrive(float vlActivation01, float stancePhaseSprintVelocityMs)
        {
            activeVL.vlTensionN = Mathf.Lerp(1100.0f, 3850.0f, vlActivation01);
            activeVL.lateralRetinacularTorqueNm = Mathf.Lerp(28.0f, 92.0f, vlActivation01);

            // Quadriceps balance ratio:
            activeVL.vastiCoActivationRatio = Mathf.Lerp(1.35f, 1.21f, vlActivation01);
            activeVL.explosiveKneeDriveGainPercent = Mathf.Lerp(3.5f, 16.5f, vlActivation01);

            Debug.Log($"[Vastus Lateralis Drive] 🦵 ŠIROKÝ ZEVNÍ SVAL STEHNA (M. VASTUS LATERALIS): Tah čtyřhlavého svalu: {activeVL.vlTensionN:F0} N | Laterální moment: {activeVL.lateralRetinacularTorqueNm:F1} Nm | Poměr VL/VMO: {activeVL.vastiCoActivationRatio:F2}:1 (Zisk síly odrazu: +{activeVL.explosiveKneeDriveGainPercent:F1}%)!");
            return activeVL;
        }
    }
}
