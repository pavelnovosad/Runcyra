using System;
using UnityEngine;

namespace RunCyra.Biomechanics
{
    [Serializable]
    public class TFLPelvicDynamics
    {
        public float tflTendonTensionN = 1680.0f; // Lateral iliotibial tract pre-tension
        public float itbLateralStabilizationTorqueNm = 96.5f; // Pelvic horizontal lock
        public float contralateralPelvicDropAngleDeg = 1.65f; // Trendelenburg defense
        public float singleLegStancePowerTransmissionGainPercent = 15.2f; // Zero hip sagging
    }

    /// <summary>
    /// Master Tensor Fasciae Latae (TFL) Lateral Pelvic Sling & Trendelenburg Prevention Engine.
    /// Simulates lateral hip abductor tensioning of the iliotibial band (ITB) by m. tensor fasciae latae,
    /// actively locking pelvic horizontal tilt and eliminating contralateral hip drop during max-G single-leg stance.
    /// </summary>
    public class TensorFasciaeLataePelvicSlingEngine : MonoBehaviour
    {
        public static TensorFasciaeLataePelvicSlingEngine Instance { get; private set; }

        [Header("TFL Telemetry")]
        public TFLPelvicDynamics activeTFL = new TFLPelvicDynamics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public TFLPelvicDynamics CalculatePelvicStabilization(float tflActivation01, float singleLegGroundReactionForceN)
        {
            activeTFL.tflTendonTensionN = Mathf.Lerp(520.0f, 1950.0f, tflActivation01);
            activeTFL.itbLateralStabilizationTorqueNm = Mathf.Lerp(32.0f, 115.0f, tflActivation01);

            // Trendelenburg pelvic drop elimination:
            float loadFactor = Mathf.Clamp01(singleLegGroundReactionForceN / 4500.0f);
            activeTFL.contralateralPelvicDropAngleDeg = Mathf.Lerp(6.8f * loadFactor, 1.45f * loadFactor, tflActivation01);
            activeTFL.singleLegStancePowerTransmissionGainPercent = Mathf.Lerp(3.5f, 17.5f, tflActivation01);

            Debug.Log($"[TFL Pelvic Sling] 🦵 NAPÍNAČ STEHENNÍ POKSÝRKY (M. TENSOR FASCIAE LATAE & ITB): Tah ITB traktu: {activeTFL.tflTendonTensionN:F0} N | Stabilizační moment pánve: {activeTFL.itbLateralStabilizationTorqueNm:F1} Nm | Pokles protilehlé pánve: {activeTFL.contralateralPelvicDropAngleDeg:F2}° (Zisk přenosu síly: +{activeTFL.singleLegStancePowerTransmissionGainPercent:F1}%)!");
            return activeTFL;
        }
    }
}
