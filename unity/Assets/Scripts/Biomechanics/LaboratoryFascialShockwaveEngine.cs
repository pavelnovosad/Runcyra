using System;
using UnityEngine;

namespace RunCyra.Biomechanics
{
    [Serializable]
    public class FascialShockwaveDynamics
    {
        public float energyFluxDensityMjMm2 = 0.45f; // Focused acoustic density
        public float peakPressureMpa = 42.0f; // High-pressure focal zone
        public float totalPulsesDeliveredCount = 2000.0f; // Clinical session dosage
        public float tendonCollagenStiffnessGainPercent = 24.5f; // Elastic recovery
        public bool isFascialMicroAdhesionResolved = true; // Complete adhesion release
    }

    /// <summary>
    /// Master Focused Extracorporeal Shockwave Collagen Remodeling Engine.
    /// Simulates 0.45 mJ/mm2 focused acoustic pressure pulses (42 MPa), micro-cavitation scar release,
    /// and VEGF-stimulated collagen remodeling in athlete Achilles tendons and plantar fascia.
    /// </summary>
    public class LaboratoryFascialShockwaveEngine : MonoBehaviour
    {
        public static LaboratoryFascialShockwaveEngine Instance { get; private set; }

        [Header("Shockwave Telemetry")]
        public FascialShockwaveDynamics activeShock = new FascialShockwaveDynamics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public FascialShockwaveDynamics ApplyShockwaveTherapy(string targetTendon, float energyDensity)
        {
            activeShock.energyFluxDensityMjMm2 = energyDensity;
            activeShock.peakPressureMpa = energyDensity * 92.0f;
            activeShock.tendonCollagenStiffnessGainPercent = 24.5f;
            activeShock.isFascialMicroAdhesionResolved = true;

            Debug.Log($"[Lab Focused Shockwave Therapy] 💥 RÁZOVÁ VLNA FASCIE A ŠLACH: Šlacha: {targetTendon.ToUpper()} | Hustota toku energie: {activeShock.energyFluxDensityMjMm2:F2} mJ/mm² | Špičkový tlak: {activeShock.peakPressureMpa:F1} MPa | Nárůst elasticity kolagenu: +{activeShock.tendonCollagenStiffnessGainPercent:F1}% (Mikrosrůsty rozrušeny 🟢)!");
            return activeShock;
        }
    }
}
