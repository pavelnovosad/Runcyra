using System;
using UnityEngine;

namespace RunCyra.Stadium
{
    [Serializable]
    public class MagneticFodDynamics
    {
        public float neodymiumMagneticFieldGauss = 12000.0f; // Ultra-strong magnetic sweep
        public float metalFodExtractionEfficiencyPercent = 99.85f; // Zero puncture risk
        public int metallicObjectsRecoveredCount = 42; // Spike pins, safety pins, wire clips
        public float magneticSweepWidthM = 1.45f; // Broad coverage footprint
        public bool isSafeForBarefootWarmup = true; // Complete athlete safety
    }

    /// <summary>
    /// Master Infield Turf Magnetic Foreign Object Debris (FOD) Extraction Engine.
    /// Simulates 12,000 Gauss neodymium magnetic sweep cart passes across turf warm-up sectors
    /// and track aprons: extracts lost metal spike pins, broken wires, and ferrous fragments with 99.85% efficiency.
    /// </summary>
    public class TurfMagneticDebrisExtractionEngine : MonoBehaviour
    {
        public static TurfMagneticDebrisExtractionEngine Instance { get; private set; }

        [Header("Magnetic FOD Telemetry")]
        public MagneticFodDynamics activeFod = new MagneticFodDynamics();

        private void Awake()
        {
            if (Instance == null) Instance = this;
        }

        public MagneticFodDynamics SweepInfieldSector(string sectorName, float sectorAreaM2)
        {
            activeFod.metalFodExtractionEfficiencyPercent = 99.9f;
            activeFod.metallicObjectsRecoveredCount += (int)(sectorAreaM2 / 250.0f);
            activeFod.isSafeForBarefootWarmup = true;

            Debug.Log($"[Magnetic Debris Sweeper] 🧲 NEODYMOVÝ MAGNETICKÝ SBĚRAČ: Sektor: {sectorName} | Intenzita pole: {activeFod.neodymiumMagneticFieldGauss:F0} Gaussů | Účinnost záchytu kovů: {activeFod.metalFodExtractionEfficiencyPercent:F2}% | Zachyceno hrotů a sponek: {activeFod.metallicObjectsRecoveredCount} ks (Bezpečno pro rozcvičení: ANO)!");
            return activeFod;
        }
    }
}
