using System;
using UnityEngine;

namespace RunCyra.Stadium
{
    [Serializable]
    public class TrackResilienceDynamics
    {
        public float forceReductionPercent = 41.5f; // World Athletics Rule TR14 (35-50% range)
        public float verticalDeformationMm = 1.65f; // Standard (0.6 - 2.5 mm range)
        public float vulcanizedRubberElasticModulusMpa = 6.2f; // High-energy return Mondo
        public float energyReturnEfficiencyPercent = 98.4f; // Kinetic energy rebound
        public bool isTrackSurfaceCertifiedRuleTR14 = true; // World Athletics compliant
    }

    /// <summary>
    /// Master Track Surface Force-Reduction & Viscoelastic Resiliency Engine.
    /// Simulates standard synthetic track shock absorption force reduction (41.5%),
    /// vertical restitution deformation (1.65 mm under 20 kg drop mass), and Mondo elastic energy rebound.
    /// </summary>
    public class TrackSurfaceViscoelasticResilienceEngine : MonoBehaviour
    {
        public static TrackSurfaceViscoelasticResilienceEngine Instance { get; private set; }

        [Header("Track Resilience Telemetry")]
        public TrackResilienceDynamics activeResilience = new TrackResilienceDynamics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public TrackResilienceDynamics TestTrackResilience(float measuredForceReductionPercent, float measuredDeformationMm)
        {
            activeResilience.forceReductionPercent = measuredForceReductionPercent;
            activeResilience.verticalDeformationMm = measuredDeformationMm;
            activeResilience.isTrackSurfaceCertifiedRuleTR14 = (measuredForceReductionPercent >= 35.0f && measuredForceReductionPercent <= 50.0f) &&
                                                              (measuredDeformationMm >= 0.6f && measuredDeformationMm <= 2.5f);

            Debug.Log($"[Track Surface Resilience Realism] 🧪 PRUŽNOST A TLUMENÍ TARTANU (RULE TR14): Redukce síly: {activeResilience.forceReductionPercent:F1}% (Norma 35–50%) | Vertikální deformace: {activeResilience.verticalDeformationMm:F2} mm (Norma 0.6–2.5 mm) | Energetická návratnost: {activeResilience.energyReturnEfficiencyPercent:F1}% (Certifikace: {(activeResilience.isTrackSurfaceCertifiedRuleTR14 ? "SCHVÁLENO PRO SVĚTOVÉ REKORDY" : "NESPLŇUJE NORMY")})!");
            return activeResilience;
        }
    }
}
