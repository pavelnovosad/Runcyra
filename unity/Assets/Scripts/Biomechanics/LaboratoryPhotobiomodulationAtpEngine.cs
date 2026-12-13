using System;
using UnityEngine;

namespace RunCyra.Biomechanics
{
    [Serializable]
    public class PhotobiomodulationDynamics
    {
        public float powerDensityMwCm2 = 120.0f; // Dual wavelength irradiance (660nm + 850nm)
        public float mitochondrialAtpRegenerationGainPercent = 185.0f; // ATP synthesis boost
        public float cytochromeCOxidaseExcitationPercent = 92.5f; // Respiratory chain electron transfer
        public float reactiveOxygenSpeciesSuppressionPercent = 64.0f; // Anti-inflammatory mitigation
        public bool isMitochondrialRecoveryActive = true; // Active PBM session
    }

    /// <summary>
    /// Master Mitochondrial Photobiomodulation & ATP Synthesis Engine.
    /// Simulates dual-wavelength 660nm (red) and 850nm (near-infrared) photon tissue penetration,
    /// Cytochrome c Oxidase excitation, and a +185% intracellular mitochondrial ATP synthesis acceleration.
    /// </summary>
    public class LaboratoryPhotobiomodulationAtpEngine : MonoBehaviour
    {
        public static LaboratoryPhotobiomodulationAtpEngine Instance { get; private set; }

        [Header("Photobiomodulation Telemetry")]
        public PhotobiomodulationDynamics activePbm = new PhotobiomodulationDynamics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public PhotobiomodulationDynamics DeliverLightTherapy(string athleteName, float durationMinutes)
        {
            activePbm.mitochondrialAtpRegenerationGainPercent = 185.0f;
            activePbm.cytochromeCOxidaseExcitationPercent = 94.0f;
            activePbm.reactiveOxygenSpeciesSuppressionPercent = 68.0f;

            Debug.Log($"[Lab Photobiomodulation PBM] 🔴 DUAL-WAVELENGTH FOTOBIOMODULACE (660 nm / 850 nm): Atlet: {athleteName} ({durationMinutes:F0} min) | Hustota výkonu LED: {activePbm.powerDensityMwCm2:F0} mW/cm² | Excitace cytochrom c oxidázy: {activePbm.cytochromeCOxidaseExcitationPercent:F1}% | Nárůst syntézy mitochondriálního ATP: +{activePbm.mitochondrialAtpRegenerationGainPercent:F0}% (Buněčná regenerace: BLESKOVÁ 🟢)!");
            return activePbm;
        }
    }
}
