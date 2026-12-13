using System;
using UnityEngine;

namespace RunCyra.Economy
{
    [Serializable]
    public class MRFluidDampingDynamics
    {
        public float magneticFluxDensityTesla = 0.85f; // Active coil magnetic flux
        public float dynamicViscosityPaS = 3.6f; // Millisecond viscosity shift (0.05 to 4.8 Pa*s)
        public float warmupShockAbsorptionBoostPercent = 65.0f; // Plush warm-up impact absorption
        public float blockLaunchStiffnessSurgePercent = 42.0f; // Stiff plate explosive recoil
        public bool isMRDampingAdapted = true; // Real-time adaptation
    }

    /// <summary>
    /// Master Magnetorheological Fluid Damping Engine.
    /// Simulates real-time electromagnetic coil flux adjustments (0.0 to 1.2 Tesla),
    /// modulating insole viscosity from plush shock damping (65% absorption) to diamond-stiff block launch spring (+42%).
    /// </summary>
    public class CampusStoreMRFluidDampingEngine : MonoBehaviour
    {
        public static CampusStoreMRFluidDampingEngine Instance { get; private set; }

        [Header("MR Fluid Telemetry")]
        public MRFluidDampingDynamics activeMR = new MRFluidDampingDynamics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public MRFluidDampingDynamics SetMagneticStiffness(string spikeModel, float targetFluxTesla)
        {
            activeMR.magneticFluxDensityTesla = targetFluxTesla;
            activeMR.dynamicViscosityPaS = Mathf.Lerp(0.05f, 4.8f, targetFluxTesla / 1.2f);
            activeMR.warmupShockAbsorptionBoostPercent = 65.0f;
            activeMR.blockLaunchStiffnessSurgePercent = 42.0f;
            activeMR.isMRDampingAdapted = true;

            Debug.Log($"[Campus Pro-Shop MR Smart Fluid] 🧲 ELEKTROMAGNETICKÉ ŘÍZENÍ TUHOSTI VLOŽKY: Tretry: {spikeModel} | Magnetický tok: {activeMR.magneticFluxDensityTesla:F2} T | Dynamická viskozita: {activeMR.dynamicViscosityPaS:F2} Pa·s | Zvýšení tuhosti při startu: +{activeMR.blockLaunchStiffnessSurgePercent:F0}% (Odezva: 1 ms 🟢)!");
            return activeMR;
        }
    }
}
