using System;
using UnityEngine;

namespace RunCyra.Biomechanics
{
    [Serializable]
    public class GlutMedPelvicDynamics
    {
        public float gluteusMediusAbductionForceN = 3850.0f; // Primary abductor thrust
        public float pelvicTransverseStabilizationTorqueNm = 165.0f; // Anti-rotational torque
        public float pelvicHorizontalTiltDisplacementDeg = 0.92f; // Rock-solid pelvic plane
        public float stancePhaseForwardForceTransferGainPercent = 16.8f; // Direct kinetic drive
    }

    /// <summary>
    /// Master Gluteus Medius Dynamic Pelvic Horizontal Lock & Tri-Planar Hip Stabilizer Engine.
    /// Simulates powerful abductor and external/internal rotational stabilization by m. gluteus medius
    /// anterior and posterior heads, locking the pelvis level under violent 11.5m/s single-leg impacts.
    /// </summary>
    public class GluteusMediusPelvicLockEngine : MonoBehaviour
    {
        public static GluteusMediusPelvicLockEngine Instance { get; private set; }

        [Header("Gluteus Medius Telemetry")]
        public GlutMedPelvicDynamics activeGlutMed = new GlutMedPelvicDynamics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public GlutMedPelvicDynamics CalculatePelvicLock(float glutMedActivation01, float maximalSprintSpeedMs)
        {
            activeGlutMed.gluteusMediusAbductionForceN = Mathf.Lerp(1200.0f, 4350.0f, glutMedActivation01);
            activeGlutMed.pelvicTransverseStabilizationTorqueNm = Mathf.Lerp(55.0f, 195.0f, glutMedActivation01);

            // Dynamic horizontal lock:
            activeGlutMed.pelvicHorizontalTiltDisplacementDeg = Mathf.Lerp(4.5f, 0.82f, glutMedActivation01);
            activeGlutMed.stancePhaseForwardForceTransferGainPercent = Mathf.Lerp(4.0f, 19.2f, glutMedActivation01);

            Debug.Log($"[Gluteus Medius Lock] 🦵 STŘEDNÍ SVAL HÝŽĎOVÝ (M. GLUTEUS MEDIUS & HORIZONTÁLNÍ ZÁMEK PÁNVE): Abdukční tah: {activeGlutMed.gluteusMediusAbductionForceN:F0} N | Stabilizační moment: {activeGlutMed.pelvicTransverseStabilizationTorqueNm:F1} Nm | Vychýlení pánve: {activeGlutMed.pelvicHorizontalTiltDisplacementDeg:F2}° (Zisk přenosu síly: +{activeGlutMed.stancePhaseForwardForceTransferGainPercent:F1}%)!");
            return activeGlutMed;
        }
    }
}
