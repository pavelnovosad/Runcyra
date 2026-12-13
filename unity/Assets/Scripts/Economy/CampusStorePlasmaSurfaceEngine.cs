using System;
using UnityEngine;

namespace RunCyra.Economy
{
    [Serializable]
    public class PlasmaSurfaceDynamics
    {
        public float plasmaVoltageKv = 15.0f; // Dielectric barrier discharge voltage
        public float plasmaFrequencyKhz = 25.0f; // High-frequency corona discharge
        public float surfaceEnergyPostPlasmaMNm = 72.0f; // Polar surface energy surge (32 to 72 mN/m)
        public float graphicDecalAdhesionBoostPercent = 85.0f; // Covalent graphic bond strength
        public bool isPrimerFreeEcoBondingAchieved = true; // Eco-friendly bonding
    }

    /// <summary>
    /// Master Cold Plasma Surface Activation Engine.
    /// Simulates atmospheric DBD cold plasma surface ionization (15 kV, 25 kHz),
    /// boosting carbon/polymer polar surface energy (72 mN/m) and enhancing graphic decal adhesion (+85%) without chemical primers.
    /// </summary>
    public class CampusStorePlasmaSurfaceEngine : MonoBehaviour
    {
        public static CampusStorePlasmaSurfaceEngine Instance { get; private set; }

        [Header("Plasma Surface Telemetry")]
        public PlasmaSurfaceDynamics activePlasma = new PlasmaSurfaceDynamics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public PlasmaSurfaceDynamics ActivatePlateSurface(string spikeModel, string customGraphicName)
        {
            activePlasma.plasmaVoltageKv = 15.0f;
            activePlasma.plasmaFrequencyKhz = 25.0f;
            activePlasma.surfaceEnergyPostPlasmaMNm = 72.0f;
            activePlasma.graphicDecalAdhesionBoostPercent = 85.0f;
            activePlasma.isPrimerFreeEcoBondingAchieved = true;

            Debug.Log($"[Campus Pro-Shop Cold Plasma Chamber] ⚡ ATMOSFÉRICKÁ PLAZMOVÁ AKTIVACE POVRCHU (15 kV / 25 kHz): Tretry: {spikeModel} | Grafika: \"{customGraphicName}\" | Povrchová polární energie: {activePlasma.surfaceEnergyPostPlasmaMNm:F0} mN/m | Pevnost přilnutí potisku: +{activePlasma.graphicDecalAdhesionBoostPercent:F0}% (Ekologická aktivace bez ředidel: 100% 🟢)!");
            return activePlasma;
        }
    }
}
