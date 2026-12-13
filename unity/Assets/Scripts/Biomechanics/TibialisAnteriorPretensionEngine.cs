using System;
using UnityEngine;

namespace RunCyra.Biomechanics
{
    [Serializable]
    public class TibialisPretensionState
    {
        public float dorsiflexionAngularVelocityDegS = 420.0f; // Rapid pre-strike toe lift
        public float anklePretensionTorqueNm = 48.0f; // Isometric dorsiflexion torque
        public float preContactStiffnessGainPercent = 28.5f; // Pre-loaded Achilles tension
        public float stanceComplianceDelayMs = 0.0f; // Zero lag on touchdown
    }

    /// <summary>
    /// Master Tibialis Anterior Pre-Contact Ankle Pretensioning & Flight Stiffness Engine.
    /// Simulates rapid swing-phase ankle dorsiflexion, pre-tensioning the Achilles tendon aponeurosis
    /// prior to ground strike, eliminating compliance lag and boosting immediate elastic force recoil.
    /// </summary>
    public class TibialisAnteriorPretensionEngine : MonoBehaviour
    {
        public static TibialisAnteriorPretensionEngine Instance { get; private set; }

        [Header("Tibialis Anterior Telemetry")]
        public TibialisPretensionState activePretension = new TibialisPretensionState();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public TibialisPretensionState CalculateAnklePretension(float neuralFeedforwardActivation01)
        {
            activePretension.dorsiflexionAngularVelocityDegS = Mathf.Lerp(280.0f, 520.0f, neuralFeedforwardActivation01);
            activePretension.anklePretensionTorqueNm = Mathf.Lerp(32.0f, 64.0f, neuralFeedforwardActivation01);

            // Pre-contact tension eliminates heel collapse and compliance lag
            activePretension.preContactStiffnessGainPercent = Mathf.Lerp(15.0f, 38.0f, neuralFeedforwardActivation01);
            activePretension.stanceComplianceDelayMs = Mathf.Lerp(6.5f, 0.0f, neuralFeedforwardActivation01);

            Debug.Log($"[Tibialis Pretension] ⚡ PŘEDNÍ SVAL HOLENNÍ (TIBIALIS ANTERIOR): Úhlová rychlost dorziflexe: {activePretension.dorsiflexionAngularVelocityDegS:F0}°/s | Předpětí kotníku: {activePretension.anklePretensionTorqueNm:F0} Nm | Zisk tuhosti před dopadem: +{activePretension.preContactStiffnessGainPercent:F1}% (Zpoždění odezvy: {activePretension.stanceComplianceDelayMs:F1} ms)!");
            return activePretension;
        }
    }
}
