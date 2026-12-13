using System;
using UnityEngine;

namespace RunCyra.Biomechanics
{
    [Serializable]
    public class LaserDopplerDynamics
    {
        public float microvascularPerfusionFluxUnits = 320.0f; // Peak cutaneous perfusion
        public float capillaryRefillTimeSec = 0.65f; // Rapid capillary transit
        public float reactiveHyperemiaRatio = 3.4f; // Post-occlusion vasodilation
        public float endothelialNitricOxideEfficiencyPercent = 94.0f; // Vasodilation flux
        public bool isMicrocirculationOptimized = true; // Optimal blood flow
    }

    /// <summary>
    /// Master Microvascular Laser Doppler Perfusion & Capillary Refill Engine.
    /// Simulates 2D laser Doppler imaging (785nm), tracking cutaneous microvascular perfusion units (PU 320),
    /// capillary refill velocity (0.65s), and post-activation potentiation reactive hyperemia (3.4x).
    /// </summary>
    public class LaboratoryLaserDopplerPerfusionEngine : MonoBehaviour
    {
        public static LaboratoryLaserDopplerPerfusionEngine Instance { get; private set; }

        [Header("Laser Doppler Telemetry")]
        public LaserDopplerDynamics activeDoppler = new LaserDopplerDynamics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public LaserDopplerDynamics MeasureMicrovascularPerfusion(string muscleZone, float potentiationLevelPercent)
        {
            activeDoppler.microvascularPerfusionFluxUnits = Mathf.Lerp(85.0f, 340.0f, potentiationLevelPercent);
            activeDoppler.reactiveHyperemiaRatio = Mathf.Lerp(1.2f, 3.8f, potentiationLevelPercent);
            activeDoppler.capillaryRefillTimeSec = 0.65f;

            Debug.Log($"[Lab Laser Doppler Perfusion] 🔴 LASER DOPPLER MIKROCIRKULACE (785 nm): Svalová zóna: {muscleZone.ToUpper()} | Perfúzní tok: {activeDoppler.microvascularPerfusionFluxUnits:F0} PU | Reaktivní hyperémie: {activeDoppler.reactiveHyperemiaRatio:F1}× | Doba kapilárního plnění: {activeDoppler.capillaryRefillTimeSec:F2} s (Prokrvení svalu: MAXIMÁLNÍ 🟢)!");
            return activeDoppler;
        }
    }
}
