using System;
using UnityEngine;

namespace RunCyra.Biomechanics
{
    [Serializable]
    public class SMDynamics
    {
        public float semimembranosusTensionN = 4680.0f; // Deep medial hamstring tension
        public float posteriorObliqueLigamentTorqueNm = 88.5f; // Knee hyperextension lock
        public float posteriorCapsuleProtectionPercent = 98.8f; // Joint stabilization
        public float groundImpulseTransmissionGainPercent = 16.5f; // Pure forward drive
    }

    /// <summary>
    /// Master Semimembranosus Deep Medial Knee & Posterior Capsule Stabilization Engine.
    /// Simulates powerful deep medial hamstring tendon force inserting into the posterior medial
    /// tibial condyle and oblique popliteal ligament, locking knee terminal extension and preventing hyperextension.
    /// </summary>
    public class SemimembranosusPosteriorCapsuleEngine : MonoBehaviour
    {
        public static SemimembranosusPosteriorCapsuleEngine Instance { get; private set; }

        [Header("Semimembranosus Telemetry")]
        public SMDynamics activeSM = new SMDynamics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public SMDynamics CalculatePosteriorCapsuleLock(float smActivation01, float groundReactionForceN)
        {
            activeSM.semimembranosusTensionN = Mathf.Lerp(1600.0f, 5250.0f, smActivation01);
            activeSM.posteriorObliqueLigamentTorqueNm = Mathf.Lerp(30.0f, 105.0f, smActivation01);

            // Posterior capsule defense & ground impulse transfer:
            activeSM.posteriorCapsuleProtectionPercent = Mathf.Lerp(70.0f, 99.5f, smActivation01);
            activeSM.groundImpulseTransmissionGainPercent = Mathf.Lerp(4.5f, 18.2f, smActivation01);

            Debug.Log($"[Semimembranosus Posterior Lock] 🦵 POLOBLANITÝ SVAL (M. SEMIMEMBRANOSUS & ZADNÍ POUZDRO KOLENE): Tah šlachy: {activeSM.semimembranosusTensionN:F0} N | Stabilizační moment zadního pouzdra: {activeSM.posteriorObliqueLigamentTorqueNm:F1} Nm | Ochrana před hyperextenzí: {activeSM.posteriorCapsuleProtectionPercent:F1}% (Zisk přenosu impulsu: +{activeSM.groundImpulseTransmissionGainPercent:F1}%)!");
            return activeSM;
        }
    }
}
