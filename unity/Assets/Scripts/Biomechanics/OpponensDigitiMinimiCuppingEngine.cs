using System;
using UnityEngine;

namespace RunCyra.Biomechanics
{
    [Serializable]
    public class LateralCuppingDynamics
    {
        public float odmOppositionTorqueNm = 14.5f; // Active 5th metatarsal opposition
        public float lateralMarginCuppingAngleDeg = 3.8f; // Deepens transverse dome
        public float transverseDomeDepthGainMm = 1.6f; // Vault depth reinforcement
        public float centrifugalBankingStabilityIndex01 = 0.98f; // Resists lateral splay
    }

    /// <summary>
    /// Master Opponens Digiti Minimi Lateral Arch Cupping & Transverse Dome Deepening Engine.
    /// Simulates active opposition of the 5th metatarsal toward the 1st ray by m. opponens digiti minimi,
    /// cupping the lateral plantar margin to deepen the transverse foot dome during high-speed curve banking.
    /// </summary>
    public class OpponensDigitiMinimiCuppingEngine : MonoBehaviour
    {
        public static OpponensDigitiMinimiCuppingEngine Instance { get; private set; }

        [Header("Opponens Digiti Minimi Telemetry")]
        public LateralCuppingDynamics activeCupping = new LateralCuppingDynamics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public LateralCuppingDynamics CalculateLateralCupping(float odmActivation01, float lateralGForce)
        {
            activeCupping.odmOppositionTorqueNm = Mathf.Lerp(4.5f, 18.0f, odmActivation01);
            activeCupping.lateralMarginCuppingAngleDeg = Mathf.Lerp(1.2f, 4.8f, odmActivation01);

            // Transverse dome deepening creates rigid concave scoop:
            activeCupping.transverseDomeDepthGainMm = Mathf.Lerp(0.4f, 2.2f, odmActivation01);
            activeCupping.centrifugalBankingStabilityIndex01 = Mathf.Lerp(0.80f, 0.99f, odmActivation01);

            Debug.Log($"[ODM Lateral Cupping] 🦶 OPONENT MALÍKU & PROHLOUBENÍ KLENBY (ODM): Opoziční moment: {activeCupping.odmOppositionTorqueNm:F1} Nm | Úhel sevření vnější hrany: {activeCupping.lateralMarginCuppingAngleDeg:F1}° | Prohloubení příčné klenby: +{activeCupping.transverseDomeDepthGainMm:F1} mm (Stabilita v klopené zatáčce: {activeCupping.centrifugalBankingStabilityIndex01 * 100f:F1}%)!");
            return activeCupping;
        }
    }
}
