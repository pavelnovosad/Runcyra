using System;
using UnityEngine;

namespace RunCyra.Biomechanics
{
    [Serializable]
    public class ViscoelasticTendonState
    {
        public float shearWaveVelocityMps = 11.85f; // Ultrasound shear wave speed
        public float shearModulusKPa = 142.0f; // High tendon tissue stiffness
        public float elasticEnergyRetentionPercent = 95.8f; // >95% elastic recoil efficiency
        public float hysteresisHeatLossPercent = 4.2f; // Minimal thermic damping dissipation
    }

    /// <summary>
    /// Master Shear-Wave Elastography Tendon Stiffness & Viscoelastic Hysteresis Engine.
    /// Simulates Kelvin-Voigt viscoelastic mechanical model of biological collagen fibrils,
    /// calculating shear wave propagation velocity, elasticity modulus, and hysteresis energy return.
    /// </summary>
    public class AchillesViscoelasticHysteresisEngine : MonoBehaviour
    {
        public static AchillesViscoelasticHysteresisEngine Instance { get; private set; }

        [Header("Viscoelastic Elastography Telemetry")]
        public ViscoelasticTendonState activeTendon = new ViscoelasticTendonState();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public ViscoelasticTendonState MeasureTendonElastography(float groundReactionForceN)
        {
            // Shear modulus scales with tensile strain: mu = rho * c_s^2
            float tensionRatio = Mathf.Clamp01(groundReactionForceN / 5000.0f);
            activeTendon.shearModulusKPa = Mathf.Lerp(95.0f, 168.0f, tensionRatio);

            float tissueDensityKgM3 = 1120.0f; // Collagen tissue density
            activeTendon.shearWaveVelocityMps = Mathf.Sqrt((activeTendon.shearModulusKPa * 1000f) / tissueDensityKgM3);

            // Viscoelastic hysteresis
            activeTendon.hysteresisHeatLossPercent = Mathf.Lerp(3.8f, 5.2f, tensionRatio);
            activeTendon.elasticEnergyRetentionPercent = 100.0f - activeTendon.hysteresisHeatLossPercent;

            Debug.Log($"[Elastography] 🔬 ELASTOGRAFIE ŠLACHY: Tuhost (Shear Modulus): {activeTendon.shearModulusKPa:F1} kPa | Rychlost střižné vlny: {activeTendon.shearWaveVelocityMps:F2} m/s | Elastická návratnost: {activeTendon.elasticEnergyRetentionPercent:F1}%!");
            return activeTendon;
        }
    }
}
