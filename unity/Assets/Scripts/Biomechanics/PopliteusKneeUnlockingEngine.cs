using System;
using UnityEngine;

namespace RunCyra.Biomechanics
{
    [Serializable]
    public class PopliteusUnlockingDynamics
    {
        public float popliteusUnlockingTorqueNm = 28.5f; // Internal tibial rotation torque
        public float tibialInternalRotationAngleDeg = 5.2f; // Screw-home release angle
        public float kneeFlexionResistanceReductionPercent = 42.5f; // Faster swing transition
        public float initialSwingHeelRecoveryVelocityMs = 7.85f; // Rapid heel flick
    }

    /// <summary>
    /// Master Popliteus Screw-Home Knee Joint Unlocking & Swing Initiation Engine.
    /// Simulates active internal tibial rotation by m. popliteus unlocking the extended knee
    /// screw-home mechanism at toe-off, dramatically speeding up swing-phase knee flexion initiation.
    /// </summary>
    public class PopliteusKneeUnlockingEngine : MonoBehaviour
    {
        public static PopliteusKneeUnlockingEngine Instance { get; private set; }

        [Header("Popliteus Telemetry")]
        public PopliteusUnlockingDynamics activeUnlocking = new PopliteusUnlockingDynamics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public PopliteusUnlockingDynamics CalculateKneeUnlocking(float popliteusActivation01, float toeOffVelocityMs)
        {
            activeUnlocking.popliteusUnlockingTorqueNm = Mathf.Lerp(8.0f, 34.0f, popliteusActivation01);
            activeUnlocking.tibialInternalRotationAngleDeg = Mathf.Lerp(1.5f, 6.0f, popliteusActivation01);

            // Reduces initial knee flexion inertia:
            activeUnlocking.kneeFlexionResistanceReductionPercent = Mathf.Lerp(15.0f, 48.0f, popliteusActivation01);
            activeUnlocking.initialSwingHeelRecoveryVelocityMs = Mathf.Lerp(4.5f, 8.4f, popliteusActivation01);

            Debug.Log($"[Popliteus Knee Unlock] 🦵 ZÁKOLENNÍ SVAL (M. POPLITEUS & ODEMKNUTÍ KOLENE): Odemykací moment: {activeUnlocking.popliteusUnlockingTorqueNm:F1} Nm | Vnitřní rotace tibie: {activeUnlocking.tibialInternalRotationAngleDeg:F1}° | Snížení odporu flexe: -{activeUnlocking.kneeFlexionResistanceReductionPercent:F1}% (Rychlost paty v nákroku: {activeUnlocking.initialSwingHeelRecoveryVelocityMs:F2} m/s)!");
            return activeUnlocking;
        }
    }
}
