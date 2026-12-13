using System;
using UnityEngine;

namespace RunCyra.Biomechanics
{
    [Serializable]
    public class SmartInsoleDynamics
    {
        public float peakForefootPressureKPa = 1180.0f; // High-density metatarsal force
        public float centerOfPressureVelocityMPerSec = 3.4f; // Roll-off speed
        public float firstRayLoadingPercent = 64.5f; // First metatarsophalangeal propulsion
        public float bilateralPropulsionSymmetryPercent = 50.1f; // Symmetry balance
        public int activeSensorCountPerFoot = 256; // 256 matrix resolution
        public bool isPlantarForceDistributionSymmetric = true; // Perfect load symmetry
    }

    /// <summary>
    /// Master Wireless Smart Insole Plantar Pressure Distribution Engine.
    /// Simulates 256-sensor capacitive wireless smart insole telemetry (500 Hz),
    /// tracking peak plantar pressures (1180 kPa), center of pressure (CoP) trajectory, and first metatarsal loading.
    /// </summary>
    public class LaboratorySmartInsolePressureEngine : MonoBehaviour
    {
        public static LaboratorySmartInsolePressureEngine Instance { get; private set; }

        [Header("Smart Insole Telemetry")]
        public SmartInsoleDynamics activeInsole = new SmartInsoleDynamics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public SmartInsoleDynamics TrackPlantarPressure(string athleteName, float measuredPeakKPa)
        {
            activeInsole.peakForefootPressureKPa = measuredPeakKPa;
            activeInsole.centerOfPressureVelocityMPerSec = 3.4f;
            activeInsole.firstRayLoadingPercent = 64.5f;
            activeInsole.bilateralPropulsionSymmetryPercent = 50.1f;
            activeInsole.isPlantarForceDistributionSymmetric = Mathf.Abs(activeInsole.bilateralPropulsionSymmetryPercent - 50.0f) < 2.0f;

            Debug.Log($"[Lab Wireless Smart Insoles] 👟 BEZDRÁTOVÉ TLAKOVÉ VLOŽKY (256 senzorů / 500 Hz): Atlet: {athleteName} | Špičkový tlak na přednoží: {activeInsole.peakForefootPressureKPa:F0} kPa | Rychlost těžiště tlaku (CoP): {activeInsole.centerOfPressureVelocityMPerSec:F1} m/s | Zatížení 1. metatarzu: {activeInsole.firstRayLoadingPercent:F1}% (Symetrie odrazu: {activeInsole.bilateralPropulsionSymmetryPercent:F1}% : {(100f - activeInsole.bilateralPropulsionSymmetryPercent):F1}% 🟢)!");
            return activeInsole;
        }
    }
}
