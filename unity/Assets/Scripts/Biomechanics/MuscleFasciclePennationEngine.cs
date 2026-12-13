using System;
using UnityEngine;

namespace RunCyra.Biomechanics
{
    [Serializable]
    public class TendonElasticEnergyReport
    {
        public float pennationAngleDeg = 18.5f; // Gastrocnemius/Soleus pennation angle
        public float tendonStrainPercent = 6.4f; // 4-8% physiological elastic stretch
        public float storedElasticEnergyJoules = 238.0f; // Stored in Achilles per stride
        public float elasticEnergyReturnContributionPercent = 52.0f; // >50% mechanical work from tendon recoil!
    }

    /// <summary>
    /// Master Muscle Fascicle Pennation Angle & Tendon Elastic Strain Energy Engine.
    /// Simulates dynamic architectural gear ratio (AGR), muscle fascicle belly rotation,
    /// and Achilles tendon catapult elastic energy storage/recoil during sprint stance phase.
    /// </summary>
    public class MuscleFasciclePennationEngine : MonoBehaviour
    {
        public static MuscleFasciclePennationEngine Instance { get; private set; }

        [Header("Tendon Biomechanical State")]
        public TendonElasticEnergyReport latestTendonReport = new TendonElasticEnergyReport();
        public float achillesTendonStiffnessNmm = 320.0f; // High stiffness for elite sprinters

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public TendonElasticEnergyReport CalculateTendonRecoil(float groundImpactForceNewtons, float contactTimeSeconds)
        {
            // Pennation angle increases under load (architectural gearing)
            float loadRatio = Mathf.Clamp01(groundImpactForceNewtons / 4500.0f);
            latestTendonReport.pennationAngleDeg = Mathf.Lerp(14.0f, 24.5f, loadRatio);

            // Tendon elongation: delta_x = F / k
            float tendonElongationMm = groundImpactForceNewtons / achillesTendonStiffnessNmm;
            latestTendonReport.tendonStrainPercent = (tendonElongationMm / 240.0f) * 100.0f; // 240mm Achilles resting length

            // Stored elastic strain energy: U = 0.5 * k * (delta_x)^2
            float elongationMeters = tendonElongationMm * 0.001f;
            latestTendonReport.storedElasticEnergyJoules = 0.5f * (achillesTendonStiffnessNmm * 1000f) * (elongationMeters * elongationMeters);
            latestTendonReport.elasticEnergyReturnContributionPercent = Mathf.Clamp(42.0f + (loadRatio * 15.0f), 40.0f, 58.0f);

            Debug.Log($"[TendonBiomechanics] 🦵 Achillovka akumulovala: {latestTendonReport.storedElasticEnergyJoules:F1} J energie | Úhel zpeření: {latestTendonReport.pennationAngleDeg:F1}° | Návratnost energie: {latestTendonReport.elasticEnergyReturnContributionPercent:F0}%!");
            return latestTendonReport;
        }
    }
}
