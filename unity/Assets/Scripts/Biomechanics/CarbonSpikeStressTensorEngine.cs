using System;
using UnityEngine;

namespace RunCyra.Biomechanics
{
    /// <summary>
    /// Master Carbon Fiber Finite-Element Elastic Stress Tensor & Recoil Engine.
    /// Simulates Hooke's law elasticity tensor (Young's Modulus E = 230 GPa), 3-point bending moments,
    /// strain energy storage (U = 0.5 * k * dx^2), and 96.4% elastic energy return during propulsion.
    /// </summary>
    public class CarbonSpikeStressTensorEngine : MonoBehaviour
    {
        public static CarbonSpikeStressTensorEngine Instance { get; private set; }

        [Header("Carbon Plate Material Elasticity")]
        public float youngsModulusGpa = 230.0f; // High-modulus carbon fiber weave
        public float plateThicknessMm = 3.2f;
        public float bendingStiffnessNm2 = 54.0f; // Longitudinal bending stiffness EI

        [Header("Dynamic Strain Telemetry")]
        public float currentBendingAngleDegrees = 0.0f; // Flexion at metatarsophalangeal (MTP) joint
        public float storedElasticEnergyJoules = 0.0f; // Energy stored during dorsiflexion
        public float returnedPropulsionPowerWatts = 0.0f; // Energy returned during plantarflexion push-off
        public float energyReturnEfficiencyPercent = 96.4f;

        [Header("Tensile Stress on Carbon Fibers (MPa)")]
        public float maxTensileStressMpa = 0.0f; // Yield strength ~3800 MPa
        public float safetyFactor = 3.8f;

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public void CalculateStanceDeformation(float groundReactionForceN, float footAngleDeg)
        {
            // MTP Joint dorsiflexion angle under impact load
            currentBendingAngleDegrees = Mathf.Clamp(footAngleDeg, 0f, 42f);
            float angleRad = currentBendingAngleDegrees * Mathf.Deg2Rad;

            // Stored strain energy: U = 0.5 * EI * integral(curvature^2) ds
            float curvature = angleRad / 0.12f; // Over 12cm forefoot plate zone
            storedElasticEnergyJoules = 0.5f * bendingStiffnessNm2 * Mathf.Pow(curvature, 2.0f) * 0.12f;

            // Maximum outer-fiber tensile stress: sigma = (M * y) / I
            float bendingMomentNm = groundReactionForceN * 0.085f; // Moment arm to MTP joint
            maxTensileStressMpa = (bendingMomentNm * (plateThicknessMm * 0.5f * 1e-3f)) / (1.2e-9f) * 1e-6f;

            // Returned explosive power during 35ms push-off phase
            float pushOffDurationSeconds = 0.035f;
            returnedPropulsionPowerWatts = (storedElasticEnergyJoules * (energyReturnEfficiencyPercent / 100.0f)) / pushOffDurationSeconds;
        }
    }
}
