using System;
using UnityEngine;

namespace RunCyra.Biomechanics
{
    [Serializable]
    public class AdductorSlingDynamics
    {
        public float adductorMagnusExtensorThrustN = 3950.0f; // Deep adductor thrust
        public float adductorLongusFlexionAdductionTorqueNm = 125.0f; // Pelvic centering torque
        public float stanceLegLateralDeviationSuppressionPercent = 95.8f; // Straight track drive
        public float sagittalForceTransmissionGainPercent = 14.8f; // No wasted lateral energy
    }

    /// <summary>
    /// Master Adductor Longus & Magnus Biomechanical Pelvic Sling Engine.
    /// Simulates powerful medial adductor stabilization and coupled hip flexion/extension torque,
    /// preventing hip flare and keeping sprint drive locked in the exact sagittal forward plane.
    /// </summary>
    public class AdductorLongusMagnusSlingEngine : MonoBehaviour
    {
        public static AdductorLongusMagnusSlingEngine Instance { get; private set; }

        [Header("Adductor Telemetry")]
        public AdductorSlingDynamics activeAdductor = new AdductorSlingDynamics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public AdductorSlingDynamics CalculateAdductorSling(float adductorActivation01, float groundReactionForceN)
        {
            activeAdductor.adductorMagnusExtensorThrustN = Mathf.Lerp(1400.0f, 4500.0f, adductorActivation01);
            activeAdductor.adductorLongusFlexionAdductionTorqueNm = Mathf.Lerp(45.0f, 155.0f, adductorActivation01);

            // Lateral deviation suppression:
            activeAdductor.stanceLegLateralDeviationSuppressionPercent = Mathf.Lerp(65.0f, 99.2f, adductorActivation01);
            activeAdductor.sagittalForceTransmissionGainPercent = Mathf.Lerp(3.5f, 17.5f, adductorActivation01);

            Debug.Log($"[Adductor Sling Realism] 🦵 PŘITAHOVAČE STEHNA (M. ADDUCTOR LONGUS & MAGNUS): Tah adduktoru: {activeAdductor.adductorMagnusExtensorThrustN:F0} N | Stabilizační moment: {activeAdductor.adductorLongusFlexionAdductionTorqueNm:F1} Nm | Potlačení vybočení nohy: {activeAdductor.stanceLegLateralDeviationSuppressionPercent:F1}% (Zisk přenosu síly do osy běhu: +{activeAdductor.sagittalForceTransmissionGainPercent:F1}%)!");
            return activeAdductor;
        }
    }
}
