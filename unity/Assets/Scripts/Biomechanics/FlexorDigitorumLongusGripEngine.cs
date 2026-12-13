using System;
using UnityEngine;

namespace RunCyra.Biomechanics
{
    [Serializable]
    public class FDLClawGripDynamics
    {
        public float fdlTendonTensionN = 480.0f; // Distal phalangeal claw grip
        public float effectiveTangentialFrictionCoeff = 1.28f; // Track surface adhesion
        public float backwardSlipSuppressionPercent = 94.5f; // Zero loss acceleration
        public float forwardAccelerationDriveGainPercent = 9.6f; // Explosive push-off boost
    }

    /// <summary>
    /// Master Flexor Digitorum Longus (FDL) Multi-Digit Claw Traction & Stance Grip Engine.
    /// Simulates terminal clawing flexion of digits 2–5 by m. flexor digitorum longus, digging
    /// the spike pins firmly into Mondo synthetic track granules during high-acceleration forward drive.
    /// </summary>
    public class FlexorDigitorumLongusGripEngine : MonoBehaviour
    {
        public static FlexorDigitorumLongusGripEngine Instance { get; private set; }

        [Header("Flexor Digitorum Longus Telemetry")]
        public FDLClawGripDynamics activeGrip = new FDLClawGripDynamics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public FDLClawGripDynamics CalculateClawGrip(float fdlActivation01, float forwardAccelerationMs2)
        {
            activeGrip.fdlTendonTensionN = Mathf.Lerp(140.0f, 560.0f, fdlActivation01);
            activeGrip.effectiveTangentialFrictionCoeff = Mathf.Lerp(0.95f, 1.34f, fdlActivation01);

            // Backward slip elimination:
            activeGrip.backwardSlipSuppressionPercent = Mathf.Lerp(60.0f, 98.0f, fdlActivation01);
            activeGrip.forwardAccelerationDriveGainPercent = Mathf.Lerp(2.5f, 11.8f, fdlActivation01);

            Debug.Log($"[FDL Multi-Digit Grip] 🦶 DLOUHÝ OHYBAČ PRSTŮ (M. FLEXOR DIGITORUM LONGUS): Tah šlach prstců: {activeGrip.fdlTendonTensionN:F0} N | Frikční koeficient s dráhou: {activeGrip.effectiveTangentialFrictionCoeff:F2} | Ochrana proti prokluzu: {activeGrip.backwardSlipSuppressionPercent:F1}% (Zrychlení akcelerace: +{activeGrip.forwardAccelerationDriveGainPercent:F1}%)!");
            return activeGrip;
        }
    }
}
