using System;
using UnityEngine;

namespace RunCyra.Biomechanics
{
    [Serializable]
    public class FootarchElasticEnergy
    {
        public float archVerticalCompressionMm = 8.5f; // Longitudinal arch deflection
        public float archSpringStiffnessKNm = 650.0f; // High arch stiffness
        public float storedElasticEnergyJoules = 42.5f; // U = 1/2 * k * x^2
        public float recoilElasticReturnPercent = 96.2f; // Minimal hysteresis loss
        public float propulsivePowerBoostWatts = 510.0f; // Toe-off recoil boost
    }

    /// <summary>
    /// Master Longitudinal Footarch Elastic Strain Energy Accumulation Engine.
    /// Simulates the spring-like mechanical behavior of the human longitudinal arch and plantar fascia,
    /// storing elastic strain energy during mid-stance compression and catapulting the athlete at push-off.
    /// </summary>
    public class FootarchElasticStrainEnergyEngine : MonoBehaviour
    {
        public static FootarchElasticStrainEnergyEngine Instance { get; private set; }

        [Header("Footarch Elastic Energy Telemetry")]
        public FootarchElasticEnergy activeArchEnergy = new FootarchElasticEnergy();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public FootarchElasticEnergy CalculateArchElasticRecoil(float groundReactionForceN, float archRigidity01)
        {
            activeArchEnergy.archSpringStiffnessKNm = Mathf.Lerp(480.0f, 750.0f, archRigidity01);

            // Arch deflection: x = F / k
            float kNewtonsPerM = activeArchEnergy.archSpringStiffnessKNm * 1000f;
            float deflectionM = groundReactionForceN / kNewtonsPerM;
            activeArchEnergy.archVerticalCompressionMm = deflectionM * 1000f;

            // Elastic strain energy: U = 0.5 * k * x^2
            activeArchEnergy.storedElasticEnergyJoules = 0.5f * kNewtonsPerM * deflectionM * deflectionM;

            // Recoil return efficiency and propulsive power burst
            activeArchEnergy.recoilElasticReturnPercent = 96.2f;
            float recoilDurationSec = 0.035f; // Final 35ms of stance
            activeArchEnergy.propulsivePowerBoostWatts = (activeArchEnergy.storedElasticEnergyJoules * (activeArchEnergy.recoilElasticReturnPercent / 100f)) / recoilDurationSec;

            Debug.Log($"[Footarch Spring] 🏹 PODÉLNÁ KLENBA CHODIDLA: Stlačení klenby: {activeArchEnergy.archVerticalCompressionMm:F1} mm | Akumulovaná energie: {activeArchEnergy.storedElasticEnergyJoules:F1} J | Odrazový elastický impuls: +{activeArchEnergy.propulsivePowerBoostWatts:F0} Wattů!");
            return activeArchEnergy;
        }
    }
}
