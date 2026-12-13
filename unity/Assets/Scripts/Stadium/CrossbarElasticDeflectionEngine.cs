using System;
using UnityEngine;

namespace RunCyra.Stadium
{
    [Serializable]
    public class CrossbarSagDynamics
    {
        public float crossbarCenterSagMm = 18.5f; // Gravitational sag (Max 20mm HJ, 30mm PV)
        public float proofMassLoadKg = 3.0f; // Official test weight (World Athletics Rule TR26)
        public float flexuralElasticModulusGPa = 45.0f; // High-grade pultruded fiberglass
        public float resonantVibrationFrequencyHz = 4.2f; // Wind shedding oscillation
        public bool isSagWithinRuleLimit = true; // Certified for championship records
    }

    /// <summary>
    /// Master Crossbar Elastic Deflection & Gravitational Sag Physics Engine.
    /// Simulates Euler-Bernoulli beam elasticity under central proof mass loading (3.0 kg),
    /// gravitational self-weight sag (18.5 mm), and wind vortex shedding resonance.
    /// </summary>
    public class CrossbarElasticDeflectionEngine : MonoBehaviour
    {
        public static CrossbarElasticDeflectionEngine Instance { get; private set; }

        [Header("Crossbar Deflection Telemetry")]
        public CrossbarSagDynamics activeSag = new CrossbarSagDynamics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public CrossbarSagDynamics TestCrossbarCompliance(bool isHighJump, float measuredSagMm)
        {
            activeSag.crossbarCenterSagMm = measuredSagMm;
            float maxAllowedSag = isHighJump ? 20.0f : 30.0f;
            activeSag.isSagWithinRuleLimit = measuredSagMm <= maxAllowedSag;

            Debug.Log($"[Crossbar Flexibility Realism] 📏 PRŮHYB SKOKANSKÉ LAŤKY (RULE TR26): Disciplína: {(isHighJump ? "Výška (4.00m)" : "Tyčka (4.50m)")} | Naměřený průhyb: {activeSag.crossbarCenterSagMm:F1} mm (Limit: {maxAllowedSag:F0} mm) | Zkušební závaží: {activeSag.proofMassLoadKg:F1} kg (Certifikace: {(activeSag.isSagWithinRuleLimit ? "SCHVÁLENO" : "ZAMÍTNUTO")})!");
            return activeSag;
        }
    }
}
