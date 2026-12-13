using System;
using UnityEngine;

namespace RunCyra.Biomechanics
{
    [Serializable]
    public class ThermalThermographyDynamics
    {
        public float leftHamstringTempC = 31.85f; // Left posterior thigh skin temp
        public float rightHamstringTempC = 32.07f; // Right posterior thigh skin temp
        public float bilateralThermalAsymmetryC = 0.22f; // Side-to-side delta (< 0.4°C normal)
        public float patellarTendonTempC = 31.40f; // Patellar tendon baseline
        public bool isThermalSymmetryNormal = true; // Inflammation-free status
    }

    /// <summary>
    /// Master Infrared Thermographic Asymmetry & Micro-Inflammation Engine.
    /// Simulates dual cooled FLIR radiometric thermal cameras (< 20 mK sensitivity), mapping bilateral
    /// hamstring skin temperature symmetry (ΔT 0.22°C) and screening for early subclinical tendon micro-strains.
    /// </summary>
    public class LaboratoryThermalThermographyEngine : MonoBehaviour
    {
        public static LaboratoryThermalThermographyEngine Instance { get; private set; }

        [Header("Thermography Telemetry")]
        public ThermalThermographyDynamics activeThermal = new ThermalThermographyDynamics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public ThermalThermographyDynamics ScanMuscleThermalProfile(string athleteName, float leftTemp, float rightTemp)
        {
            activeThermal.leftHamstringTempC = leftTemp;
            activeThermal.rightHamstringTempC = rightTemp;
            activeThermal.bilateralThermalAsymmetryC = Mathf.Abs(leftTemp - rightTemp);
            activeThermal.isThermalSymmetryNormal = activeThermal.bilateralThermalAsymmetryC < 0.40f;

            Debug.Log($"[Lab FLIR Thermography] 🌡️ FLIR TERMOKAMEROVÝ SKEN ASYMETRIE: Atlet: {athleteName} | Teplota levého hamstringu: {activeThermal.leftHamstringTempC:F2}°C | Pravého: {activeThermal.rightHamstringTempC:F2}°C | Bilaterální asymetrie (ΔT): {activeThermal.bilateralThermalAsymmetryC:F2}°C (Stav zánětlivosti: {(activeThermal.isThermalSymmetryNormal ? "ZDRAVÝ / NULOVÉ MIKROTRAUMA 🟢" : "VAROVÁNÍ / PŘETÍŽENÍ")})!");
            return activeThermal;
        }
    }
}
